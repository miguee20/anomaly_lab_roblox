--!strict
-- Construye el entorno vibrante de Anomaly Lab (isla, iluminación, reactor central, pasarelas y estaciones tycoon).

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AnomalyConfig = require(Shared.Config.AnomalyConfig)

local MAP_NAME = "AnomalyLabMap"
local CAPSULE_TAG = "ContainmentCapsule"
local SPIN_TAG = "SpinningDecor"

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

local function setupEnvironment()
	-- Ocultar el Baseplate gris por defecto para que luzca la isla flotante sobre el mar cuántico
	local baseplate = workspace:FindFirstChild("Baseplate")
	if baseplate and baseplate:IsA("BasePart") then
		baseplate.Transparency = 1
		baseplate.CanCollide = false
	end

	Lighting.ClockTime = 14.5
	Lighting.Brightness = 2.4
	Lighting.Ambient = Color3.fromRGB(120, 138, 168)
	Lighting.OutdoorAmbient = Color3.fromRGB(135, 152, 185)
	Lighting.EnvironmentDiffuseScale = 0.85
	Lighting.EnvironmentSpecularScale = 0.75

	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atmo then
		atmo = Instance.new("Atmosphere")
		atmo.Parent = Lighting
	end
	atmo.Density = 0.24
	atmo.Offset = 0.1
	atmo.Color = Color3.fromRGB(185, 225, 255)
	atmo.Decay = Color3.fromRGB(115, 160, 220)
	atmo.Glare = 0.25
	atmo.Haze = 1.2

	local bloom = Lighting:FindFirstChild("LabBloom")
	if not bloom or not bloom:IsA("BloomEffect") then
		if bloom then
			bloom:Destroy()
		end
		bloom = Instance.new("BloomEffect")
		bloom.Name = "LabBloom"
		bloom.Parent = Lighting
	end
	(bloom :: BloomEffect).Intensity = 0.38
	(bloom :: BloomEffect).Size = 22
	(bloom :: BloomEffect).Threshold = 1.05

	local cc = Lighting:FindFirstChild("LabColorCorrection")
	if not cc or not cc:IsA("ColorCorrectionEffect") then
		if cc then
			cc:Destroy()
		end
		cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "LabColorCorrection"
		cc.Parent = Lighting
	end
	(cc :: ColorCorrectionEffect).Saturation = 0.15
	(cc :: ColorCorrectionEffect).Contrast = 0.06
end

local function createBillboard(
	parent: BasePart,
	titleText: string,
	subText: string,
	offsetY: number?,
	sizeStuds: UDim2?,
	maxDistance: number?
): (BillboardGui, TextLabel, TextLabel)
	local gui = Instance.new("BillboardGui")
	gui.Name = "StatusBillboard"
	gui.Size = sizeStuds or UDim2.fromScale(6.0, 2.0)
	gui.StudsOffset = Vector3.new(0, offsetY or 5.4, 0)
	gui.AlwaysOnTop = false
	gui.MaxDistance = maxDistance or 30
	gui.Parent = parent

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(18, 28, 48)
	bg.BackgroundTransparency = 0.12
	bg.BorderSizePixel = 0
	bg.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.18, 0)
	corner.Parent = bg

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(70, 200, 255)
	stroke.Thickness = 1.5
	stroke.Parent = bg

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Size = UDim2.fromScale(0.9, 0.5)
	title.Position = UDim2.fromScale(0.05, 0.04)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.FredokaOne
	title.TextScaled = true
	title.TextColor3 = Color3.fromRGB(240, 248, 255)
	title.Text = titleText
	title.Parent = bg

	local sub = Instance.new("TextLabel")
	sub.Name = "Sub"
	sub.Size = UDim2.fromScale(0.9, 0.4)
	sub.Position = UDim2.fromScale(0.05, 0.55)
	sub.BackgroundTransparency = 1
	sub.Font = Enum.Font.GothamBold
	sub.TextScaled = true
	sub.TextColor3 = Color3.fromRGB(130, 235, 255)
	sub.Text = subText
	sub.Parent = bg

	return gui, title, sub
end

local function buildCapsule(
	stationIndex: number,
	capsuleIndex: number,
	worldCF: CFrame,
	accentColor: Color3,
	parent: Instance
): Model
	local model = Instance.new("Model")
	model.Name = "Capsule_" .. tostring(capsuleIndex)
	model:SetAttribute("StationIndex", stationIndex)
	model:SetAttribute("CapsuleIndex", capsuleIndex)
	model:SetAttribute("OwnerUserId", 0)
	model:SetAttribute("AnomalyId", "")
	model:SetAttribute("Mutation", "Stable")
	model:SetAttribute("CashPerSec", 0)
	model:SetAttribute("Unlocked", capsuleIndex <= AnomalyConfig.CAPSULES.InitialUnlocked)

	local base = makePart({
		Name = "BasePedestal",
		Size = Vector3.new(6.2, 1.2, 6.2),
		CFrame = worldCF * CFrame.new(0, 0.6, 0),
		Color = Color3.fromRGB(48, 60, 84),
		Material = Enum.Material.Metal,
		Parent = model,
	})

	makePart({
		Name = "PedestalRing",
		Size = Vector3.new(5.4, 0.35, 5.4),
		CFrame = worldCF * CFrame.new(0, 1.35, 0),
		Color = accentColor,
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = model,
	})

	makePart({
		Name = "GlassCylinder",
		Size = Vector3.new(6.8, 4.6, 4.6),
		CFrame = worldCF * CFrame.new(0, 4.9, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Shape = Enum.PartType.Cylinder,
		Color = Color3.fromRGB(135, 230, 255),
		Material = Enum.Material.Glass,
		Transparency = 0.62,
		CanCollide = true,
		Parent = model,
	})

	-- 4 pilares estructurales alrededor del cristal
	for i = 1, 4 do
		local ang = math.rad(45 + (i - 1) * 90)
		local px = math.cos(ang) * 2.5
		local pz = math.sin(ang) * 2.5
		makePart({
			Name = "Pillar_" .. tostring(i),
			Size = Vector3.new(0.45, 7.0, 0.45),
			CFrame = worldCF * CFrame.new(px, 4.9, pz) * CFrame.Angles(0, ang, 0),
			Color = Color3.fromRGB(58, 70, 96),
			Material = Enum.Material.Metal,
			CanCollide = false,
			Parent = model,
		})
	end

	makePart({
		Name = "TopCap",
		Size = Vector3.new(5.8, 0.9, 5.8),
		CFrame = worldCF * CFrame.new(0, 8.7, 0),
		Color = Color3.fromRGB(48, 60, 84),
		Material = Enum.Material.Metal,
		Parent = model,
	})

	makePart({
		Name = "TopCoil",
		Size = Vector3.new(2.4, 0.5, 2.4),
		CFrame = worldCF * CFrame.new(0, 9.35, 0),
		Color = accentColor,
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = model,
	})

	local coreSlot = makePart({
		Name = "CoreSlot",
		Size = Vector3.new(1.4, 1.4, 1.4),
		CFrame = worldCF * CFrame.new(0, 4.9, 0),
		Color = Color3.fromRGB(255, 255, 255),
		Transparency = 1,
		CanCollide = false,
		Parent = model,
	})

	createBillboard(base, "Cápsula #" .. tostring(capsuleIndex), "Vacía — Deposita aquí", 5.5, UDim2.fromScale(6.0, 2.0), 30)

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

	-- Pad físico de desbloqueo frente a cápsulas #2..#6
	if capsuleIndex > AnomalyConfig.CAPSULES.InitialUnlocked then
		local unlockCost = AnomalyConfig.GetCapsuleUnlockCost(capsuleIndex)
		local unlockPad = makePart({
			Name = "UnlockPad",
			Size = Vector3.new(5.0, 0.55, 3.2),
			CFrame = worldCF * CFrame.new(0, 0.28, -5.2),
			Color = Color3.fromRGB(255, 195, 50),
			Material = Enum.Material.Neon,
			CanCollide = false,
			Parent = model,
		})
		unlockPad:SetAttribute("CapsuleIndex", capsuleIndex)
		createBillboard(
			unlockPad,
			"Desbloquear #" .. tostring(capsuleIndex),
			"$" .. tostring(unlockCost),
			2.3,
			UDim2.fromScale(4.8, 1.65),
			24
		)

		local unlockPrompt = Instance.new("ProximityPrompt")
		unlockPrompt.Name = "UnlockPrompt"
		unlockPrompt.ActionText = ("Desbloquear Cápsula #%d ($%d)"):format(capsuleIndex, unlockCost)
		unlockPrompt.ObjectText = "Expansión"
		unlockPrompt.HoldDuration = 0
		unlockPrompt.MaxActivationDistance = 10
		unlockPrompt.RequiresLineOfSight = false
		unlockPrompt.Parent = unlockPad
	end

	model.PrimaryPart = base
	model.Parent = parent
	CollectionService:AddTag(model, CAPSULE_TAG)
	return model
end

local function buildUpgradePad(
	stationIndex: number,
	upgradeKey: string,
	title: string,
	sub: string,
	padColor: Color3,
	worldCF: CFrame,
	parent: Instance
): Part
	local pad = makePart({
		Name = "UpgradePad_" .. upgradeKey,
		Size = Vector3.new(6.2, 0.65, 5.2),
		CFrame = worldCF,
		Color = padColor,
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = parent,
	})
	pad:SetAttribute("StationIndex", stationIndex)
	pad:SetAttribute("UpgradeKey", upgradeKey)
	createBillboard(pad, title, sub, 2.4, UDim2.fromScale(5.2, 1.75), 26)

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "UpgradePrompt"
	prompt.ActionText = title
	prompt.ObjectText = sub
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = pad

	return pad
end

local function buildStation(stationIndex: number, angleRad: number, parent: Instance)
	local dist = AnomalyConfig.STATIONS.DistanceFromCenter
	local accentColor = AnomalyConfig.STATIONS.Colors[stationIndex] or Color3.fromRGB(0, 195, 255)
	local pos = Vector3.new(math.sin(angleRad) * dist, 0, math.cos(angleRad) * dist)
	local stationCF = CFrame.lookAt(pos, Vector3.new(0, 0, 0))

	local station = Instance.new("Model")
	station.Name = "Station_" .. tostring(stationIndex)
	station:SetAttribute("StationIndex", stationIndex)
	station:SetAttribute("OwnerUserId", 0)
	station:SetAttribute("AccentColor", accentColor)

	-- Plataforma principal amplia (44 x 36)
	local floor = makePart({
		Name = "StationFloor",
		Size = Vector3.new(44, 1.4, 36),
		CFrame = stationCF * CFrame.new(0, 0.7, 0),
		Color = Color3.fromRGB(224, 232, 245),
		Material = Enum.Material.SmoothPlastic,
		Parent = station,
	})

	makePart({
		Name = "StationTrim",
		Size = Vector3.new(45, 0.55, 37),
		CFrame = stationCF * CFrame.new(0, 0.35, 0),
		Color = accentColor,
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = station,
	})

	-- Pasarela luminosa conectando la estación con el borde del cráter
	makePart({
		Name = "Walkway",
		Size = Vector3.new(9, 0.9, 18),
		CFrame = stationCF * CFrame.new(0, 0.55, -26),
		Color = Color3.fromRGB(205, 218, 238),
		Material = Enum.Material.SmoothPlastic,
		Parent = station,
	})
	makePart({
		Name = "WalkwayStripe",
		Size = Vector3.new(1.8, 0.2, 18),
		CFrame = stationCF * CFrame.new(0, 1.02, -26),
		Color = accentColor,
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = station,
	})

	-- Arco de entrada con letrero grande legible desde el cráter y desde adentro
	makePart({
		Name = "ArchLeft",
		Size = Vector3.new(2, 11, 2),
		CFrame = stationCF * CFrame.new(-10, 6.5, -16.5),
		Color = Color3.fromRGB(52, 64, 88),
		Material = Enum.Material.Metal,
		Parent = station,
	})
	makePart({
		Name = "ArchRight",
		Size = Vector3.new(2, 11, 2),
		CFrame = stationCF * CFrame.new(10, 6.5, -16.5),
		Color = Color3.fromRGB(52, 64, 88),
		Material = Enum.Material.Metal,
		Parent = station,
	})

	local signPart = makePart({
		Name = "StationSign",
		Size = Vector3.new(22, 4.4, 1.6),
		CFrame = stationCF * CFrame.new(0, 12.6, -16.5),
		Color = Color3.fromRGB(22, 30, 48),
		Material = Enum.Material.Metal,
		Parent = station,
	})

	for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local surfaceGui = Instance.new("SurfaceGui")
		surfaceGui.Name = if face == Enum.NormalId.Front then "SignGui" else "SignGuiBack"
		surfaceGui.Face = face
		surfaceGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		surfaceGui.PixelsPerStud = 30
		surfaceGui.Parent = signPart

		local signLabel = Instance.new("TextLabel")
		signLabel.Name = "OwnerLabel"
		signLabel.Size = UDim2.fromScale(1, 1)
		signLabel.BackgroundColor3 = Color3.fromRGB(20, 28, 46)
		signLabel.Font = Enum.Font.FredokaOne
		signLabel.TextScaled = true
		signLabel.TextColor3 = accentColor
		signLabel.Text = "Estación " .. tostring(stationIndex) .. " — Libre"
		signLabel.Parent = surfaceGui

		local signPad = Instance.new("UIPadding")
		signPad.PaddingLeft = UDim.new(0.06, 0)
		signPad.PaddingRight = UDim.new(0.06, 0)
		signPad.PaddingTop = UDim.new(0.14, 0)
		signPad.PaddingBottom = UDim.new(0.14, 0)
		signPad.Parent = signLabel
	end

	-- Pared trasera decorativa con franja neón
	makePart({
		Name = "BackWall",
		Size = Vector3.new(42, 6, 1.5),
		CFrame = stationCF * CFrame.new(0, 4.4, 17),
		Color = Color3.fromRGB(52, 64, 88),
		Material = Enum.Material.SmoothPlastic,
		Parent = station,
	})
	makePart({
		Name = "BackWallNeon",
		Size = Vector3.new(38, 0.7, 1.7),
		CFrame = stationCF * CFrame.new(0, 5.2, 17),
		Color = accentColor,
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = station,
	})

	-- Pad de Cobro verde brillante en la entrada
	local collectPad = makePart({
		Name = "CollectPad",
		Size = Vector3.new(8.5, 0.65, 5.5),
		CFrame = stationCF * CFrame.new(-11, 1.45, -10.5),
		Color = Color3.fromRGB(45, 225, 115),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = station,
	})
	collectPad:SetAttribute("StationIndex", stationIndex)
	createBillboard(collectPad, "COBRAR", "Pisa para cobrar", 2.6, UDim2.fromScale(5.6, 1.85), 32)

	local collectPrompt = Instance.new("ProximityPrompt")
	collectPrompt.Name = "CollectPrompt"
	collectPrompt.ActionText = "Cobrar Efectivo"
	collectPrompt.ObjectText = "Terminal de Estación"
	collectPrompt.HoldDuration = 0
	collectPrompt.MaxActivationDistance = 12
	collectPrompt.RequiresLineOfSight = false
	collectPrompt.Parent = collectPad

	-- Punto de spawn de esta estación (en la entrada mirando hacia el cráter)
	makePart({
		Name = "StationSpawn",
		Size = Vector3.new(2, 0.5, 2),
		CFrame = stationCF * CFrame.new(0, 2.2, -13),
		Color = accentColor,
		Transparency = 1,
		CanCollide = false,
		Parent = station,
	})

	-- 6 Cápsulas en 2 filas ordenadas (3 adelante, 3 atrás)
	local capsulePositions = {
		CFrame.new(-13, 1.4, -2),
		CFrame.new(-3, 1.4, -2),
		CFrame.new(7, 1.4, -2),
		CFrame.new(-13, 1.4, 9.5),
		CFrame.new(-3, 1.4, 9.5),
		CFrame.new(7, 1.4, 9.5),
	}
	for capsuleIndex = 1, AnomalyConfig.CAPSULES.MaxCount do
		local capsuleCF = stationCF * capsulePositions[capsuleIndex]
		buildCapsule(stationIndex, capsuleIndex, capsuleCF, accentColor, station)
	end

	-- 3 Pads de Mejoras en el ala derecha de la estación
	buildUpgradePad(
		stationIndex,
		"Stability",
		"+Estabilidad",
		"Nv.0 · $45",
		Color3.fromRGB(70, 195, 255),
		stationCF * CFrame.new(16.5, 1.45, -9),
		station
	)
	buildUpgradePad(
		stationIndex,
		"Speed",
		"+Velocidad",
		"Nv.0 · $60",
		Color3.fromRGB(255, 180, 55),
		stationCF * CFrame.new(16.5, 1.45, 0),
		station
	)
	buildUpgradePad(
		stationIndex,
		"Rebirth",
		"REBIRTH x2",
		"$15K",
		Color3.fromRGB(190, 90, 255),
		stationCF * CFrame.new(16.5, 1.45, 9),
		station
	)

	station.PrimaryPart = floor
	station.Parent = parent
end

local function buildCraterAndIsland(root: Folder)
	local decorFolder = Instance.new("Folder")
	decorFolder.Name = "WorldDecor"
	decorFolder.Parent = root

	-- Mar cuántico debajo de la isla
	makePart({
		Name = "QuantumSea",
		Size = Vector3.new(900, 2, 900),
		CFrame = CFrame.new(0, -12, 0),
		Color = Color3.fromRGB(28, 125, 195),
		Material = Enum.Material.Glass,
		Transparency = 0.15,
		CanCollide = false,
		Parent = decorFolder,
	})

	-- Isla principal estilizada
	makePart({
		Name = "IslandBase",
		Size = Vector3.new(6, 178, 178),
		CFrame = CFrame.new(0, -3.1, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Shape = Enum.PartType.Cylinder,
		Color = Color3.fromRGB(58, 74, 102),
		Material = Enum.Material.Slate,
		Parent = decorFolder,
	})
	makePart({
		Name = "IslandGrass",
		Size = Vector3.new(1.2, 174, 174),
		CFrame = CFrame.new(0, -0.5, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Shape = Enum.PartType.Cylinder,
		Color = Color3.fromRGB(75, 185, 130),
		Material = Enum.Material.Grass,
		Parent = decorFolder,
	})
	makePart({
		Name = "IslandBorderRing",
		Size = Vector3.new(0.8, 176.5, 176.5),
		CFrame = CFrame.new(0, -0.35, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Shape = Enum.PartType.Cylinder,
		Color = Color3.fromRGB(65, 220, 255),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = decorFolder,
	})

	-- 8 cristales gigantes decorativos alrededor del perímetro
	for i = 1, 8 do
		local ang = math.rad((i - 1) * 45 + 22.5)
		local r = 78
		local cx = math.cos(ang) * r
		local cz = math.sin(ang) * r
		local crystalColor = if i % 2 == 0 then Color3.fromRGB(80, 225, 255) else Color3.fromRGB(185, 95, 255)
		makePart({
			Name = "PerimeterCrystal_" .. tostring(i),
			Size = Vector3.new(4.5, 15, 4.5),
			CFrame = CFrame.new(cx, 6, cz) * CFrame.Angles(math.rad(14), ang, math.rad(8)),
			Color = crystalColor,
			Material = Enum.Material.Neon,
			Parent = decorFolder,
		})
	end

	-- Cráter central ("La Grieta")
	local craterFolder = Instance.new("Folder")
	craterFolder.Name = "Crater"
	craterFolder.Parent = root

	makePart({
		Name = "CraterFloor",
		Size = Vector3.new(1.6, AnomalyConfig.CRATER.Radius * 2.25, AnomalyConfig.CRATER.Radius * 2.25),
		CFrame = CFrame.new(0, 0.3, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Shape = Enum.PartType.Cylinder,
		Color = Color3.fromRGB(28, 36, 54),
		Material = Enum.Material.Basalt,
		Parent = craterFolder,
	})

	makePart({
		Name = "CraterRim",
		Size = Vector3.new(1.1, AnomalyConfig.CRATER.Radius * 2.4, AnomalyConfig.CRATER.Radius * 2.4),
		CFrame = CFrame.new(0, 0.15, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Shape = Enum.PartType.Cylinder,
		Color = Color3.fromRGB(0, 225, 255),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = craterFolder,
	})

	local centerCore = makePart({
		Name = "CraterCenter",
		Size = Vector3.new(10, 0.4, 10),
		CFrame = CFrame.new(0, 1.15, 0),
		Color = Color3.fromRGB(60, 235, 255),
		Material = Enum.Material.Neon,
		Transparency = 0.25,
		CanCollide = false,
		Parent = craterFolder,
	})
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(Color3.fromRGB(80, 235, 255), Color3.fromRGB(185, 95, 255))
	emitter.Rate = 18
	emitter.Lifetime = NumberRange.new(1.5, 2.8)
	emitter.Speed = NumberRange.new(5, 11)
	emitter.Size = NumberSequence.new(0.6, 0)
	emitter.Parent = centerCore

	-- Reactor Holográfico Flotante sobre el cráter (animado en cliente)
	local reactorCore = makePart({
		Name = "FloatingReactorCore",
		Size = Vector3.new(5.5, 5.5, 5.5),
		CFrame = CFrame.new(0, 22, 0) * CFrame.Angles(math.rad(35), 0, math.rad(45)),
		Color = Color3.fromRGB(0, 235, 255),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = craterFolder,
	})
	CollectionService:AddTag(reactorCore, SPIN_TAG)

	local ring1 = makePart({
		Name = "ReactorRing1",
		Size = Vector3.new(12, 0.6, 12),
		CFrame = CFrame.new(0, 22, 0) * CFrame.Angles(math.rad(22), 0, 0),
		Color = Color3.fromRGB(185, 85, 255),
		Material = Enum.Material.Neon,
		Transparency = 0.25,
		CanCollide = false,
		Parent = craterFolder,
	})
	CollectionService:AddTag(ring1, SPIN_TAG)

	local ring2 = makePart({
		Name = "ReactorRing2",
		Size = Vector3.new(15, 0.5, 15),
		CFrame = CFrame.new(0, 22, 0) * CFrame.Angles(0, 0, math.rad(-25)),
		Color = Color3.fromRGB(255, 210, 70),
		Material = Enum.Material.Neon,
		Transparency = 0.3,
		CanCollide = false,
		Parent = craterFolder,
	})
	CollectionService:AddTag(ring2, SPIN_TAG)
end

local function buildMap(): Folder
	setupEnvironment()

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

	buildCraterAndIsland(root)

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

	local spawn = workspace:FindFirstChildOfClass("SpawnLocation")
	if spawn then
		spawn.Position = Vector3.new(0, 1.5, 42)
		spawn.Anchored = true
		spawn.Neutral = true
		spawn.Transparency = 1
		spawn.CanCollide = false
		spawn.Duration = 0
		for _, child in ipairs(spawn:GetChildren()) do
			if child:IsA("Decal") then
				child:Destroy()
			end
		end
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

	local accentColor = station:GetAttribute("AccentColor")
	local defaultColor = if typeof(accentColor) == "Color3" then accentColor else Color3.fromRGB(115, 235, 255)

	station:SetAttribute("OwnerUserId", ownerUserId)
	local signPart = station:FindFirstChild("StationSign")
	if signPart then
		for _, guiName in ipairs({ "SignGui", "SignGuiBack" }) do
			local signGui = signPart:FindFirstChild(guiName)
			local ownerLabel = if signGui then signGui:FindFirstChild("OwnerLabel") else nil
			if ownerLabel and ownerLabel:IsA("TextLabel") then
				if ownerUserId > 0 and ownerName then
					ownerLabel.Text = "LAB DE " .. string.upper(ownerName)
					ownerLabel.TextColor3 = Color3.fromRGB(135, 255, 165)
				else
					ownerLabel.Text = "Estación " .. tostring(stationIndex) .. " — Libre"
					ownerLabel.TextColor3 = defaultColor
				end
			end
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

function LabMapService.TeleportPlayerToStation(player: Player, stationIndex: number?)
	local idx = stationIndex or playerToStation[player.UserId]
	if not idx then
		return
	end
	local station = LabMapService.GetStationModel(idx)
	local spawnPart = if station then station:FindFirstChild("StationSpawn") else nil
	local char = player.Character
	if char and spawnPart and spawnPart:IsA("BasePart") then
		char:PivotTo(CFrame.lookAt(spawnPart.Position + Vector3.new(0, 2, 0), Vector3.new(0, 3, 0)))
	end
end

return LabMapService
