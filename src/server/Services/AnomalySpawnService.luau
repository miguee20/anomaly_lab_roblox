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
local CAPTURE_COOLDOWN = 0.35

local AnomalySpawnService = {}

local rng = Random.new()
local activeById: { [string]: Part } = {}
local lastCaptureTick: { [number]: number } = {}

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
	DataService.SyncPlayer(player, ("Capturaste: %s ($%d/s)"):format(def.DisplayName, def.BaseCashPerSec))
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

	node:SetAttribute("NodeId", nodeId)
	node:SetAttribute("AnomalyId", def.Id)
	node:SetAttribute("Rarity", def.Rarity)
	node:SetAttribute("ExpiresAt", os.time() + AnomalyConfig.CRATER.NodeLifetimeSeconds)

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
