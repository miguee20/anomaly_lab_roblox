--!strict
-- Construye de forma idempotente el mapa base de Anomaly Lab y asigna estaciones por jugador.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AnomalyConfig = require(Shared.Config.AnomalyConfig)

local MAP_NAME = "AnomalyLabMap"
local CAPSULE_TAG = "ContainmentCapsule"

local STATION_ANGLES = { 0, math.pi * 0.5, math.pi, math.pi * 1.5 }

local LabMapService = {}

local mapRoot: Folder? = nil
local activeNodesFolder: Folder? = nil
local escapedFolder: Folder? = nil
local playerToStation: { [number]: number } = {}
local stationToPlayer: { [number]: number } = {}

local function makePart(props: {
	Name: string,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3,
	Material: Enum.Material?,
	Shape: Enum.PartType?,
	Transparency: number?,
	CanCollide: boolean?,
	Parent: Instance,
}): Part
	local part = Instance.new("Part")
	part.Name = props.Name
	part.Size = props.Size
	part.CFrame = props.CFrame
	part.Color = props.Color
	part.Material = props.Material or Enum.Material.SmoothPlastic
	part.Shape = props.Shape or Enum.PartType.Block
	part.Transparency = props.Transparency or 0
	part.CanCollide = if props.CanCollide == nil then true else props.CanCollide
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = props.Parent
	return part
end

local function createBillboard(parent: BasePart, titleText: string, subText: string): (BillboardGui, TextLabel, TextLabel)
	local gui = Instance.new("BillboardGui")
	gui.Name = "StatusBillboard"
	gui.Size = UDim2.fromOffset(160, 56)
	gui.StudsOffset = Vector3.new(0, 5.2, 0)
	gui.AlwaysOnTop = false
	gui.MaxDistance = 48
	gui.Parent = parent

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(16, 22, 34)
	bg.BackgroundTransparency = 0.2
	bg.BorderSizePixel = 0
	bg.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = bg

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Size = UDim2.new(1, -8, 0.55, 0)
	title.Position = UDim2.fromOffset(4, 2)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBold
	title.TextScaled = true
	title.TextColor3 = Color3.fromRGB(235, 245, 255)
	title.Text = titleText
	title.Parent = bg

	local sub = Instance.new("TextLabel")
	sub.Name = "Sub"
	sub.Size = UDim2.new(1, -8, 0.42, 0)
	sub.Position = UDim2.new(0, 4, 0.55, 0)
	sub.BackgroundTransparency = 1
	sub.Font = Enum.Font.Gotham
	sub.TextScaled = true
	sub.TextColor3 = Color3.fromRGB(130, 230, 255)
	sub.Text = subText
	sub.Parent = bg

	return gui, title, sub
end

local function buildCapsule(stationIndex: number, capsuleIndex: number, worldCF: CFrame, parent: Instance): Model
	local model = Instance.new("Model")
	model.Name = "Capsule_" .. tostring(capsuleIndex)
	model:SetAttribute("StationIndex", stationIndex)
	model:SetAttribute("CapsuleIndex", capsuleIndex)
	model:SetAttribute("OwnerUserId", 0)
	model:SetAttribute("AnomalyId", "")
	model:SetAttribute("Mutation", "Stable")
	model:SetAttribute("CashPerSec", 0)

	local base = makePart({
		Name = "BasePedestal",
		Size = Vector3.new(6, 1.4, 6),
		CFrame = worldCF * CFrame.new(0, 0.7, 0),
		Color = Color3.fromRGB(40, 48, 66),
		Material = Enum.Material.Metal,
		Parent = model,
	})

	makePart({
		Name = "GlassCylinder",
		Size = Vector3.new(7.2, 4.8, 4.8),
		CFrame = worldCF * CFrame.new(0, 5.0, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Shape = Enum.PartType.Cylinder,
		Color = Color3.fromRGB(120, 225, 255),
		Material = Enum.Material.Glass,
		Transparency = 0.65,
		CanCollide = true,
		Parent = model,
	})

	makePart({
		Name = "TopCap",
		Size = Vector3.new(5.6, 0.9, 5.6),
		CFrame = worldCF * CFrame.new(0, 8.9, 0),
		Color = Color3.fromRGB(40, 48, 66),
		Material = Enum.Material.Metal,
		Parent = model,
	})

	local coreSlot = makePart({
		Name = "CoreSlot",
		Size = Vector3.new(1.5, 1.5, 1.5),
		CFrame = worldCF * CFrame.new(0, 5.0, 0),
		Color = Color3.fromRGB(255, 255, 255),
		Transparency = 1,
		CanCollide = false,
		Parent = model,
	})

	createBillboard(base, "Cápsula #" .. tostring(capsuleIndex), "Vacía — Deposita aquí")

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "DepositPrompt"
	prompt.ActionText = "Depositar Anomalía"
	prompt.ObjectText = "Cápsula #" .. tostring(capsuleIndex)
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = base

	local overloadPrompt = Instance.new("ProximityPrompt")
	overloadPrompt.Name = "OverloadPrompt"
	overloadPrompt.ActionText = "Sobrecargar"
	overloadPrompt.ObjectText = "Cápsula #" .. tostring(capsuleIndex)
	overloadPrompt.KeyboardKeyCode = Enum.KeyCode.F
	overloadPrompt.HoldDuration = 0
	overloadPrompt.MaxActivationDistance = 12
	overloadPrompt.RequiresLineOfSight = false
	overloadPrompt.UIOffset = Vector2.new(0, 72)
	overloadPrompt.Enabled = false
	overloadPrompt.Parent = base

	model.PrimaryPart = base
	model.Parent = parent
	CollectionService:AddTag(model, CAPSULE_TAG)
	return model
end

local function buildStation(stationIndex: number, angleRad: number, parent: Instance)
	local dist = AnomalyConfig.STATIONS.DistanceFromCenter
	local pos = Vector3.new(math.sin(angleRad) * dist, 0, math.cos(angleRad) * dist)
	local stationCF = CFrame.lookAt(pos, Vector3.new(0, 0, 0))

	local station = Instance.new("Model")
	station.Name = "Station_" .. tostring(stationIndex)
	station:SetAttribute("StationIndex", stationIndex)
	station:SetAttribute("OwnerUserId", 0)

	local floor = makePart({
		Name = "StationFloor",
		Size = Vector3.new(34, 1, 24),
		CFrame = stationCF * CFrame.new(0, 0.5, 0),
		Color = Color3.fromRGB(28, 34, 48),
		Material = Enum.Material.Concrete,
		Parent = station,
	})

	makePart({
		Name = "StationAccent",
		Size = Vector3.new(34.4, 0.3, 24.4),
		CFrame = stationCF * CFrame.new(0, 0.2, 0),
		Color = Color3.fromRGB(0, 175, 225),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = station,
	})

	local signPart = makePart({
		Name = "StationSign",
		Size = Vector3.new(16, 4.5, 1),
		CFrame = stationCF * CFrame.new(0, 10.5, -10),
		Color = Color3.fromRGB(18, 22, 32),
		Material = Enum.Material.Metal,
		Parent = station,
	})

	local surfaceGui = Instance.new("SurfaceGui")
	surfaceGui.Name = "SignGui"
	surfaceGui.Face = Enum.NormalId.Back
	surfaceGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	surfaceGui.PixelsPerStud = 28
	surfaceGui.Parent = signPart

	local signLabel = Instance.new("TextLabel")
	signLabel.Name = "OwnerLabel"
	signLabel.Size = UDim2.fromScale(1, 1)
	signLabel.BackgroundColor3 = Color3.fromRGB(16, 22, 34)
	signLabel.Font = Enum.Font.GothamBold
	signLabel.TextScaled = true
	signLabel.TextColor3 = Color3.fromRGB(115, 235, 255)
	signLabel.Text = "Estación " .. tostring(stationIndex) .. " — Disponible"
	signLabel.Parent = surfaceGui

	local collectPad = makePart({
		Name = "CollectPad",
		Size = Vector3.new(7, 0.6, 5),
		CFrame = stationCF * CFrame.new(0, 1.3, 8.5),
		Color = Color3.fromRGB(45, 215, 120),
		Material = Enum.Material.Neon,
		Parent = station,
	})
	collectPad:SetAttribute("StationIndex", stationIndex)

	local collectPrompt = Instance.new("ProximityPrompt")
	collectPrompt.Name = "CollectPrompt"
	collectPrompt.ActionText = "Cobrar Efectivo"
	collectPrompt.ObjectText = "Terminal de Estación"
	collectPrompt.HoldDuration = 0
	collectPrompt.MaxActivationDistance = 12
	collectPrompt.RequiresLineOfSight = false
	collectPrompt.Parent = collectPad

	local offsetsX = { -11.25, -3.75, 3.75, 11.25 }
	for capsuleIndex = 1, AnomalyConfig.CAPSULES.InitialCount do
		local capsuleCF = stationCF * CFrame.new(offsetsX[capsuleIndex], 1, -2.5)
		buildCapsule(stationIndex, capsuleIndex, capsuleCF, station)
	end

	station.PrimaryPart = floor
	station.Parent = parent
end

local function buildMap(): Folder
	local existing = workspace:FindFirstChild(MAP_NAME)
	if existing and existing:IsA("Folder") then
		local nodes = existing:FindFirstChild("ActiveNodes")
		if not nodes then
			local f = Instance.new("Folder")
			f.Name = "ActiveNodes"
			f.Parent = existing
			nodes = f
		end
		activeNodesFolder = nodes :: Folder
		local escaped = existing:FindFirstChild("EscapedAnomalies")
		if not escaped then
			local ef = Instance.new("Folder")
			ef.Name = "EscapedAnomalies"
			ef.Parent = existing
			escaped = ef
		end
		escapedFolder = escaped :: Folder
		return existing
	elseif existing then
		existing:Destroy()
	end

	local root = Instance.new("Folder")
	root.Name = MAP_NAME

	-- Cráter central
	local craterFolder = Instance.new("Folder")
	craterFolder.Name = "Crater"
	craterFolder.Parent = root

	makePart({
		Name = "CraterFloor",
		Size = Vector3.new(2, AnomalyConfig.CRATER.Radius * 2.2, AnomalyConfig.CRATER.Radius * 2.2),
		CFrame = CFrame.new(0, 0.25, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Shape = Enum.PartType.Cylinder,
		Color = Color3.fromRGB(22, 26, 38),
		Material = Enum.Material.Basalt,
		Parent = craterFolder,
	})

	makePart({
		Name = "CraterRim",
		Size = Vector3.new(0.8, AnomalyConfig.CRATER.Radius * 2.35, AnomalyConfig.CRATER.Radius * 2.35),
		CFrame = CFrame.new(0, 0.05, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Shape = Enum.PartType.Cylinder,
		Color = Color3.fromRGB(0, 210, 255),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = craterFolder,
	})

	makePart({
		Name = "CraterCenter",
		Size = Vector3.new(1, 1, 1),
		CFrame = CFrame.new(0, 1, 0),
		Color = Color3.fromRGB(0, 255, 255),
		Transparency = 1,
		CanCollide = false,
		Parent = craterFolder,
	})

	-- Estaciones
	local stationsFolder = Instance.new("Folder")
	stationsFolder.Name = "Stations"
	stationsFolder.Parent = root

	for i = 1, AnomalyConfig.STATIONS.Count do
		buildStation(i, STATION_ANGLES[i], stationsFolder)
	end

	local nodes = Instance.new("Folder")
	nodes.Name = "ActiveNodes"
	nodes.Parent = root
	activeNodesFolder = nodes

	local escaped = Instance.new("Folder")
	escaped.Name = "EscapedAnomalies"
	escaped.Parent = root
	escapedFolder = escaped

	root.Parent = workspace

	-- Ubicar SpawnLocation fuera del cráter para inicio limpio
	local spawn = workspace:FindFirstChildOfClass("SpawnLocation")
	if spawn then
		spawn.Position = Vector3.new(26, 1, 26)
		spawn.Anchored = true
		spawn.Neutral = true
	end

	return root
end

local function updateStationVisualOwnership(stationIndex: number, ownerUserId: number, ownerName: string?)
	if not mapRoot then
		return
	end
	local stations = mapRoot:FindFirstChild("Stations")
	local station = if stations then stations:FindFirstChild("Station_" .. tostring(stationIndex)) else nil
	if not station then
		return
	end

	station:SetAttribute("OwnerUserId", ownerUserId)
	local signPart = station:FindFirstChild("StationSign")
	local signGui = if signPart then signPart:FindFirstChild("SignGui") else nil
	local ownerLabel = if signGui then signGui:FindFirstChild("OwnerLabel") else nil
	if ownerLabel and ownerLabel:IsA("TextLabel") then
		if ownerUserId > 0 and ownerName then
			ownerLabel.Text = "Lab de " .. ownerName
			ownerLabel.TextColor3 = Color3.fromRGB(135, 255, 165)
		else
			ownerLabel.Text = "Estación " .. tostring(stationIndex) .. " — Disponible"
			ownerLabel.TextColor3 = Color3.fromRGB(115, 235, 255)
		end
	end

	for _, child in ipairs(station:GetChildren()) do
		if child:IsA("Model") and CollectionService:HasTag(child, CAPSULE_TAG) then
			child:SetAttribute("OwnerUserId", ownerUserId)
		end
	end
end

function LabMapService.Init()
	mapRoot = buildMap()
	table.clear(playerToStation)
	table.clear(stationToPlayer)
	for i = 1, AnomalyConfig.STATIONS.Count do
		updateStationVisualOwnership(i, 0, nil)
	end
end

function LabMapService.GetActiveNodesFolder(): Folder
	if not activeNodesFolder then
		LabMapService.Init()
	end
	return activeNodesFolder :: Folder
end

function LabMapService.GetEscapedFolder(): Folder
	if not escapedFolder then
		LabMapService.Init()
	end
	return escapedFolder :: Folder
end

function LabMapService.AssignStation(player: Player): number?
	local existing = playerToStation[player.UserId]
	if existing then
		return existing
	end
	for i = 1, AnomalyConfig.STATIONS.Count do
		if stationToPlayer[i] == nil then
			stationToPlayer[i] = player.UserId
			playerToStation[player.UserId] = i
			updateStationVisualOwnership(i, player.UserId, player.DisplayName)
			return i
		end
	end
	return nil
end

function LabMapService.ReleaseStation(player: Player)
	local stationIndex = playerToStation[player.UserId]
	if not stationIndex then
		return
	end
	playerToStation[player.UserId] = nil
	stationToPlayer[stationIndex] = nil
	updateStationVisualOwnership(stationIndex, 0, nil)
end

function LabMapService.GetPlayerStation(player: Player): number?
	return playerToStation[player.UserId]
end

function LabMapService.GetStationModel(stationIndex: number): Model?
	if not mapRoot then
		return nil
	end
	local stations = mapRoot:FindFirstChild("Stations")
	local station = if stations then stations:FindFirstChild("Station_" .. tostring(stationIndex)) else nil
	return if station and station:IsA("Model") then station else nil
end

function LabMapService.GetCapsuleModel(stationIndex: number, capsuleIndex: number): Model?
	local station = LabMapService.GetStationModel(stationIndex)
	if not station then
		return nil
	end
	local capsule = station:FindFirstChild("Capsule_" .. tostring(capsuleIndex))
	return if capsule and capsule:IsA("Model") then capsule else nil
end

return LabMapService
