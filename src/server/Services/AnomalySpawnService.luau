--!strict
-- Genera núcleos de anomalías en el cráter central y valida su captura en el servidor.

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AnomalyConfig = require(Shared.Config.AnomalyConfig)
local Remotes = require(Shared.Net.Remotes)

local DataService = require(script.Parent.DataService)
local LabMapService = require(script.Parent.LabMapService)
local MonetizationService = require(script.Parent.MonetizationService)

local NODE_TAG = "AnomalyNode"
local CARRY_ORB_TAG = "CarryOrb"
local CAPTURE_COOLDOWN = 0.35

local AnomalySpawnService = {}

local rng = Random.new()
local activeById: { [string]: Part } = {}
local lastCaptureTick: { [number]: number } = {}
local playFeedbackRemote: RemoteEvent? = nil

function AnomalySpawnService.SetCarryVisual(player: Player, anomalyId: string?, mutationId: string?)
	local char = player.Character
	if not char then
		return
	end
	local old = char:FindFirstChild("CarryOrb")
	if old then
		old:Destroy()
	end

	local def = AnomalyConfig.GetAnomaly(anomalyId)
	if not def then
		return
	end
	local root = char:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end

	local mut = AnomalyConfig.GetMutation(mutationId)
	local orbColor = if mut.Id ~= "Stable" then mut.Color else def.Color

	local orb = Instance.new("Part")
	orb.Name = "CarryOrb"
	orb.Shape = Enum.PartType.Ball
	orb.Size = Vector3.new(1.5, 1.5, 1.5)
	orb.CFrame = root.CFrame * CFrame.new(0, 3.8, 0)
	orb.Anchored = false
	orb.CanCollide = false
	orb.Massless = true
	orb.Material = Enum.Material.Neon
	orb.Color = orbColor
	orb:SetAttribute("BaseOffsetY", 3.8)

	local light = Instance.new("PointLight")
	light.Color = orbColor
	light.Range = 9
	light.Brightness = 1.5
	light.Parent = orb

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = orb
	weld.Parent = orb

	orb.Parent = char
	CollectionService:AddTag(orb, CARRY_ORB_TAG)
end

local function getPlayerPosition(player: Player): Vector3?
	local char = player.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if root and root:IsA("BasePart") then
		return root.Position
	end
	return nil
end

local function tryCaptureNode(player: Player, node: Part)
	if not node.Parent or not DataService.IsLoaded(player) then
		return
	end

	local now = os.clock()
	if (now - (lastCaptureTick[player.UserId] or 0)) < CAPTURE_COOLDOWN then
		return
	end
	lastCaptureTick[player.UserId] = now

	local profile = DataService.GetProfile(player)
	if not profile then
		return
	end
	if profile.CarryingAnomalyId ~= nil then
		DataService.SyncPlayer(player, "Ya llevas una anomalía. Deposítala en tu cápsula.")
		return
	end

	local playerPos = getPlayerPosition(player)
	if not playerPos or (playerPos - node.Position).Magnitude > AnomalyConfig.CAPSULES.MaxInteractDistance then
		return
	end

	local anomalyId = node:GetAttribute("AnomalyId")
	local nodeId = node:GetAttribute("NodeId")
	local def = AnomalyConfig.GetAnomaly(if typeof(anomalyId) == "string" then anomalyId else nil)
	if not def then
		return
	end

	if typeof(nodeId) == "string" then
		activeById[nodeId] = nil
	end
	node:Destroy()

	DataService.SetCarrying(player, def.Id)
	AnomalySpawnService.SetCarryVisual(player, def.Id, "Stable")
	local isNew = DataService.RegisterDiscovery(player, def.Id)
	local toast = if isNew
		then ("¡NUEVO DESCUBRIMIENTO! %s ($%d/s)"):format(def.DisplayName, def.BaseCashPerSec)
		else ("Capturaste: %s ($%d/s)"):format(def.DisplayName, def.BaseCashPerSec)
	DataService.SyncPlayer(player, toast)
	if playFeedbackRemote then
		playFeedbackRemote:FireClient(player, {
			Sound = "PowerUp",
			Popup = if isNew then "¡NUEVO! " .. def.DisplayName else "+" .. def.DisplayName,
			Color = def.Color,
		})
	end
end

local function spawnNode()
	local nodesFolder = LabMapService.GetActiveNodesFolder()
	local count = #nodesFolder:GetChildren()
	if count >= AnomalyConfig.CRATER.MaxActiveNodes then
		return
	end

	local def = AnomalyConfig.RollAnomaly(rng)
	if MonetizationService.IsQuantumStormActive() then
		local bonusRoll = AnomalyConfig.RollAnomaly(rng)
		if bonusRoll.BaseCashPerSec > def.BaseCashPerSec then
			def = bonusRoll
		end
	end
	local nodeId = HttpService:GenerateGUID(false)
	local angle = rng:NextNumber(0, math.pi * 2)
	local radius = math.sqrt(rng:NextNumber(0, 1)) * (AnomalyConfig.CRATER.Radius - 3)
	local pos = Vector3.new(math.cos(angle) * radius, 2.8, math.sin(angle) * radius)

	local node = Instance.new("Part")
	node.Name = "Node_" .. def.Id
	node.Shape = Enum.PartType.Ball
	node.Size = Vector3.new(def.Size, def.Size, def.Size)
	node.Position = pos
	node.Anchored = true
	node.CanCollide = false
	node.Material = Enum.Material.Neon
	node.Color = def.Color
	node:SetAttribute("BaseY", pos.Y)

	node:SetAttribute("NodeId", nodeId)
	node:SetAttribute("AnomalyId", def.Id)
	node:SetAttribute("Rarity", def.Rarity)
	node:SetAttribute("ExpiresAt", os.time() + AnomalyConfig.CRATER.NodeLifetimeSeconds)

	-- Anillo orbital visual alrededor del núcleo
	local ring = Instance.new("Part")
	ring.Name = "OrbitalRing"
	ring.Size = Vector3.new(def.Size * 1.45, 0.18, def.Size * 1.45)
	ring.CFrame = CFrame.new(pos) * CFrame.Angles(math.rad(22), 0, math.rad(15))
	ring.Anchored = true
	ring.CanCollide = false
	ring.Material = Enum.Material.Neon
	ring.Transparency = 0.25
	ring.Color = def.Color
	ring.Parent = node

	if def.BaseCashPerSec >= 90 then
		local particles = Instance.new("ParticleEmitter")
		particles.Color = ColorSequence.new(def.Color)
		particles.Rate = 10
		particles.Lifetime = NumberRange.new(0.6, 1.1)
		particles.Speed = NumberRange.new(1.5, 3.5)
		particles.Size = NumberSequence.new(0.35, 0)
		particles.Parent = node
	end

	local light = Instance.new("PointLight")
	light.Color = def.Color
	light.Range = 12
	light.Brightness = 1.6
	light.Parent = node

	local gui = Instance.new("BillboardGui")
	gui.Name = "NodeBillboard"
	gui.Size = UDim2.fromOffset(145, 48)
	gui.StudsOffset = Vector3.new(0, def.Size * 0.8 + 1.2, 0)
	gui.MaxDistance = 42
	gui.Parent = node

	local title = Instance.new("TextLabel")
	title.Size = UDim2.fromScale(1, 0.55)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBold
	title.TextScaled = true
	title.TextColor3 = def.Color
	title.TextStrokeTransparency = 0.4
	title.Text = def.DisplayName
	title.Parent = gui

	local sub = Instance.new("TextLabel")
	sub.Size = UDim2.fromScale(1, 0.45)
	sub.Position = UDim2.fromScale(0, 0.55)
	sub.BackgroundTransparency = 1
	sub.Font = Enum.Font.Gotham
	sub.TextScaled = true
	sub.TextColor3 = Color3.fromRGB(240, 248, 255)
	sub.TextStrokeTransparency = 0.4
	sub.Text = ("%s · $%d/s"):format(def.Rarity, def.BaseCashPerSec)
	sub.Parent = gui

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "CapturePrompt"
	prompt.ActionText = "Capturar"
	prompt.ObjectText = def.DisplayName
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = node

	prompt.Triggered:Connect(function(player: Player)
		tryCaptureNode(player, node)
	end)

	node.Parent = nodesFolder
	CollectionService:AddTag(node, NODE_TAG)
	activeById[nodeId] = node
end

function AnomalySpawnService.Init()
	playFeedbackRemote = Remotes.Get("PlayFeedback")
	local captureRemote = Remotes.Get("CaptureAnomaly")
	captureRemote.OnServerEvent:Connect(function(player: Player, nodeId: any)
		if typeof(nodeId) ~= "string" or #nodeId > 64 then
			return
		end
		local node = activeById[nodeId]
		if node and node.Parent then
			tryCaptureNode(player, node)
		end
	end)

	-- Poblar algunos nodos al instante al arrancar
	for _ = 1, 5 do
		spawnNode()
	end

	task.spawn(function()
		while true do
			task.wait(AnomalyConfig.CRATER.SpawnIntervalSeconds)
			local now = os.time()
			for id, node in pairs(activeById) do
				local expiresAt = node:GetAttribute("ExpiresAt")
				if not node.Parent or (typeof(expiresAt) == "number" and now >= expiresAt) then
					activeById[id] = nil
					if node.Parent then
						node:Destroy()
					end
				end
			end
			spawnNode()
		end
	end)
end

return AnomalySpawnService
