--!strict
-- Gestiona cápsulas de contención, depósitos, restauración de visuales y cobro por segundo.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AnomalyConfig = require(Shared.Config.AnomalyConfig)
local Remotes = require(Shared.Net.Remotes)

local DataService = require(script.Parent.DataService)
local LabMapService = require(script.Parent.LabMapService)

local CAPSULE_TAG = "ContainmentCapsule"
local ACTION_COOLDOWN = 0.35

local CapsuleService = {}

local lastActionTick: { [number]: number } = {}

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

	local def = AnomalyConfig.GetAnomaly(anomalyId)
	local capsuleIndex = capsule:GetAttribute("CapsuleIndex")
	local idxText = tostring(capsuleIndex or "?")

	if not def then
		capsule:SetAttribute("AnomalyId", "")
		capsule:SetAttribute("Mutation", "Stable")
		capsule:SetAttribute("CashPerSec", 0)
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

	capsule:SetAttribute("AnomalyId", def.Id)
	capsule:SetAttribute("Mutation", mut.Id)
	capsule:SetAttribute("CashPerSec", cashPerSec)

	local visual = Instance.new("Part")
	visual.Name = "CoreVisual"
	visual.Shape = Enum.PartType.Ball
	visual.Size = Vector3.new(def.Size, def.Size, def.Size)
	visual.CFrame = coreSlot.CFrame
	visual.Anchored = true
	visual.CanCollide = false
	visual.Material = Enum.Material.Neon
	visual.Color = def.Color
	visual.Parent = coreSlot

	local light = Instance.new("PointLight")
	light.Color = def.Color
	light.Range = 10
	light.Brightness = 1.4
	light.Parent = visual

	if titleLabel and titleLabel:IsA("TextLabel") then
		titleLabel.Text = ("%s [%s]"):format(def.DisplayName, mut.DisplayName)
		titleLabel.TextColor3 = def.Color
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

	local profile = DataService.GetProfile(player)
	if not profile then
		return
	end
	local carryingId = profile.CarryingAnomalyId
	if not carryingId then
		DataService.SyncPlayer(player, "Primero captura una anomalía en el cráter.")
		return
	end

	if DataService.SetCapsule(player, capsuleIndex, carryingId, "Stable") then
		DataService.SetCarrying(player, nil)
		updateCapsuleVisual(capsule, carryingId, "Stable")
		local def = AnomalyConfig.GetAnomaly(carryingId)
		local label = if def then def.DisplayName else carryingId
		DataService.SyncPlayer(player, ("Anomalía depositada: %s"):format(label))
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
			updateCapsuleVisual(capsule, nil, nil)
		end
	end
end

function CapsuleService.Init()
	for _, inst in ipairs(CollectionService:GetTagged(CAPSULE_TAG)) do
		if inst:IsA("Model") then
			local base = inst:FindFirstChild("BasePedestal")
			local prompt = if base then base:FindFirstChild("DepositPrompt") else nil
			if prompt and prompt:IsA("ProximityPrompt") then
				prompt.Triggered:Connect(function(player: Player)
					handleDeposit(player, inst, true)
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
					local cps = DataService.GetTotalCashPerSec(player)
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
