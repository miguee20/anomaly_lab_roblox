--!strict
-- Gestiona cápsulas de contención, depósitos, restauración de visuales y cobro por segundo.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AnomalyConfig = require(Shared.Config.AnomalyConfig)
local Remotes = require(Shared.Net.Remotes)

local DataService = require(script.Parent.DataService)
local EscapeService = require(script.Parent.EscapeService)
local LabMapService = require(script.Parent.LabMapService)
local MonetizationService = require(script.Parent.MonetizationService)

local CAPSULE_TAG = "ContainmentCapsule"
local ACTION_COOLDOWN = 0.35

local CapsuleService = {}

local rng = Random.new()
local lastActionTick: { [number]: number } = {}
local lastOverloadTick: { [number]: number } = {}
local capsuleEffectRemote: RemoteEvent? = nil

local function checkCooldown(player: Player): boolean
	local now = os.clock()
	if (now - (lastActionTick[player.UserId] or 0)) < ACTION_COOLDOWN then
		return false
	end
	lastActionTick[player.UserId] = now
	return true
end

local function getPlayerPosition(player: Player): Vector3?
	local char = player.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if root and root:IsA("BasePart") then
		return root.Position
	end
	return nil
end

local function updateCapsuleVisual(capsule: Model, anomalyId: string?, mutationId: string?)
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
	local brokenUntil = capsule:GetAttribute("BrokenUntil")
	local isBroken = typeof(brokenUntil) == "number" and os.time() < brokenUntil

	if glass and glass:IsA("BasePart") then
		glass.Transparency = if isBroken then 0.96 else 0.65
	end

	local def = AnomalyConfig.GetAnomaly(anomalyId)
	local capsuleIndex = capsule:GetAttribute("CapsuleIndex")
	local idxText = tostring(capsuleIndex or "?")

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
			titleLabel.TextColor3 = Color3.fromRGB(235, 245, 255)
		end
		if subLabel and subLabel:IsA("TextLabel") then
			subLabel.Text = "Vacía — Deposita aquí"
			subLabel.TextColor3 = Color3.fromRGB(130, 230, 255)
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
	visual.Parent = coreSlot

	local light = Instance.new("PointLight")
	light.Color = coreColor
	light.Range = 10
	light.Brightness = 1.4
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

local function handleDeposit(player: Player, capsule: Model, checkDistance: boolean)
	if not DataService.IsLoaded(player) then
		return
	end
	if not checkCooldown(player) then
		return
	end

	local ownerId = capsule:GetAttribute("OwnerUserId")
	if ownerId ~= player.UserId then
		DataService.SyncPlayer(player, "Esta cápsula pertenece a otra estación.")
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
	if not profile then
		return
	end
	local carryingId = profile.CarryingAnomalyId
	if not carryingId then
		DataService.SyncPlayer(player, "Primero captura una anomalía en el cráter.")
		return
	end

	local carryingMut = AnomalyConfig.GetMutation(profile.CarryingMutation).Id
	if DataService.SetCapsule(player, capsuleIndex, carryingId, carryingMut) then
		DataService.SetCarrying(player, nil)
		updateCapsuleVisual(capsule, carryingId, carryingMut)
		local def = AnomalyConfig.GetAnomaly(carryingId)
		local label = if def then def.DisplayName else carryingId
		DataService.SyncPlayer(player, ("Anomalía depositada: %s [%s]"):format(label, AnomalyConfig.GetMutation(carryingMut).DisplayName))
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

	local ownerId = capsule:GetAttribute("OwnerUserId")
	if ownerId ~= player.UserId then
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
	local effectiveBreakChance = if usedStabilizer
		then 0
		else math.max(0.05, step.BreakChance * MonetizationService.GetBreakChanceModifier(player))

	if rng:NextNumber() < effectiveBreakChance then
		-- Ruptura: escapa la anomalía y la cápsula entra en reparación
		local lostAnomalyId = slot.AnomalyId
		local lostMutationId = slot.Mutation
		DataService.SetCapsule(player, capsuleIndex, nil, nil)
		capsule:SetAttribute("BrokenUntil", os.time() + AnomalyConfig.OVERLOAD.RepairSeconds)
		updateCapsuleVisual(capsule, nil, nil)

		if capsuleEffectRemote then
			capsuleEffectRemote:FireAllClients({
				Kind = "CapsuleBreak",
				Capsule = capsule,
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
				local restoredSlot = if p then p.Capsules[tostring(math.floor(capsuleIndex))] else nil
				if restoredSlot then
					updateCapsuleVisual(capsule, restoredSlot.AnomalyId, restoredSlot.Mutation)
				else
					updateCapsuleVisual(capsule, nil, nil)
				end
			else
				updateCapsuleVisual(capsule, nil, nil)
			end
		end)
		return
	end

	-- Éxito en sobrecarga
	DataService.SetCapsule(player, capsuleIndex, slot.AnomalyId, nextMut.Id)
	updateCapsuleVisual(capsule, slot.AnomalyId, nextMut.Id)
	if capsuleEffectRemote then
		capsuleEffectRemote:FireAllClients({
			Kind = "OverloadSuccess",
			Capsule = capsule,
			Color = nextMut.Color,
		})
	end
	if usedStabilizer then
		DataService.SyncPlayer(player, ("¡Sobrecarga protegida! %s [%s]"):format(displayName, nextMut.DisplayName))
	else
		DataService.SyncPlayer(player, ("¡Sobrecarga exitosa! %s [%s]"):format(displayName, nextMut.DisplayName))
	end
end

local function handleCollect(player: Player)
	if not DataService.IsLoaded(player) then
		return
	end
	if not checkCooldown(player) then
		return
	end

	local gained = DataService.CollectPendingCash(player)
	if gained > 0 then
		DataService.SyncPlayer(player, ("+$%d cobrados"):format(gained))
	else
		DataService.SyncPlayer(player, "No tienes efectivo pendiente por cobrar.")
	end
end

function CapsuleService.RestorePlayerCapsules(player: Player)
	local stationIndex = LabMapService.GetPlayerStation(player)
	local profile = DataService.GetProfile(player)
	if not stationIndex or not profile then
		return
	end

	for index = 1, AnomalyConfig.CAPSULES.InitialCount do
		local capsule = LabMapService.GetCapsuleModel(stationIndex, index)
		if capsule then
			local slot = profile.Capsules[tostring(index)]
			if slot then
				updateCapsuleVisual(capsule, slot.AnomalyId, slot.Mutation)
			else
				updateCapsuleVisual(capsule, nil, nil)
			end
		end
	end
end

function CapsuleService.ClearStationCapsules(stationIndex: number)
	for index = 1, AnomalyConfig.CAPSULES.InitialCount do
		local capsule = LabMapService.GetCapsuleModel(stationIndex, index)
		if capsule then
			capsule:SetAttribute("BrokenUntil", 0)
			updateCapsuleVisual(capsule, nil, nil)
		end
	end
end

function CapsuleService.Init()
	capsuleEffectRemote = Remotes.Get("CapsuleEffect")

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
		end
	end

	for stationIndex = 1, AnomalyConfig.STATIONS.Count do
		local station = LabMapService.GetStationModel(stationIndex)
		local pad = if station then station:FindFirstChild("CollectPad") else nil
		local prompt = if pad then pad:FindFirstChild("CollectPrompt") else nil
		if prompt and prompt:IsA("ProximityPrompt") then
			prompt.Triggered:Connect(function(player: Player)
				if LabMapService.GetPlayerStation(player) == stationIndex then
					handleCollect(player)
				else
					DataService.SyncPlayer(player, "Esta terminal pertenece a otro jugador.")
				end
			end)
		end
	end

	local depositRemote = Remotes.Get("DepositAnomaly")
	depositRemote.OnServerEvent:Connect(function(player: Player, capsuleIndex: any)
		if typeof(capsuleIndex) ~= "number" or not math.isfinite(capsuleIndex) then
			return
		end
		local idx = math.floor(capsuleIndex)
		if idx < 1 or idx > AnomalyConfig.CAPSULES.InitialCount then
			return
		end
		local stationIndex = LabMapService.GetPlayerStation(player)
		if not stationIndex then
			return
		end
		local capsule = LabMapService.GetCapsuleModel(stationIndex, idx)
		if capsule then
			handleDeposit(player, capsule, true)
		end
	end)

	local overloadRemote = Remotes.Get("OverloadCapsule")
	overloadRemote.OnServerEvent:Connect(function(player: Player, capsuleIndex: any)
		if typeof(capsuleIndex) ~= "number" or not math.isfinite(capsuleIndex) then
			return
		end
		local idx = math.floor(capsuleIndex)
		if idx < 1 or idx > AnomalyConfig.CAPSULES.InitialCount then
			return
		end
		local stationIndex = LabMapService.GetPlayerStation(player)
		if not stationIndex then
			return
		end
		local capsule = LabMapService.GetCapsuleModel(stationIndex, idx)
		if capsule then
			handleOverload(player, capsule, true)
		end
	end)

	local collectRemote = Remotes.Get("CollectCash")
	collectRemote.OnServerEvent:Connect(function(player: Player)
		handleCollect(player)
	end)

	-- Loop de ingresos pasivos cada 1 segundo
	task.spawn(function()
		while true do
			task.wait(AnomalyConfig.CAPSULES.IncomeTickSeconds)
			for _, player in ipairs(Players:GetPlayers()) do
				if DataService.IsLoaded(player) then
					local cps = DataService.GetTotalCashPerSec(player) * MonetizationService.GetIncomeMultiplier(player)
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
