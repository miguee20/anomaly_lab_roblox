--!strict
-- Animaciones ambientales (núcleos flotantes, reactor central) y feedback de popups/cámara.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Net.Remotes)

local AudioController = require(script.Parent.AudioController)

local WorldAnimController = {}

local localPlayer = Players.LocalPlayer
local startClock = os.clock()

local function spawnFloatingPopup(text: string, color: Color3)
	local char = localPlayer.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not root or not root:IsA("BasePart") then
		return
	end

	local anchor = Instance.new("Part")
	anchor.Name = "PopupAnchor"
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.Position = root.Position + Vector3.new(math.random(-2, 2) * 0.5, 4.2, math.random(-2, 2) * 0.5)
	anchor.Parent = workspace

	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(220, 56)
	gui.AlwaysOnTop = true
	gui.Parent = anchor

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = color
	label.TextStrokeColor3 = Color3.fromRGB(16, 20, 32)
	label.TextStrokeTransparency = 0
	label.Text = text
	label.Parent = gui

	local tweenMove = TweenService:Create(
		anchor,
		TweenInfo.new(1.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Position = anchor.Position + Vector3.new(0, 4.5, 0) }
	)
	local tweenFade = TweenService:Create(
		label,
		TweenInfo.new(1.15, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ TextTransparency = 1, TextStrokeTransparency = 1 }
	)
	tweenMove:Play()
	tweenFade:Play()
	tweenMove.Completed:Once(function()
		if anchor.Parent then
			anchor:Destroy()
		end
	end)
end

local function doCameraShake()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	task.spawn(function()
		for i = 1, 8 do
			local mag = (9 - i) * 0.06
			cam.CFrame = cam.CFrame * CFrame.new(
				(math.random() - 0.5) * mag,
				(math.random() - 0.5) * mag,
				0
			)
			task.wait(0.03)
		end
	end)
end

function WorldAnimController.Init()
	RunService.RenderStepped:Connect(function(dt: number)
		local t = os.clock() - startClock

		-- Rotar anillos y núcleo del reactor central
		for _, inst in ipairs(CollectionService:GetTagged("SpinningDecor")) do
			if inst:IsA("BasePart") and inst.Parent then
				local spinSpeed = if inst.Name == "FloatingReactorCore" then 0.9 elseif inst.Name == "ReactorRing1" then -1.2 else 0.75
				inst.CFrame = inst.CFrame * CFrame.Angles(0.35 * dt * spinSpeed, 1.1 * dt * spinSpeed, 0.2 * dt)
			end
		end

		-- Flotar y rotar nodos en el cráter + su anillo orbital
		for _, node in ipairs(CollectionService:GetTagged("AnomalyNode")) do
			if node:IsA("BasePart") and node.Parent then
				local baseY = node:GetAttribute("BaseY")
				if typeof(baseY) == "number" then
					local bob = math.sin(t * 2.6 + node.Position.X * 0.35) * 0.45
					local pos = Vector3.new(node.Position.X, baseY + bob, node.Position.Z)
					node.CFrame = CFrame.new(pos) * CFrame.Angles(0, t * 1.4, 0)
					local ring = node:FindFirstChild("OrbitalRing")
					if ring and ring:IsA("BasePart") then
						ring.CFrame = CFrame.new(pos) * CFrame.Angles(math.rad(22) + t * 1.1, t * 2.2, math.rad(15))
					end
				end
			end
		end

		-- Flotar núcleos dentro de las cápsulas
		for _, capsule in ipairs(CollectionService:GetTagged("ContainmentCapsule")) do
			if capsule:IsA("Model") and capsule.Parent then
				local coreSlot = capsule:FindFirstChild("CoreSlot")
				local coreVisual = if coreSlot then coreSlot:FindFirstChild("CoreVisual") else nil
				if coreVisual and coreVisual:IsA("BasePart") then
					local baseY = coreVisual:GetAttribute("BaseY")
					if typeof(baseY) == "number" then
						local bob = math.sin(t * 2.2 + coreVisual.Position.Z * 0.25) * 0.32
						coreVisual.Position = Vector3.new(coreVisual.Position.X, baseY + bob, coreVisual.Position.Z)
					end
				end
			end
		end
	end)

	local feedbackRemote = Remotes.Get("PlayFeedback")
	feedbackRemote.OnClientEvent:Connect(function(payload: any)
		if typeof(payload) ~= "table" then
			return
		end
		if typeof(payload.Sound) == "string" then
			AudioController.Play(payload.Sound)
		end
		if typeof(payload.Popup) == "string" and payload.Popup ~= "" then
			local color = if typeof(payload.Color) == "Color3" then payload.Color else Color3.fromRGB(255, 240, 120)
			spawnFloatingPopup(payload.Popup, color)
		end
		if payload.Shake == true then
			doCameraShake()
		end
	end)
end

return WorldAnimController
