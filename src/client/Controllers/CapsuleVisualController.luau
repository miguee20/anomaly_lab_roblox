--!strict
-- Efectos visuales locales (tweens y partículas temporales) para sobrecarga y ruptura de cápsulas.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Net.Remotes)

local CapsuleVisualController = {}

local function emitBurst(target: BasePart, color: Color3, count: number, speed: NumberRange)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(color)
	emitter.Rate = 0
	emitter.Lifetime = NumberRange.new(0.4, 0.8)
	emitter.Speed = speed
	emitter.Size = NumberSequence.new(0.4, 0)
	emitter.Parent = target
	emitter:Emit(count)
	task.delay(1.1, function()
		if emitter.Parent then
			emitter:Destroy()
		end
	end)
end

local function playOverloadSuccess(capsule: Model, color: Color3)
	local coreSlot = capsule:FindFirstChild("CoreSlot")
	local coreVisual = if coreSlot then coreSlot:FindFirstChild("CoreVisual") else nil
	if coreVisual and coreVisual:IsA("BasePart") then
		local originalSize = coreVisual.Size
		local grow = TweenService:Create(
			coreVisual,
			TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Size = originalSize * 1.4 }
		)
		grow:Play()
		grow.Completed:Once(function()
			if coreVisual.Parent then
				TweenService:Create(
					coreVisual,
					TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
					{ Size = originalSize }
				):Play()
			end
		end)
		emitBurst(coreVisual, color, 20, NumberRange.new(4, 9))
	end

	local glass = capsule:FindFirstChild("GlassCylinder")
	if glass and glass:IsA("BasePart") then
		local prevColor = glass.Color
		glass.Color = color
		task.delay(0.45, function()
			if glass.Parent then
				glass.Color = prevColor
			end
		end)
	end
end

local function playCapsuleBreak(capsule: Model)
	local coreSlot = capsule:FindFirstChild("CoreSlot")
	if coreSlot and coreSlot:IsA("BasePart") then
		emitBurst(coreSlot, Color3.fromRGB(255, 85, 65), 32, NumberRange.new(8, 18))
	end
	local topCap = capsule:FindFirstChild("TopCap")
	if topCap and topCap:IsA("BasePart") then
		local prevColor = topCap.Color
		topCap.Color = Color3.fromRGB(255, 60, 60)
		task.delay(0.6, function()
			if topCap.Parent then
				topCap.Color = prevColor
			end
		end)
	end
end

function CapsuleVisualController.Init()
	local effectRemote = Remotes.Get("CapsuleEffect")
	effectRemote.OnClientEvent:Connect(function(payload: any)
		if typeof(payload) ~= "table" then
			return
		end
		local capsule = payload.Capsule
		if typeof(capsule) ~= "Instance" or not capsule:IsA("Model") or not capsule.Parent then
			return
		end
		if payload.Kind == "OverloadSuccess" then
			local color = if typeof(payload.Color) == "Color3" then payload.Color else Color3.fromRGB(0, 220, 255)
			playOverloadSuccess(capsule, color)
		elseif payload.Kind == "CapsuleBreak" then
			playCapsuleBreak(capsule)
		end
	end)
end

return CapsuleVisualController
