--!strict
-- Persistencia por UserId (RTBF), lock de sesión en memoria, auto-guardado e ingresos offline.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AnomalyConfig = require(Shared.Config.AnomalyConfig)
local Remotes = require(Shared.Net.Remotes)

export type CapsuleSlotData = {
	AnomalyId: string,
	Mutation: string,
}

export type PlayerProfile = {
	Cash: number,
	PendingCash: number,
	CarryingAnomalyId: string?,
	CarryingMutation: string?,
	Capsules: { [string]: CapsuleSlotData },
	UnlockedCapsules: number,
	StabilityLevel: number,
	SpeedLevel: number,
	Rebirths: number,
	Discovered: { [string]: boolean },
	StabilizeCharges: number,
	CashBoostEndsAt: number,
	LastSaved: number,
	Version: number,
}

local DATASTORE_NAME = "AnomalyLab_PlayerData_v1"
local AUTO_SAVE_INTERVAL = 60
local MAX_RETRIES = 3

local DataService = {}

local dataStore: GlobalDataStore? = nil
local storeAvailable = true
local profiles: { [number]: PlayerProfile } = {}
local isLoaded: { [number]: boolean } = {}
local activeSaves = 0
local playerDataSyncRemote: RemoteEvent? = nil

local function getKey(userId: number): string
	return "User_" .. tostring(userId)
end

local function createDefaultProfile(): PlayerProfile
	return {
		Cash = 0,
		PendingCash = 0,
		CarryingAnomalyId = nil,
		CarryingMutation = nil,
		Capsules = {},
		UnlockedCapsules = AnomalyConfig.CAPSULES.InitialUnlocked,
		StabilityLevel = 0,
		SpeedLevel = 0,
		Rebirths = 0,
		Discovered = {},
		StabilizeCharges = 0,
		CashBoostEndsAt = 0,
		LastSaved = os.time(),
		Version = 1,
	}
end

local function sanitizeProfile(raw: any): PlayerProfile
	local profile = createDefaultProfile()
	if typeof(raw) ~= "table" then
		return profile
	end

	if typeof(raw.Cash) == "number" and math.isfinite(raw.Cash) and raw.Cash >= 0 then
		profile.Cash = math.floor(raw.Cash)
	end
	if typeof(raw.PendingCash) == "number" and math.isfinite(raw.PendingCash) and raw.PendingCash >= 0 then
		profile.PendingCash = math.floor(raw.PendingCash)
	end
	if typeof(raw.CarryingAnomalyId) == "string" and AnomalyConfig.GetAnomaly(raw.CarryingAnomalyId) then
		profile.CarryingAnomalyId = raw.CarryingAnomalyId
		profile.CarryingMutation = AnomalyConfig.GetMutation(raw.CarryingMutation).Id
	end
	if typeof(raw.LastSaved) == "number" and math.isfinite(raw.LastSaved) and raw.LastSaved > 0 then
		profile.LastSaved = math.floor(raw.LastSaved)
	end
	if typeof(raw.StabilizeCharges) == "number" and math.isfinite(raw.StabilizeCharges) and raw.StabilizeCharges >= 0 then
		profile.StabilizeCharges = math.floor(raw.StabilizeCharges)
	end
	if typeof(raw.CashBoostEndsAt) == "number" and math.isfinite(raw.CashBoostEndsAt) and raw.CashBoostEndsAt >= 0 then
		profile.CashBoostEndsAt = math.floor(raw.CashBoostEndsAt)
	end
	if typeof(raw.UnlockedCapsules) == "number" and math.isfinite(raw.UnlockedCapsules) then
		profile.UnlockedCapsules = math.clamp(math.floor(raw.UnlockedCapsules), 1, AnomalyConfig.CAPSULES.MaxCount)
	end
	if typeof(raw.StabilityLevel) == "number" and math.isfinite(raw.StabilityLevel) then
		profile.StabilityLevel = math.clamp(math.floor(raw.StabilityLevel), 0, AnomalyConfig.UPGRADES.Stability.MaxLevel)
	end
	if typeof(raw.SpeedLevel) == "number" and math.isfinite(raw.SpeedLevel) then
		profile.SpeedLevel = math.clamp(math.floor(raw.SpeedLevel), 0, AnomalyConfig.UPGRADES.Speed.MaxLevel)
	end
	if typeof(raw.Rebirths) == "number" and math.isfinite(raw.Rebirths) and raw.Rebirths >= 0 then
		profile.Rebirths = math.floor(raw.Rebirths)
	end
	if typeof(raw.Discovered) == "table" then
		for id, seen in pairs(raw.Discovered) do
			if seen == true and AnomalyConfig.GetAnomaly(id) then
				profile.Discovered[id] = true
			end
		end
	end

	if typeof(raw.Capsules) == "table" then
		for index = 1, AnomalyConfig.CAPSULES.MaxCount do
			local key = tostring(index)
			local slot = raw.Capsules[key]
			if typeof(slot) == "table" and typeof(slot.AnomalyId) == "string" and AnomalyConfig.GetAnomaly(slot.AnomalyId) then
				local mut = AnomalyConfig.GetMutation(slot.Mutation)
				profile.Capsules[key] = {
					AnomalyId = slot.AnomalyId,
					Mutation = mut.Id,
				}
			end
		end
	end

	return profile
end

local function isApiBlockedError(errMessage: string): boolean
	local lower = string.lower(errMessage)
	return string.find(lower, "studio access to api") ~= nil
		or string.find(lower, "studioaccesstoapisnotallowed") ~= nil
		or string.find(lower, "api services rejected") ~= nil
		or string.find(lower, "502") ~= nil
end

local function saveProfile(player: Player): boolean
	local userId = player.UserId
	local profile = profiles[userId]
	if not profile or not isLoaded[userId] then
		return false
	end

	profile.LastSaved = os.time()
	if not storeAvailable or not dataStore then
		return true
	end

	activeSaves += 1
	local success = false
	for attempt = 1, MAX_RETRIES do
		local ok, err = pcall(function()
			(dataStore :: GlobalDataStore):UpdateAsync(getKey(userId), function()
				return {
					Cash = profile.Cash,
					PendingCash = profile.PendingCash,
					CarryingAnomalyId = profile.CarryingAnomalyId,
					CarryingMutation = profile.CarryingMutation,
					Capsules = profile.Capsules,
					UnlockedCapsules = profile.UnlockedCapsules,
					StabilityLevel = profile.StabilityLevel,
					SpeedLevel = profile.SpeedLevel,
					Rebirths = profile.Rebirths,
					Discovered = profile.Discovered,
					StabilizeCharges = profile.StabilizeCharges,
					CashBoostEndsAt = profile.CashBoostEndsAt,
					LastSaved = profile.LastSaved,
					Version = profile.Version,
				}, { userId }
			end)
		end)
		if ok then
			success = true
			break
		end
		local errStr = tostring(err)
		if isApiBlockedError(errStr) then
			storeAvailable = false
			warn("[DataService] DataStore bloqueado en Studio; usando memoria local en esta sesión.")
			success = true
			break
		end
		if attempt < MAX_RETRIES then
			task.wait(0.5 * attempt)
		else
			warn(("[DataService] Error guardando User_%d: %s"):format(userId, errStr))
		end
	end
	activeSaves -= 1
	return success
end

function DataService.Init()
	playerDataSyncRemote = Remotes.Get("PlayerDataSync")
	local ok, storeOrErr = pcall(function()
		return DataStoreService:GetDataStore(DATASTORE_NAME)
	end)
	if ok then
		dataStore = storeOrErr
	else
		storeAvailable = false
		warn("[DataService] No se pudo obtener DataStore; usando memoria local.")
	end

	task.spawn(function()
		while true do
			task.wait(AUTO_SAVE_INTERVAL)
			for _, player in ipairs(Players:GetPlayers()) do
				if isLoaded[player.UserId] then
					saveProfile(player)
				end
			end
		end
	end)

	game:BindToClose(function()
		for _, player in ipairs(Players:GetPlayers()) do
			if isLoaded[player.UserId] then
				task.spawn(saveProfile, player)
			end
		end
		local deadline = os.clock() + 8
		while activeSaves > 0 and os.clock() < deadline do
			task.wait(0.1)
		end
	end)
end

function DataService.LoadPlayer(player: Player): PlayerProfile
	local userId = player.UserId
	if profiles[userId] and isLoaded[userId] then
		return profiles[userId]
	end

	local loadedRaw: any = nil
	if storeAvailable and dataStore then
		for attempt = 1, MAX_RETRIES do
			local ok, result = pcall(function()
				return (dataStore :: GlobalDataStore):GetAsync(getKey(userId))
			end)
			if ok then
				loadedRaw = result
				break
			end
			local errStr = tostring(result)
			if isApiBlockedError(errStr) then
				storeAvailable = false
				warn("[DataService] API Services de Studio deshabilitado; usando perfil temporal en memoria.")
				break
			end
			if attempt < MAX_RETRIES then
				task.wait(0.5 * attempt)
			else
				warn(("[DataService] Error cargando User_%d: %s"):format(userId, errStr))
			end
		end
	end

	local profile = sanitizeProfile(loadedRaw)
	local now = os.time()
	local elapsed = math.clamp(now - profile.LastSaved, 0, AnomalyConfig.CAPSULES.OfflineCapSeconds)

	profiles[userId] = profile
	isLoaded[userId] = true

	local cashPerSec = DataService.GetTotalCashPerSec(player)
	if elapsed >= 5 and cashPerSec > 0 then
		local offlineGain = math.floor(elapsed * cashPerSec * AnomalyConfig.CAPSULES.OfflineRate)
		if offlineGain > 0 then
			profile.PendingCash += offlineGain
		end
	end
	profile.LastSaved = now

	return profile
end

function DataService.UnloadPlayer(player: Player)
	local userId = player.UserId
	if isLoaded[userId] then
		saveProfile(player)
	end
	isLoaded[userId] = nil
	profiles[userId] = nil
end

function DataService.IsLoaded(player: Player): boolean
	return isLoaded[player.UserId] == true
end

function DataService.GetProfile(player: Player): PlayerProfile?
	if not isLoaded[player.UserId] then
		return nil
	end
	return profiles[player.UserId]
end

function DataService.GetTotalCashPerSec(player: Player): number
	local profile = profiles[player.UserId]
	if not profile then
		return 0
	end
	local total = 0
	for _, slot in pairs(profile.Capsules) do
		total += AnomalyConfig.ComputeCashPerSec(slot.AnomalyId, slot.Mutation)
	end
	return total
end

function DataService.AddPendingCash(player: Player, amount: number)
	if not isLoaded[player.UserId] then
		return
	end
	if typeof(amount) ~= "number" or not math.isfinite(amount) or amount <= 0 then
		return
	end
	local profile = profiles[player.UserId]
	if profile then
		profile.PendingCash += math.floor(amount)
	end
end

function DataService.CollectPendingCash(player: Player): number
	if not isLoaded[player.UserId] then
		return 0
	end
	local profile = profiles[player.UserId]
	if not profile or profile.PendingCash <= 0 then
		return 0
	end
	local collected = profile.PendingCash
	profile.Cash += collected
	profile.PendingCash = 0
	return collected
end

function DataService.AddCash(player: Player, amount: number)
	if not isLoaded[player.UserId] then
		return
	end
	if typeof(amount) ~= "number" or not math.isfinite(amount) or amount <= 0 then
		return
	end
	local profile = profiles[player.UserId]
	if profile then
		profile.Cash += math.floor(amount)
	end
end

function DataService.SpendCash(player: Player, amount: number): boolean
	if not isLoaded[player.UserId] then
		return false
	end
	if typeof(amount) ~= "number" or not math.isfinite(amount) or amount <= 0 then
		return false
	end
	local cost = math.floor(amount)
	local profile = profiles[player.UserId]
	if not profile or profile.Cash < cost then
		return false
	end
	profile.Cash -= cost
	return true
end

function DataService.AddStabilizeCharge(player: Player, count: number)
	if not isLoaded[player.UserId] then
		return
	end
	if typeof(count) ~= "number" or not math.isfinite(count) or count <= 0 then
		return
	end
	local profile = profiles[player.UserId]
	if profile then
		profile.StabilizeCharges += math.floor(count)
	end
end

function DataService.ConsumeStabilizeCharge(player: Player): boolean
	if not isLoaded[player.UserId] then
		return false
	end
	local profile = profiles[player.UserId]
	if not profile or profile.StabilizeCharges <= 0 then
		return false
	end
	profile.StabilizeCharges -= 1
	return true
end

function DataService.ExtendCashBoost(player: Player, durationSeconds: number)
	if not isLoaded[player.UserId] then
		return
	end
	if typeof(durationSeconds) ~= "number" or not math.isfinite(durationSeconds) or durationSeconds <= 0 then
		return
	end
	local profile = profiles[player.UserId]
	if profile then
		local now = os.time()
		local base = math.max(now, profile.CashBoostEndsAt)
		profile.CashBoostEndsAt = base + math.floor(durationSeconds)
	end
end

function DataService.HasActiveCashBoost(player: Player): boolean
	local profile = profiles[player.UserId]
	if not isLoaded[player.UserId] or not profile then
		return false
	end
	return profile.CashBoostEndsAt > os.time()
end

function DataService.GetDiscoveryCount(player: Player): number
	local profile = profiles[player.UserId]
	if not profile then
		return 0
	end
	local count = 0
	for _, seen in pairs(profile.Discovered) do
		if seen then
			count += 1
		end
	end
	return count
end

function DataService.GetProgressionMultiplier(player: Player): number
	local profile = profiles[player.UserId]
	if not profile then
		return 1
	end
	local rebirthMult = 1 + (profile.Rebirths * AnomalyConfig.REBIRTH.MultiplierBonusPerRebirth)
	local discoveryMult = 1 + (DataService.GetDiscoveryCount(player) * AnomalyConfig.DISCOVERY_BONUS_PER_ENTRY)
	return rebirthMult * discoveryMult
end

function DataService.RegisterDiscovery(player: Player, anomalyId: string): boolean
	if not isLoaded[player.UserId] then
		return false
	end
	local profile = profiles[player.UserId]
	if not profile or not AnomalyConfig.GetAnomaly(anomalyId) then
		return false
	end
	if profile.Discovered[anomalyId] then
		return false
	end
	profile.Discovered[anomalyId] = true
	return true
end

function DataService.UnlockNextCapsule(player: Player): number?
	if not isLoaded[player.UserId] then
		return nil
	end
	local profile = profiles[player.UserId]
	if not profile or profile.UnlockedCapsules >= AnomalyConfig.CAPSULES.MaxCount then
		return nil
	end
	profile.UnlockedCapsules += 1
	return profile.UnlockedCapsules
end

function DataService.IncrementUpgrade(player: Player, upgradeKey: string): number?
	if not isLoaded[player.UserId] then
		return nil
	end
	local profile = profiles[player.UserId]
	if not profile then
		return nil
	end
	if upgradeKey == "Stability" then
		if profile.StabilityLevel >= AnomalyConfig.UPGRADES.Stability.MaxLevel then
			return nil
		end
		profile.StabilityLevel += 1
		return profile.StabilityLevel
	elseif upgradeKey == "Speed" then
		if profile.SpeedLevel >= AnomalyConfig.UPGRADES.Speed.MaxLevel then
			return nil
		end
		profile.SpeedLevel += 1
		return profile.SpeedLevel
	end
	return nil
end

function DataService.PerformRebirth(player: Player): boolean
	if not isLoaded[player.UserId] then
		return false
	end
	local profile = profiles[player.UserId]
	if not profile then
		return false
	end
	profile.Rebirths += 1
	profile.Cash = 0
	profile.PendingCash = 0
	profile.CarryingAnomalyId = nil
	profile.CarryingMutation = nil
	profile.Capsules = {}
	profile.UnlockedCapsules = AnomalyConfig.CAPSULES.InitialUnlocked
	profile.StabilityLevel = 0
	profile.SpeedLevel = 0
	return true
end

function DataService.SetCarrying(player: Player, anomalyId: string?, mutationId: string?): boolean
	if not isLoaded[player.UserId] then
		return false
	end
	local profile = profiles[player.UserId]
	if not profile then
		return false
	end
	if anomalyId == nil then
		profile.CarryingAnomalyId = nil
		profile.CarryingMutation = nil
		return true
	end
	if not AnomalyConfig.GetAnomaly(anomalyId) then
		return false
	end
	profile.CarryingAnomalyId = anomalyId
	profile.CarryingMutation = AnomalyConfig.GetMutation(mutationId).Id
	return true
end

function DataService.SetCapsule(player: Player, capsuleIndex: number, anomalyId: string?, mutationId: string?): boolean
	if not isLoaded[player.UserId] then
		return false
	end
	if typeof(capsuleIndex) ~= "number" or capsuleIndex < 1 or capsuleIndex > AnomalyConfig.CAPSULES.MaxCount then
		return false
	end
	local profile = profiles[player.UserId]
	if not profile then
		return false
	end

	local key = tostring(math.floor(capsuleIndex))
	if anomalyId == nil then
		profile.Capsules[key] = nil
		return true
	end

	if not AnomalyConfig.GetAnomaly(anomalyId) then
		return false
	end
	local mutation = AnomalyConfig.GetMutation(mutationId)
	profile.Capsules[key] = {
		AnomalyId = anomalyId,
		Mutation = mutation.Id,
	}
	return true
end

function DataService.SyncPlayer(player: Player, toastMessage: string?)
	if not isLoaded[player.UserId] or not playerDataSyncRemote then
		return
	end
	local profile = profiles[player.UserId]
	if not profile then
		return
	end

	local carryingDef = AnomalyConfig.GetAnomaly(profile.CarryingAnomalyId)
	local carryingMut = AnomalyConfig.GetMutation(profile.CarryingMutation)
	local baseCps = DataService.GetTotalCashPerSec(player)
	local progMult = DataService.GetProgressionMultiplier(player)
	local payload = {
		Cash = profile.Cash,
		PendingCash = profile.PendingCash,
		CashPerSec = math.floor(baseCps * progMult),
		ProgressionMult = progMult,
		UnlockedCapsules = profile.UnlockedCapsules,
		StabilityLevel = profile.StabilityLevel,
		SpeedLevel = profile.SpeedLevel,
		Rebirths = profile.Rebirths,
		Discovered = profile.Discovered,
		Carrying = if carryingDef
			then {
				Id = carryingDef.Id,
				DisplayName = carryingDef.DisplayName,
				Rarity = carryingDef.Rarity,
				Mutation = carryingMut.Id,
				MutationDisplayName = carryingMut.DisplayName,
				BaseCashPerSec = AnomalyConfig.ComputeCashPerSec(carryingDef.Id, carryingMut.Id),
			}
			else nil,
		Capsules = profile.Capsules,
		StabilizeCharges = profile.StabilizeCharges,
		CashBoostLeft = math.max(0, profile.CashBoostEndsAt - os.time()),
		Toast = toastMessage,
	}
	playerDataSyncRemote:FireClient(player, payload)
end

return DataService
