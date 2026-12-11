--!strict
-- Gestiona cápsulas, desbloqueo tycoon, mejoras, rebirths, sobrecarga e ingresos/s.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AnomalyConfig = require(Shared.Config.AnomalyConfig)
local Remotes = require(Shared.Net.Remotes)

local AnomalySpawnService = require(script.Parent.AnomalySpawnService)
local DataService = require(script.Parent.DataService)
local EscapeService = require(script.Parent.EscapeService)
local LabMapService = require(script.Parent.LabMapService)
local MonetizationService = require(script.Parent.MonetizationService)

local CAPSULE_TAG = "ContainmentCapsule"
local ACTION_COOLDOWN = 0.4

local CapsuleService = {}

local rng = Random.new()
local lastActionTick: { [number]: number } = {}
local lastOverloadTick: { [number]: number } = {}
local lastPadTouch: { [string]: number } = {}
local capsuleEffectRemote: RemoteEvent? = nil
local playFeedbackRemote: RemoteEvent? = nil

local function checkCooldown(player: Player): boolean
	local now = os.clock()
	if (now - (lastActionTick[player.UserId] or 0)) < ACTION_COOLDOWN then
		return false
	end
	lastActionTick[player.UserId] = now
	return true
end

local function checkPadDebounce(player: Player, padKey: string, interval: number): boolean
	local key = tostring(player.UserId) .. ":" .. padKey
	local now = os.clock()
	if (now - (lastPadTouch[key] or 0)) < interval then
		return false
	end
	lastPadTouch[key] = now
	return true
end

local function getPlayerFromHit(hit: BasePart): Player?
	local model = hit:FindFirstAncestorOfClass("Model")
	if not model then
		return nil
	end
	return Players:GetPlayerFromCharacter(model)
end

local function getPlayerPosition(player: Player): Vector3?
	local char = player.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if root and root:IsA("BasePart") then
		return root.Position
	end
	return nil
end

function CapsuleService.ApplySpeedUpgrade(player: Player)
	local profile = DataService.GetProfile(player)
	local char = player.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if not hum then
		return
	end
	local lvl = if profile then profile.SpeedLevel else 0
	local speed = AnomalyConfig.UPGRADES.Speed.BaseWalkSpeed + (lvl * AnomalyConfig.UPGRADES.Speed.BonusPerLevel)
	hum.WalkSpeed = speed
end

local function updateCapsuleVisual(capsule: Model, anomalyId: string?, mutationId: string?, isUnlocked: boolean?)
	local base = capsule:FindFirstChild("BasePedestal")
	local coreSlot = capsule:FindFirstChild("CoreSlot")
	if not base or not base:IsA("BasePart") or not coreSlot or not coreSlot:IsA("BasePart") then
		return
	end

	local oldCore = coreSlot:FindFirstChild("CoreVisual")
	if oldCore then
		oldCore:Destroy()
	end

	local billboard = base:FindFirstChild("StatusBillboard")
	local titleLabel = if billboard then billboard:FindFirstChild("Frame", true) and (billboard :: any).Frame:FindFirstChild("Title") else nil
	local subLabel = if billboard then billboard:FindFirstChild("Frame", true) and (billboard :: any).Frame:FindFirstChild("Sub") else nil

	local depositPrompt = base:FindFirstChild("DepositPrompt")
	local overloadPrompt = base:FindFirstChild("OverloadPrompt")
	local glass = capsule:FindFirstChild("GlassCylinder")
	local unlockPad = capsule:FindFirstChild("UnlockPad")

	local unlocked = if isUnlocked ~= nil then isUnlocked else (capsule:GetAttribute("Unlocked") == true)
	capsule:SetAttribute("Unlocked", unlocked)

	if unlockPad and unlockPad:IsA("BasePart") then
		local showPad = not unlocked
		unlockPad.Transparency = if showPad then 0 else 1
		local uPrompt = unlockPad:FindFirstChild("UnlockPrompt")
		if uPrompt and uPrompt:IsA("ProximityPrompt") then
			uPrompt.Enabled = showPad
		end
		local uGui = unlockPad:FindFirstChild("StatusBillboard")
		if uGui and uGui:IsA("BillboardGui") then
			uGui.Enabled = showPad
		end
	end

	local brokenUntil = capsule:GetAttribute("BrokenUntil")
	local isBroken = typeof(brokenUntil) == "number" and os.time() < brokenUntil
	local capsuleIndex = capsule:GetAttribute("CapsuleIndex")
	local idxText = tostring(capsuleIndex or "?")

	if not unlocked then
		capsule:SetAttribute("AnomalyId", "")
		capsule:SetAttribute("Mutation", "Stable")
		capsule:SetAttribute("CashPerSec", 0)
		if glass and glass:IsA("BasePart") then
			glass.Transparency = 0.88
		end
		if depositPrompt and depositPrompt:IsA("ProximityPrompt") then
			depositPrompt.Enabled = false
		end
		if overloadPrompt and overloadPrompt:IsA("ProximityPrompt") then
			overloadPrompt.Enabled = false
		end
		local cost = AnomalyConfig.GetCapsuleUnlockCost(tonumber(capsuleIndex) or 2)
		if titleLabel and titleLabel:IsA("TextLabel") then
			titleLabel.Text = ("Cápsula #%s [BLOQUEADA]"):format(idxText)
			titleLabel.TextColor3 = Color3.fromRGB(255, 200, 90)
		end
		if subLabel and subLabel:IsA("TextLabel") then
			subLabel.Text = ("Desbloquea por $%d"):format(cost)
			subLabel.TextColor3 = Color3.fromRGB(255, 225, 140)
		end
		return
	end

	if glass and glass:IsA("BasePart") then
		glass.Transparency = if isBroken then 0.96 else 0.62
	end

	local def = AnomalyConfig.GetAnomaly(anomalyId)
	if isBroken then
		capsule:SetAttribute("AnomalyId", "")
		capsule:SetAttribute("Mutation", "Stable")
		capsule:SetAttribute("CashPerSec", 0)
		if depositPrompt and depositPrompt:IsA("ProximityPrompt") then
			depositPrompt.Enabled = false
		end
		if overloadPrompt and overloadPrompt:IsA("ProximityPrompt") then
			overloadPrompt.Enabled = false
		end
		if titleLabel and titleLabel:IsA("TextLabel") then
			titleLabel.Text = "Cápsula #" .. idxText .. " [ROTA]"
			titleLabel.TextColor3 = Color3.fromRGB(255, 95, 95)
		end
		if subLabel and subLabel:IsA("TextLabel") then
			subLabel.Text = "Reparando cristal..."
			subLabel.TextColor3 = Color3.fromRGB(255, 170, 120)
		end
		return
	end

	if depositPrompt and depositPrompt:IsA("ProximityPrompt") then
		depositPrompt.Enabled = true
	end

	if not def then
		capsule:SetAttribute("AnomalyId", "")
		capsule:SetAttribute("Mutation", "Stable")
		capsule:SetAttribute("CashPerSec", 0)
		if overloadPrompt and overloadPrompt:IsA("ProximityPrompt") then
			overloadPrompt.Enabled = false
		end
		if titleLabel and titleLabel:IsA("TextLabel") then
			titleLabel.Text = "Cápsula #" .. idxText
			titleLabel.TextColor3 = Color3.fromRGB(240, 248, 255)
		end
		if subLabel and subLabel:IsA("TextLabel") then
			subLabel.Text = "Vacía — Deposita aquí"
			subLabel.TextColor3 = Color3.fromRGB(130, 235, 255)
		end
		return
	end

	local mut = AnomalyConfig.GetMutation(mutationId)
	local cashPerSec = AnomalyConfig.ComputeCashPerSec(def.Id, mut.Id)
	local coreColor = if mut.Id ~= "Stable" then mut.Color else def.Color

	capsule:SetAttribute("AnomalyId", def.Id)
	capsule:SetAttribute("Mutation", mut.Id)
	capsule:SetAttribute("CashPerSec", cashPerSec)

	if overloadPrompt and overloadPrompt:IsA("ProximityPrompt") then
		local nextMut = AnomalyConfig.GetNextMutation(mut.Id)
		local step = if nextMut then AnomalyConfig.GetOverloadStep(nextMut.Id) else nil
		if nextMut and step then
			local cost = AnomalyConfig.GetOverloadCost(def.Id, nextMut.Id)
			overloadPrompt.ActionText = ("Sobrecargar -> %s ($%d | %d%% riesgo)"):format(
				nextMut.DisplayName,
				cost,
				math.floor(step.BreakChance * 100)
			)
			overloadPrompt.Enabled = true
		else
			overloadPrompt.Enabled = false
		end
	end

	local visual = Instance.new("Part")
	visual.Name = "CoreVisual"
	visual.Shape = Enum.PartType.Ball
	visual.Size = Vector3.new(def.Size, def.Size, def.Size)
	visual.CFrame = coreSlot.CFrame
	visual.Anchored = true
	visual.CanCollide = false
	visual.Material = Enum.Material.Neon
	visual.Color = coreColor
	visual:SetAttribute("BaseY", coreSlot.Position.Y)
	visual.Parent = coreSlot

	local light = Instance.new("PointLight")
	light.Color = coreColor
	light.Range = 10
	light.Brightness = 1.5
	light.Parent = visual

	if titleLabel and titleLabel:IsA("TextLabel") then
		titleLabel.Text = ("%s [%s]"):format(def.DisplayName, mut.DisplayName)
		titleLabel.TextColor3 = coreColor
	end
	if subLabel and subLabel:IsA("TextLabel") then
		subLabel.Text = ("+$%d/s"):format(cashPerSec)
		subLabel.TextColor3 = Color3.fromRGB(120, 255, 160)
	end
end

local function updateUpgradePadsForStation(stationIndex: number, profile: DataService.PlayerProfile?)
	local station = LabMapService.GetStationModel(stationIndex)
	if not station then
		return
	end

	local function setPadLabel(padName: string, titleText: string, subText: string)
		local pad = station:FindFirstChild(padName)
		if not pad then
			return
		end
		local gui = pad:FindFirstChild("StatusBillboard")
		local sub = if gui then gui:FindFirstChild("Frame", true) and (gui :: any).Frame:FindFirstChild("Sub") else nil
		if sub and sub:IsA("TextLabel") then
			sub.Text = subText
		end
		local prompt = pad:FindFirstChild("UpgradePrompt")
		if prompt and prompt:IsA("ProximityPrompt") then
			prompt.ActionText = titleText
			prompt.ObjectText = subText
		end
	end

	if not profile then
		setPadLabel("UpgradePad_Stability", "+Estabilidad", "Nv.0 · $45")
		setPadLabel("UpgradePad_Speed", "+Velocidad", "Nv.0 · $60")
		setPadLabel("UpgradePad_Rebirth", "REBIRTH x2", "$15000")
		return
	end

	local stabCost = AnomalyConfig.GetUpgradeCost("Stability", profile.StabilityLevel)
	setPadLabel(
		"UpgradePad_Stability",
		"+Estabilidad",
		if stabCost
			then ("Nv.%d/%d · $%d"):format(profile.StabilityLevel, AnomalyConfig.UPGRADES.Stability.MaxLevel, stabCost)
			else "MÁXIMO"
	)

	local speedCost = AnomalyConfig.GetUpgradeCost("Speed", profile.SpeedLevel)
	setPadLabel(
		"UpgradePad_Speed",
		"+Velocidad",
		if speedCost
			then ("Nv.%d/%d · $%d"):format(profile.SpeedLevel, AnomalyConfig.UPGRADES.Speed.MaxLevel, speedCost)
			else "MÁXIMO"
	)

	local rebirthCost = AnomalyConfig.GetRebirthCost(profile.Rebirths)
	setPadLabel(
		"UpgradePad_Rebirth",
		("REBIRTH (x%d -> x%d)"):format(profile.Rebirths + 1, profile.Rebirths + 2),
		("Rebirths: %d · $%d"):format(profile.Rebirths, rebirthCost)
	)
end

local function handleDeposit(player: Player, capsule: Model, checkDistance: boolean)
	if not DataService.IsLoaded(player) or not checkCooldown(player) then
		return
	end
	if capsule:GetAttribute("OwnerUserId") ~= player.UserId then
		DataService.SyncPlayer(player, "Esta cápsula pertenece a otra estación.")
		return
	end
	if capsule:GetAttribute("Unlocked") ~= true then
		DataService.SyncPlayer(player, "Desbloquea esta cápsula primero en el pad amarillo.")
		return
	end

	local capsuleIndex = capsule:GetAttribute("CapsuleIndex")
	if typeof(capsuleIndex) ~= "number" or not math.isfinite(capsuleIndex) then
		return
	end
	if checkDistance then
		local base = capsule.PrimaryPart
		local playerPos = getPlayerPosition(player)
		if not base or not playerPos or (playerPos - base.Position).Magnitude > AnomalyConfig.CAPSULES.MaxInteractDistance then
			return
		end
	end

	local brokenUntil = capsule:GetAttribute("BrokenUntil")
	if typeof(brokenUntil) == "number" and os.time() < brokenUntil then
		DataService.SyncPlayer(player, "Cápsula en reparación, espera unos segundos.")
		return
	end

	local profile = DataService.GetProfile(player)
	if not profile or not profile.CarryingAnomalyId then
		DataService.SyncPlayer(player, "Primero captura una anomalía en el cráter.")
		return
	end

	local carryingId = profile.CarryingAnomalyId
	local carryingMut = AnomalyConfig.GetMutation(profile.CarryingMutation).Id
	if DataService.SetCapsule(player, capsuleIndex, carryingId, carryingMut) then
		DataService.SetCarrying(player, nil)
		AnomalySpawnService.SetCarryVisual(player, nil, nil)
		updateCapsuleVisual(capsule, carryingId, carryingMut, true)
		local def = AnomalyConfig.GetAnomaly(carryingId)
		local label = if def then def.DisplayName else carryingId
		DataService.SyncPlayer(player, ("Anomalía depositada: %s [%s]"):format(label, AnomalyConfig.GetMutation(carryingMut).DisplayName))
		if playFeedbackRemote then
			playFeedbackRemote:FireClient(player, {
				Sound = "PowerUp",
				Popup = "¡CONECTADA!",
				Color = Color3.fromRGB(95, 235, 255),
			})
		end
	end
end

local function handleUnlockCapsule(player: Player, capsuleIndex: number)
	if not DataService.IsLoaded(player) or not checkCooldown(player) then
		return
	end
	local profile = DataService.GetProfile(player)
	local stationIndex = LabMapService.GetPlayerStation(player)
	if not profile or not stationIndex then
		return
	end

	local nextIdx = profile.UnlockedCapsules + 1
	if capsuleIndex ~= nextIdx or nextIdx > AnomalyConfig.CAPSULES.MaxCount then
		if capsuleIndex > nextIdx then
			DataService.SyncPlayer(player, ("Desbloquea primero la Cápsula #%d."):format(nextIdx))
		end
		return
	end

	local cost = AnomalyConfig.GetCapsuleUnlockCost(nextIdx)
	if not DataService.SpendCash(player, cost) then
		DataService.SyncPlayer(player, ("Necesitas $%d para desbloquear Cápsula #%d."):format(cost, nextIdx))
		return
	end

	DataService.UnlockNextCapsule(player)
	local capsule = LabMapService.GetCapsuleModel(stationIndex, nextIdx)
	if capsule then
		updateCapsuleVisual(capsule, nil, nil, true)
	end
	DataService.SyncPlayer(player, ("¡Cápsula #%d desbloqueada!"):format(nextIdx))
	if playFeedbackRemote then
		playFeedbackRemote:FireClient(player, {
			Sound = "PowerUp",
			Popup = "¡CÁPSULA #" .. tostring(nextIdx) .. "!",
			Color = Color3.fromRGB(255, 215, 70),
		})
	end
end

local function handleBuyUpgrade(player: Player, upgradeKey: string)
	if not DataService.IsLoaded(player) or not checkCooldown(player) then
		return
	end
	local profile = DataService.GetProfile(player)
	local stationIndex = LabMapService.GetPlayerStation(player)
	if not profile or not stationIndex then
		return
	end

	local currentLvl = if upgradeKey == "Stability" then profile.StabilityLevel elseif upgradeKey == "Speed" then profile.SpeedLevel else nil
	if currentLvl == nil then
		return
	end

	local cost = AnomalyConfig.GetUpgradeCost(upgradeKey, currentLvl)
	if not cost then
		DataService.SyncPlayer(player, "Esta mejora ya está al nivel máximo.")
		return
	end
	if not DataService.SpendCash(player, cost) then
		DataService.SyncPlayer(player, ("Necesitas $%d para mejorar %s."):format(cost, upgradeKey))
		return
	end

	local newLvl = DataService.IncrementUpgrade(player, upgradeKey)
	if upgradeKey == "Speed" then
		CapsuleService.ApplySpeedUpgrade(player)
	end
	updateUpgradePadsForStation(stationIndex, profile)
	local label = if upgradeKey == "Stability" then "Estabilidad" else "Velocidad"
	DataService.SyncPlayer(player, ("¡%s mejorada a Nv.%d!"):format(label, newLvl or (currentLvl + 1)))
	if playFeedbackRemote then
		playFeedbackRemote:FireClient(player, {
			Sound = "PowerUp",
			Popup = ("¡%s Nv.%d!"):format(label, newLvl or (currentLvl + 1)),
			Color = Color3.fromRGB(115, 225, 255),
		})
	end
end

local function handleRebirth(player: Player)
	if not DataService.IsLoaded(player) or not checkCooldown(player) then
		return
	end
	local profile = DataService.GetProfile(player)
	local stationIndex = LabMapService.GetPlayerStation(player)
	if not profile or not stationIndex then
		return
	end

	local cost = AnomalyConfig.GetRebirthCost(profile.Rebirths)
	if not DataService.SpendCash(player, cost) then
		DataService.SyncPlayer(player, ("Necesitas $%d para hacer Rebirth."):format(cost))
		return
	end

	DataService.PerformRebirth(player)
	AnomalySpawnService.SetCarryVisual(player, nil, nil)
	CapsuleService.ApplySpeedUpgrade(player)
	CapsuleService.RestorePlayerCapsules(player)
	DataService.SyncPlayer(player, ("¡REBIRTH #%d! Multiplicador x%d"):format(profile.Rebirths, profile.Rebirths + 1))
	if playFeedbackRemote then
		playFeedbackRemote:FireClient(player, {
			Sound = "PowerUp",
			Popup = ("¡REBIRTH x%d!"):format(profile.Rebirths + 1),
			Color = Color3.fromRGB(205, 110, 255),
		})
	end
end

local function handleOverload(player: Player, capsule: Model, checkDistance: boolean)
	if not DataService.IsLoaded(player) then
		return
	end
	local nowClock = os.clock()
	if (nowClock - (lastOverloadTick[player.UserId] or 0)) < AnomalyConfig.OVERLOAD.CooldownSeconds then
		return
	end
	lastOverloadTick[player.UserId] = nowClock

	if capsule:GetAttribute("OwnerUserId") ~= player.UserId then
		DataService.SyncPlayer(player, "Solo puedes sobrecargar tus propias cápsulas.")
		return
	end

	local brokenUntil = capsule:GetAttribute("BrokenUntil")
	if typeof(brokenUntil) == "number" and os.time() < brokenUntil then
		DataService.SyncPlayer(player, "El cristal se está reparando.")
		return
	end

	if checkDistance then
		local base = capsule.PrimaryPart
		local playerPos = getPlayerPosition(player)
		if not base or not playerPos or (playerPos - base.Position).Magnitude > AnomalyConfig.CAPSULES.MaxInteractDistance then
			return
		end
	end

	local capsuleIndex = capsule:GetAttribute("CapsuleIndex")
	if typeof(capsuleIndex) ~= "number" or not math.isfinite(capsuleIndex) then
		return
	end

	local profile = DataService.GetProfile(player)
	if not profile then
		return
	end
	local slot = profile.Capsules[tostring(math.floor(capsuleIndex))]
	if not slot then
		DataService.SyncPlayer(player, "Esta cápsula está vacía.")
		return
	end

	local nextMut = AnomalyConfig.GetNextMutation(slot.Mutation)
	local step = if nextMut then AnomalyConfig.GetOverloadStep(nextMut.Id) else nil
	if not nextMut or not step then
		DataService.SyncPlayer(player, "Esta anomalía ya alcanzó la mutación máxima.")
		return
	end

	local cost = AnomalyConfig.GetOverloadCost(slot.AnomalyId, nextMut.Id)
	if not DataService.SpendCash(player, cost) then
		DataService.SyncPlayer(player, ("Necesitas $%d para sobrecargar."):format(cost))
		return
	end

	local def = AnomalyConfig.GetAnomaly(slot.AnomalyId)
	local displayName = if def then def.DisplayName else slot.AnomalyId
	local usedStabilizer = DataService.ConsumeStabilizeCharge(player)
	local stabilityReduction = profile.StabilityLevel * AnomalyConfig.UPGRADES.Stability.RiskReductionPerLevel
	local effectiveBreakChance = if usedStabilizer
		then 0
		else math.max(0.05, step.BreakChance * math.max(0.2, MonetizationService.GetBreakChanceModifier(player) - stabilityReduction))

	if rng:NextNumber() < effectiveBreakChance then
		local lostAnomalyId = slot.AnomalyId
		local lostMutationId = slot.Mutation
		DataService.SetCapsule(player, capsuleIndex, nil, nil)
		capsule:SetAttribute("BrokenUntil", os.time() + AnomalyConfig.OVERLOAD.RepairSeconds)
		updateCapsuleVisual(capsule, nil, nil, true)

		if capsuleEffectRemote then
			capsuleEffectRemote:FireAllClients({
				Kind = "CapsuleBreak",
				Capsule = capsule,
			})
		end
		if playFeedbackRemote then
			playFeedbackRemote:FireClient(player, {
				Sound = "GlassBreak",
				Popup = "¡CRISTAL ROTO!",
				Color = Color3.fromRGB(255, 85, 85),
				Shake = true,
			})
		end

		local coreSlot = capsule:FindFirstChild("CoreSlot")
		local spawnPos = if coreSlot and coreSlot:IsA("BasePart")
			then coreSlot.Position
			else capsule:GetPivot().Position + Vector3.new(0, 4, 0)
		EscapeService.SpawnEscapedAnomaly(spawnPos, lostAnomalyId, lostMutationId, player.DisplayName)
		DataService.SyncPlayer(player, ("¡CRISTAL ROTO! %s escapó al laboratorio."):format(displayName))

		task.delay(AnomalyConfig.OVERLOAD.RepairSeconds, function()
			if not capsule.Parent then
				return
			end
			capsule:SetAttribute("BrokenUntil", 0)
			local currentOwner = capsule:GetAttribute("OwnerUserId")
			if currentOwner == player.UserId and player.Parent and DataService.IsLoaded(player) then
				local p = DataService.GetProfile(player)
				local unlocked = if p then (math.floor(capsuleIndex) <= p.UnlockedCapsules) else false
				local restoredSlot = if p then p.Capsules[tostring(math.floor(capsuleIndex))] else nil
				if restoredSlot then
					updateCapsuleVisual(capsule, restoredSlot.AnomalyId, restoredSlot.Mutation, unlocked)
				else
					updateCapsuleVisual(capsule, nil, nil, unlocked)
				end
			else
				updateCapsuleVisual(capsule, nil, nil, math.floor(capsuleIndex) <= AnomalyConfig.CAPSULES.InitialUnlocked)
			end
		end)
		return
	end

	DataService.SetCapsule(player, capsuleIndex, slot.AnomalyId, nextMut.Id)
	updateCapsuleVisual(capsule, slot.AnomalyId, nextMut.Id, true)
	if capsuleEffectRemote then
		capsuleEffectRemote:FireAllClients({
			Kind = "OverloadSuccess",
			Capsule = capsule,
			Color = nextMut.Color,
		})
	end
	if playFeedbackRemote then
		playFeedbackRemote:FireClient(player, {
			Sound = "PowerUp",
			Popup = "¡" .. nextMut.DisplayName .. "!",
			Color = nextMut.Color,
		})
	end
	if usedStabilizer then
		DataService.SyncPlayer(player, ("¡Sobrecarga protegida! %s [%s]"):format(displayName, nextMut.DisplayName))
	else
		DataService.SyncPlayer(player, ("¡Sobrecarga exitosa! %s [%s]"):format(displayName, nextMut.DisplayName))
	end
end

local function handleCollect(player: Player, silentIfEmpty: boolean?)
	if not DataService.IsLoaded(player) or not checkCooldown(player) then
		return
	end
	local gained = DataService.CollectPendingCash(player)
	if gained > 0 then
		DataService.SyncPlayer(player, ("+$%d cobrados"):format(gained))
		if playFeedbackRemote then
			playFeedbackRemote:FireClient(player, {
				Sound = "Coin",
				Popup = "+$" .. tostring(gained),
				Color = Color3.fromRGB(90, 255, 145),
			})
		end
	elseif not silentIfEmpty then
		DataService.SyncPlayer(player, "No tienes efectivo pendiente por cobrar.")
	end
end

function CapsuleService.RestorePlayerCapsules(player: Player)
	local stationIndex = LabMapService.GetPlayerStation(player)
	local profile = DataService.GetProfile(player)
	if not stationIndex or not profile then
		return
	end

	for index = 1, AnomalyConfig.CAPSULES.MaxCount do
		local capsule = LabMapService.GetCapsuleModel(stationIndex, index)
		if capsule then
			local unlocked = index <= profile.UnlockedCapsules
			local slot = profile.Capsules[tostring(index)]
			if slot and unlocked then
				updateCapsuleVisual(capsule, slot.AnomalyId, slot.Mutation, true)
			else
				updateCapsuleVisual(capsule, nil, nil, unlocked)
			end
		end
	end
	updateUpgradePadsForStation(stationIndex, profile)
end

function CapsuleService.ClearStationCapsules(stationIndex: number)
	for index = 1, AnomalyConfig.CAPSULES.MaxCount do
		local capsule = LabMapService.GetCapsuleModel(stationIndex, index)
		if capsule then
			capsule:SetAttribute("BrokenUntil", 0)
			updateCapsuleVisual(capsule, nil, nil, index <= AnomalyConfig.CAPSULES.InitialUnlocked)
		end
	end
	updateUpgradePadsForStation(stationIndex, nil)
end

function CapsuleService.Init()
	capsuleEffectRemote = Remotes.Get("CapsuleEffect")
	playFeedbackRemote = Remotes.Get("PlayFeedback")

	for _, inst in ipairs(CollectionService:GetTagged(CAPSULE_TAG)) do
		if inst:IsA("Model") then
			local base = inst:FindFirstChild("BasePedestal")
			local prompt = if base then base:FindFirstChild("DepositPrompt") else nil
			if prompt and prompt:IsA("ProximityPrompt") then
				prompt.Triggered:Connect(function(player: Player)
					handleDeposit(player, inst, true)
				end)
			end
			local overloadPrompt = if base then base:FindFirstChild("OverloadPrompt") else nil
			if overloadPrompt and overloadPrompt:IsA("ProximityPrompt") then
				overloadPrompt.Triggered:Connect(function(player: Player)
					handleOverload(player, inst, true)
				end)
			end
			local unlockPad = inst:FindFirstChild("UnlockPad")
			if unlockPad and unlockPad:IsA("BasePart") then
				local cIdx = inst:GetAttribute("CapsuleIndex")
				local sIdx = inst:GetAttribute("StationIndex")
				local uPrompt = unlockPad:FindFirstChild("UnlockPrompt")
				if uPrompt and uPrompt:IsA("ProximityPrompt") then
					uPrompt.Triggered:Connect(function(player: Player)
						if LabMapService.GetPlayerStation(player) == sIdx and typeof(cIdx) == "number" then
							handleUnlockCapsule(player, cIdx)
						end
					end)
				end
				unlockPad.Touched:Connect(function(hit: BasePart)
					local p = getPlayerFromHit(hit)
					if p and LabMapService.GetPlayerStation(p) == sIdx and typeof(cIdx) == "number" and checkPadDebounce(p, "unlock_" .. tostring(cIdx), 0.9) then
						handleUnlockCapsule(p, cIdx)
					end
				end)
			end
		end
	end

	for stationIndex = 1, AnomalyConfig.STATIONS.Count do
		local station = LabMapService.GetStationModel(stationIndex)
		if station then
			local pad = station:FindFirstChild("CollectPad")
			if pad and pad:IsA("BasePart") then
				local prompt = pad:FindFirstChild("CollectPrompt")
				if prompt and prompt:IsA("ProximityPrompt") then
					prompt.Triggered:Connect(function(player: Player)
						if LabMapService.GetPlayerStation(player) == stationIndex then
							handleCollect(player, false)
						else
							DataService.SyncPlayer(player, "Esta terminal pertenece a otro jugador.")
						end
					end)
				end
				pad.Touched:Connect(function(hit: BasePart)
					local p = getPlayerFromHit(hit)
					if p and LabMapService.GetPlayerStation(p) == stationIndex and checkPadDebounce(p, "collect", 0.7) then
						handleCollect(p, true)
					end
				end)
			end

			for _, upKey in ipairs({ "Stability", "Speed", "Rebirth" }) do
				local upPad = station:FindFirstChild("UpgradePad_" .. upKey)
				if upPad and upPad:IsA("BasePart") then
					local upPrompt = upPad:FindFirstChild("UpgradePrompt")
					if upPrompt and upPrompt:IsA("ProximityPrompt") then
						upPrompt.Triggered:Connect(function(player: Player)
							if LabMapService.GetPlayerStation(player) == stationIndex then
								if upKey == "Rebirth" then
									handleRebirth(player)
								else
									handleBuyUpgrade(player, upKey)
								end
							end
						end)
					end
					upPad.Touched:Connect(function(hit: BasePart)
						local p = getPlayerFromHit(hit)
						if p and LabMapService.GetPlayerStation(p) == stationIndex and checkPadDebounce(p, "up_" .. upKey, 1.0) then
							if upKey == "Rebirth" then
								handleRebirth(p)
							else
								handleBuyUpgrade(p, upKey)
							end
						end
					end)
				end
			end
		end
	end

	Remotes.Get("DepositAnomaly").OnServerEvent:Connect(function(player: Player, capsuleIndex: any)
		if typeof(capsuleIndex) ~= "number" or not math.isfinite(capsuleIndex) then
			return
		end
		local idx = math.floor(capsuleIndex)
		if idx < 1 or idx > AnomalyConfig.CAPSULES.MaxCount then
			return
		end
		local stationIndex = LabMapService.GetPlayerStation(player)
		local capsule = if stationIndex then LabMapService.GetCapsuleModel(stationIndex, idx) else nil
		if capsule then
			handleDeposit(player, capsule, true)
		end
	end)

	Remotes.Get("OverloadCapsule").OnServerEvent:Connect(function(player: Player, capsuleIndex: any)
		if typeof(capsuleIndex) ~= "number" or not math.isfinite(capsuleIndex) then
			return
		end
		local idx = math.floor(capsuleIndex)
		if idx < 1 or idx > AnomalyConfig.CAPSULES.MaxCount then
			return
		end
		local stationIndex = LabMapService.GetPlayerStation(player)
		local capsule = if stationIndex then LabMapService.GetCapsuleModel(stationIndex, idx) else nil
		if capsule then
			handleOverload(player, capsule, true)
		end
	end)

	Remotes.Get("UnlockCapsule").OnServerEvent:Connect(function(player: Player, capsuleIndex: any)
		if typeof(capsuleIndex) ~= "number" or not math.isfinite(capsuleIndex) then
			return
		end
		handleUnlockCapsule(player, math.floor(capsuleIndex))
	end)

	Remotes.Get("BuyUpgrade").OnServerEvent:Connect(function(player: Player, upgradeKey: any)
		if typeof(upgradeKey) == "string" then
			handleBuyUpgrade(player, upgradeKey)
		end
	end)

	Remotes.Get("TriggerRebirth").OnServerEvent:Connect(function(player: Player)
		handleRebirth(player)
	end)

	Remotes.Get("CollectCash").OnServerEvent:Connect(function(player: Player)
		handleCollect(player, false)
	end)

	task.spawn(function()
		while true do
			task.wait(AnomalyConfig.CAPSULES.IncomeTickSeconds)
			for _, player in ipairs(Players:GetPlayers()) do
				if DataService.IsLoaded(player) then
					local baseCps = DataService.GetTotalCashPerSec(player)
					local totalMult = DataService.GetProgressionMultiplier(player) * MonetizationService.GetIncomeMultiplier(player)
					local cps = math.floor(baseCps * totalMult)
					if cps > 0 then
						DataService.AddPendingCash(player, cps)
					end
					DataService.SyncPlayer(player)
				end
			end
		end
	end)
end

return CapsuleService
