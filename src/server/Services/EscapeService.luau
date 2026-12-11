--!strict
-- Gestiona anomalías fugadas tras ruptura de cápsula, alarma global y minijuego de captura.

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AnomalyConfig = require(Shared.Config.AnomalyConfig)
local Remotes = require(Shared.Net.Remotes)

local AnomalySpawnService = require(script.Parent.AnomalySpawnService)
local DataService = require(script.Parent.DataService)
local LabMapService = require(script.Parent.LabMapService)

local ESCAPED_TAG = "EscapedAnomaly"
local CATCH_COOLDOWN = 0.5

export type ActiveEscape = {
	EscapeId: string,
	Part: Part,
	AnomalyId: string,
	MutationId: string,
	CashPerSec: number,
	ExpiresAt: number,
}

local EscapeService = {}

local rng = Random.new()
local activeEscapes: { [string]: ActiveEscape } = {}
local lastCatchTick: { [number]: number } = {}
local anomalyEscapedRemote: RemoteEvent? = nil
local playFeedbackRemote: RemoteEvent? = nil

local function getPlayerPosition(player: Player): Vector3?
	local char = player.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if root and root:IsA("BasePart") then
		return root.Position
	end
	return nil
end

local function destroyEscape(escapeId: string)
	local record = activeEscapes[escapeId]
	activeEscapes[escapeId] = nil
	if record and record.Part.Parent then
		record.Part:Destroy()
	end
end

local function handleAttemptCapture(player: Player, escapeId: string, hitSuccess: boolean)
	if not DataService.IsLoaded(player) then
		return
	end
	local nowClock = os.clock()
	if (nowClock - (lastCatchTick[player.UserId] or 0)) < CATCH_COOLDOWN then
		return
	end
	lastCatchTick[player.UserId] = nowClock

	local record = activeEscapes[escapeId]
	if not record or not record.Part.Parent then
		DataService.SyncPlayer(player, "La anomalía fugada ya desapareció.")
		return
	end
	if os.time() >= record.ExpiresAt then
		destroyEscape(escapeId)
		return
	end

	local playerPos = getPlayerPosition(player)
	if not playerPos or (playerPos - record.Part.Position).Magnitude > AnomalyConfig.ESCAPE.MaxCatchDistance then
		DataService.SyncPlayer(player, "Acércate más a la anomalía fugada.")
		return
	end

	if not hitSuccess then
		DataService.SyncPlayer(player, "¡Fallaste el timing! Inténtalo de nuevo.")
		return
	end

	local def = AnomalyConfig.GetAnomaly(record.AnomalyId)
	local mut = AnomalyConfig.GetMutation(record.MutationId)
	if not def then
		destroyEscape(escapeId)
		return
	end

	local cashPerSec = record.CashPerSec
	local anomalyId = record.AnomalyId
	local mutationId = record.MutationId
	destroyEscape(escapeId)

	if anomalyEscapedRemote then
		anomalyEscapedRemote:FireAllClients({
			Action = "Captured",
			EscapeId = escapeId,
			WinnerName = player.DisplayName,
			DisplayName = def.DisplayName,
			MutationName = mut.DisplayName,
		})
	end

	local profile = DataService.GetProfile(player)
	if profile and profile.CarryingAnomalyId == nil then
		DataService.SetCarrying(player, anomalyId, mutationId)
		DataService.RegisterDiscovery(player, anomalyId)
		AnomalySpawnService.SetCarryVisual(player, anomalyId, mutationId)
		DataService.SyncPlayer(
			player,
			("¡Atrapaste fuga: %s [%s] ($%d/s)!"):format(def.DisplayName, mut.DisplayName, cashPerSec)
		)
		if playFeedbackRemote then
			playFeedbackRemote:FireClient(player, {
				Sound = "PowerUp",
				Popup = "¡FUGA ATRAPADA!",
				Color = mut.Color,
			})
		end
	else
		local bonus = cashPerSec * AnomalyConfig.ESCAPE.FullHandsBonusSeconds
		DataService.AddCash(player, bonus)
		DataService.SyncPlayer(
			player,
			("¡Fuga neutralizada! Manos llenas: bono +$%d"):format(bonus)
		)
		if playFeedbackRemote then
			playFeedbackRemote:FireClient(player, {
				Sound = "Coin",
				Popup = "+$" .. tostring(bonus),
				Color = Color3.fromRGB(100, 255, 145),
			})
		end
	end
end

function EscapeService.SpawnEscapedAnomaly(originPos: Vector3, anomalyId: string, mutationId: string, ownerName: string): string?
	local def = AnomalyConfig.GetAnomaly(anomalyId)
	if not def then
		return nil
	end
	local mut = AnomalyConfig.GetMutation(mutationId)
	local cashPerSec = AnomalyConfig.ComputeCashPerSec(def.Id, mut.Id)
	local displayColor = if mut.Id ~= "Stable" then mut.Color else def.Color

	local escapeId = HttpService:GenerateGUID(false)
	local duration = AnomalyConfig.ESCAPE.DurationSeconds
	local expiresAt = os.time() + duration

	local part = Instance.new("Part")
	part.Name = "Escaped_" .. def.Id
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.new(def.Size + 0.8, def.Size + 0.8, def.Size + 0.8)
	part.Position = originPos + Vector3.new(0, 2, 0)
	part.Anchored = true
	part.CanCollide = false
	part.Material = Enum.Material.Neon
	part.Color = displayColor

	part:SetAttribute("EscapeId", escapeId)
	part:SetAttribute("AnomalyId", def.Id)
	part:SetAttribute("Mutation", mut.Id)
	part:SetAttribute("ValuePerSec", cashPerSec)
	part:SetAttribute("ExpiresAt", expiresAt)

	local light = Instance.new("PointLight")
	light.Color = displayColor
	light.Range = 18
	light.Brightness = 2.4
	light.Parent = part

	local particles = Instance.new("ParticleEmitter")
	particles.Color = ColorSequence.new(displayColor)
	particles.Rate = 24
	particles.Lifetime = NumberRange.new(0.4, 0.9)
	particles.Speed = NumberRange.new(4, 9)
	particles.Size = NumberSequence.new(0.45, 0)
	particles.Parent = part

	local gui = Instance.new("BillboardGui")
	gui.Name = "EscapeBillboard"
	gui.Size = UDim2.fromOffset(190, 60)
	gui.StudsOffset = Vector3.new(0, def.Size + 2.2, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 120
	gui.Parent = part

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(36, 12, 18)
	bg.BackgroundTransparency = 0.15
	bg.BorderSizePixel = 0
	bg.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = bg

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -8, 0.52, 0)
	title.Position = UDim2.fromOffset(4, 2)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBold
	title.TextScaled = true
	title.TextColor3 = displayColor
	title.Text = ("¡FUGA! %s [%s]"):format(def.DisplayName, mut.DisplayName)
	title.Parent = bg

	local sub = Instance.new("TextLabel")
	sub.Name = "TimerLabel"
	sub.Size = UDim2.new(1, -8, 0.44, 0)
	sub.Position = UDim2.new(0, 4, 0.54, 0)
	sub.BackgroundTransparency = 1
	sub.Font = Enum.Font.GothamSemibold
	sub.TextScaled = true
	sub.TextColor3 = Color3.fromRGB(255, 225, 130)
	sub.Text = ("$%d/s · %ds"):format(cashPerSec, duration)
	sub.Parent = bg

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "CatchPrompt"
	prompt.ActionText = "¡Atrapar Fuga!"
	prompt.ObjectText = ("%s [%s]"):format(def.DisplayName, mut.DisplayName)
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 16
	prompt.RequiresLineOfSight = false
	prompt.Parent = part

	prompt.Triggered:Connect(function(player: Player)
		if not DataService.IsLoaded(player) or not activeEscapes[escapeId] then
			return
		end
		if anomalyEscapedRemote then
			anomalyEscapedRemote:FireClient(player, {
				Action = "OpenMinigame",
				EscapeId = escapeId,
				DisplayName = def.DisplayName,
				MutationName = mut.DisplayName,
				CashPerSec = cashPerSec,
				SweetSpotWidth = if mut.Id == "Golden" or mut.Id == "Abyss" then 0.2 else 0.28,
			})
		end
	end)

	part.Parent = LabMapService.GetEscapedFolder()
	CollectionService:AddTag(part, ESCAPED_TAG)

	activeEscapes[escapeId] = {
		EscapeId = escapeId,
		Part = part,
		AnomalyId = def.Id,
		MutationId = mut.Id,
		CashPerSec = cashPerSec,
		ExpiresAt = expiresAt,
	}

	if anomalyEscapedRemote then
		anomalyEscapedRemote:FireAllClients({
			Action = "Alarm",
			EscapeId = escapeId,
			DisplayName = def.DisplayName,
			MutationName = mut.DisplayName,
			CashPerSec = cashPerSec,
			OwnerName = ownerName,
			Duration = duration,
		})
	end

	-- Rebote errático alrededor del cráter hasta que sea capturada o expire
	task.spawn(function()
		local startPos = part.Position
		local nextAngle = rng:NextNumber(0, math.pi * 2)
		local nextRadius = rng:NextNumber(8, AnomalyConfig.ESCAPE.RoamRadius)
		local targetPos = Vector3.new(math.cos(nextAngle) * nextRadius, 3.6, math.sin(nextAngle) * nextRadius)
		local bounceStart = os.clock()
		local bounceDuration = AnomalyConfig.ESCAPE.BounceInterval

		while activeEscapes[escapeId] and part.Parent do
			local remaining = expiresAt - os.time()
			if remaining <= 0 then
				destroyEscape(escapeId)
				if anomalyEscapedRemote then
					anomalyEscapedRemote:FireAllClients({
						Action = "Expired",
						EscapeId = escapeId,
						DisplayName = def.DisplayName,
					})
				end
				break
			end

			local alpha = (os.clock() - bounceStart) / bounceDuration
			if alpha >= 1 then
				startPos = targetPos
				nextAngle = rng:NextNumber(0, math.pi * 2)
				nextRadius = rng:NextNumber(8, AnomalyConfig.ESCAPE.RoamRadius)
				targetPos = Vector3.new(math.cos(nextAngle) * nextRadius, 3.6, math.sin(nextAngle) * nextRadius)
				bounceStart = os.clock()
				alpha = 0
			end

			local lerped = startPos:Lerp(targetPos, alpha)
			local arcY = math.sin(alpha * math.pi) * 6.5
			part.Position = Vector3.new(lerped.X, 3.6 + arcY, lerped.Z)
			sub.Text = ("$%d/s · %ds"):format(cashPerSec, remaining)
			task.wait(0.05)
		end
	end)

	return escapeId
end

function EscapeService.Init()
	anomalyEscapedRemote = Remotes.Get("AnomalyEscaped")
	playFeedbackRemote = Remotes.Get("PlayFeedback")
	local captureEscapedRemote = Remotes.Get("CaptureEscaped")

	captureEscapedRemote.OnServerEvent:Connect(function(player: Player, escapeId: any, hitSuccess: any)
		if typeof(escapeId) ~= "string" or #escapeId > 64 or typeof(hitSuccess) ~= "boolean" then
			return
		end
		handleAttemptCapture(player, escapeId, hitSuccess)
	end)
end

return EscapeService
