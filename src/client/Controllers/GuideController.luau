--!strict
-- Guía visual automática (Beam brillante) para los primeros pasos del jugador (FTUE).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local GuideController = {}

local localPlayer = Players.LocalPlayer
local guideState = {
	UnlockedCapsules = 1,
	Carrying = false,
	HasAnyCapsuleFilled = false,
	PendingCash = 0,
	Cash = 0,
}

local beam: Beam? = nil
local attStart: Attachment? = nil
local attEnd: Attachment? = nil
local targetAnchor: Part? = nil

local function findMyStation(): Model?
	local map = workspace:FindFirstChild("AnomalyLabMap")
	local stations = if map then map:FindFirstChild("Stations") else nil
	if not stations then
		return nil
	end
	for _, st in ipairs(stations:GetChildren()) do
		if st:IsA("Model") and st:GetAttribute("OwnerUserId") == localPlayer.UserId then
			return st
		end
	end
	return nil
end

local function getNearestNodePos(fromPos: Vector3): Vector3?
	local bestPos: Vector3? = nil
	local bestDist = math.huge
	for _, node in ipairs(CollectionService:GetTagged("AnomalyNode")) do
		if node:IsA("BasePart") and node.Parent then
			local d = (node.Position - fromPos).Magnitude
			if d < bestDist then
				bestDist = d
				bestPos = node.Position
			end
		end
	end
	return bestPos
end

local function ensureBeamObjects()
	local char = localPlayer.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not root or not root:IsA("BasePart") then
		return false
	end

	if not targetAnchor or not targetAnchor.Parent then
		local anchor = Instance.new("Part")
		anchor.Name = "FtueGuideTarget"
		anchor.Size = Vector3.new(0.5, 0.5, 0.5)
		anchor.Transparency = 1
		anchor.Anchored = true
		anchor.CanCollide = false
		anchor.Parent = workspace
		targetAnchor = anchor

		local a1 = Instance.new("Attachment")
		a1.Parent = anchor
		attEnd = a1
	end

	if not attStart or attStart.Parent ~= root then
		local a0 = Instance.new("Attachment")
		a0.Name = "GuideStartAttachment"
		a0.Position = Vector3.new(0, -1.5, 0)
		a0.Parent = root
		attStart = a0

		if beam then
			beam:Destroy()
		end
		local newBeam = Instance.new("Beam")
		newBeam.Name = "FtueGuideBeam"
		newBeam.Attachment0 = a0
		newBeam.Attachment1 = attEnd
		newBeam.Width0 = 0.75
		newBeam.Width1 = 1.25
		newBeam.FaceCamera = true
		newBeam.Color = ColorSequence.new(Color3.fromRGB(65, 240, 255), Color3.fromRGB(255, 215, 70))
		newBeam.LightEmission = 1
		newBeam.Transparency = NumberSequence.new(0.15)
		newBeam.Parent = root
		beam = newBeam
	end

	return true
end

function GuideController.UpdateState(payload: { [string]: any })
	if typeof(payload.UnlockedCapsules) == "number" then
		guideState.UnlockedCapsules = payload.UnlockedCapsules
	end
	guideState.Carrying = typeof(payload.Carrying) == "table"
	if typeof(payload.PendingCash) == "number" then
		guideState.PendingCash = payload.PendingCash
	end
	if typeof(payload.Cash) == "number" then
		guideState.Cash = payload.Cash
	end
	local hasFilled = false
	if typeof(payload.Capsules) == "table" then
		for _, _ in pairs(payload.Capsules) do
			hasFilled = true
			break
		end
	end
	guideState.HasAnyCapsuleFilled = hasFilled
end

function GuideController.Init()
	RunService.Heartbeat:Connect(function()
		if guideState.UnlockedCapsules >= 2 then
			if beam then
				beam.Enabled = false
			end
			return
		end
		if not ensureBeamObjects() or not beam or not targetAnchor then
			return
		end

		local char = localPlayer.Character
		local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
		if not root or not root:IsA("BasePart") then
			beam.Enabled = false
			return
		end

		local targetPos: Vector3? = nil
		local station = findMyStation()

		if guideState.Carrying and station then
			local cap1 = station:FindFirstChild("Capsule_1")
			local base = if cap1 then cap1:FindFirstChild("BasePedestal") else nil
			if base and base:IsA("BasePart") then
				targetPos = base.Position + Vector3.new(0, 2, 0)
			end
		elseif guideState.Cash >= 30 and station then
			local cap2 = station:FindFirstChild("Capsule_2")
			local unlockPad = if cap2 then cap2:FindFirstChild("UnlockPad") else nil
			if unlockPad and unlockPad:IsA("BasePart") then
				targetPos = unlockPad.Position + Vector3.new(0, 1.5, 0)
			end
		elseif guideState.HasAnyCapsuleFilled and guideState.PendingCash >= 30 and station then
			local collectPad = station:FindFirstChild("CollectPad")
			if collectPad and collectPad:IsA("BasePart") then
				targetPos = collectPad.Position + Vector3.new(0, 1.5, 0)
			end
		elseif not guideState.HasAnyCapsuleFilled then
			targetPos = getNearestNodePos(root.Position)
		end

		if targetPos then
			targetAnchor.Position = targetPos
			beam.Enabled = true
		else
			beam.Enabled = false
		end
	end)
end

return GuideController
