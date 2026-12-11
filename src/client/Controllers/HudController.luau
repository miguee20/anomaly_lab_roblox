--!strict
-- HUD responsive para móvil y PC usando UserInputService.PreferredInput.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Net.Remotes)

local HudController = {}

local localPlayer = Players.LocalPlayer
local cashLabel: TextLabel? = nil
local rateLabel: TextLabel? = nil
local pendingLabel: TextLabel? = nil
local collectButton: TextButton? = nil
local carryLabel: TextLabel? = nil
local hintLabel: TextLabel? = nil
local toastLabel: TextLabel? = nil
local escapeBanner: Frame? = nil
local escapeBannerLabel: TextLabel? = nil
local minigamePanel: Frame? = nil
local minigameTitle: TextLabel? = nil
local minigameSweetSpot: Frame? = nil
local minigameCursor: Frame? = nil
local minigameCatchBtn: TextButton? = nil

local toastToken = 0
local alarmToken = 0
local activeEscapeId: string? = nil
local sweetMin = 0.36
local sweetMax = 0.64
local cursorPos = 0.5
local cursorDir = 1
local minigameConn: RBXScriptConnection? = nil

local function formatNumber(amount: number): string
	local rounded = math.floor(amount)
	if rounded >= 1000000 then
		return ("%.2fM"):format(rounded / 1000000)
	elseif rounded >= 1000 then
		return ("%.1fK"):format(rounded / 1000)
	end
	return tostring(rounded)
end

local function applyInputStyle(isCarrying: boolean)
	local preferred = UserInputService.PreferredInput
	local actionVerb = "Pulsa [E]"
	if preferred == Enum.PreferredInput.Touch then
		actionVerb = "Toca el botón"
		if collectButton then
			collectButton.Size = UDim2.fromScale(0.46, 0.34)
		end
	elseif preferred == Enum.PreferredInput.Gamepad then
		actionVerb = "Pulsa el botón del mando"
		if collectButton then
			collectButton.Size = UDim2.fromScale(0.42, 0.3)
		end
	elseif preferred == Enum.PreferredInput.KeyboardAndMouse then
		actionVerb = "Pulsa [E]"
		if collectButton then
			collectButton.Size = UDim2.fromScale(0.42, 0.28)
		end
	else
		actionVerb = "Interactúa"
	end

	if hintLabel then
		if isCarrying then
			hintLabel.Text = actionVerb .. " frente a una cápsula de tu estación para depositar"
		else
			hintLabel.Text = actionVerb .. " sobre un núcleo en el cráter (o F en cápsula para sobrecargar)"
		end
	end
	if minigameCatchBtn then
		minigameCatchBtn.Text = if preferred == Enum.PreferredInput.Touch then "¡TOCA PARA ATRAPAR!" else "¡ATRAPAR!"
	end
end

local currentCarrying = false

local function showToast(message: string)
	if not toastLabel or message == "" then
		return
	end
	toastToken += 1
	local myToken = toastToken
	toastLabel.Text = message
	toastLabel.Visible = true
	toastLabel.TextTransparency = 0
	toastLabel.BackgroundTransparency = 0.15

	task.delay(2.2, function()
		if toastToken ~= myToken or not toastLabel then
			return
		end
		local tween = TweenService:Create(
			toastLabel,
			TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ TextTransparency = 1, BackgroundTransparency = 1 }
		)
		tween:Play()
		tween.Completed:Connect(function()
			if toastToken == myToken and toastLabel then
				toastLabel.Visible = false
			end
		end)
	end)
end

local function buildGui()
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local existing = playerGui:FindFirstChild("AnomalyLabHud")
	if existing then
		existing:Destroy()
	end

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "AnomalyLabHud"
	screenGui.ResetOnSpawn = false
	screenGui.IgnoreGuiInset = false
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.Parent = playerGui

	-- Panel superior izquierdo (economía + botón cobrar)
	local statsFrame = Instance.new("Frame")
	statsFrame.Name = "StatsPanel"
	statsFrame.Position = UDim2.fromScale(0.02, 0.03)
	statsFrame.Size = UDim2.fromScale(0.28, 0.22)
	statsFrame.BackgroundColor3 = Color3.fromRGB(16, 22, 34)
	statsFrame.BackgroundTransparency = 0.15
	statsFrame.BorderSizePixel = 0
	statsFrame.Parent = screenGui

	local statsConstraint = Instance.new("UISizeConstraint")
	statsConstraint.MinSize = Vector2.new(210, 125)
	statsConstraint.MaxSize = Vector2.new(360, 180)
	statsConstraint.Parent = statsFrame

	local statsCorner = Instance.new("UICorner")
	statsCorner.CornerRadius = UDim.new(0, 12)
	statsCorner.Parent = statsFrame

	local statsStroke = Instance.new("UIStroke")
	statsStroke.Color = Color3.fromRGB(0, 195, 255)
	statsStroke.Thickness = 1.5
	statsStroke.Parent = statsFrame

	local cash = Instance.new("TextLabel")
	cash.Name = "CashLabel"
	cash.Position = UDim2.fromScale(0.06, 0.08)
	cash.Size = UDim2.fromScale(0.88, 0.25)
	cash.BackgroundTransparency = 1
	cash.Font = Enum.Font.GothamBold
	cash.TextXAlignment = Enum.TextXAlignment.Left
	cash.TextScaled = true
	cash.TextColor3 = Color3.fromRGB(120, 255, 165)
	cash.Text = "$0"
	cash.Parent = statsFrame
	cashLabel = cash

	local rate = Instance.new("TextLabel")
	rate.Name = "RateLabel"
	rate.Position = UDim2.fromScale(0.06, 0.35)
	rate.Size = UDim2.fromScale(0.88, 0.2)
	rate.BackgroundTransparency = 1
	rate.Font = Enum.Font.Gotham
	rate.TextXAlignment = Enum.TextXAlignment.Left
	rate.TextScaled = true
	rate.TextColor3 = Color3.fromRGB(170, 225, 255)
	rate.Text = "+$0/s"
	rate.Parent = statsFrame
	rateLabel = rate

	local pending = Instance.new("TextLabel")
	pending.Name = "PendingLabel"
	pending.Position = UDim2.fromScale(0.06, 0.6)
	pending.Size = UDim2.fromScale(0.46, 0.3)
	pending.BackgroundTransparency = 1
	pending.Font = Enum.Font.GothamSemibold
	pending.TextXAlignment = Enum.TextXAlignment.Left
	pending.TextScaled = true
	pending.TextColor3 = Color3.fromRGB(255, 220, 110)
	pending.Text = "Pendiente: $0"
	pending.Parent = statsFrame
	pendingLabel = pending

	local collectBtn = Instance.new("TextButton")
	collectBtn.Name = "CollectButton"
	collectBtn.AnchorPoint = Vector2.new(1, 0.5)
	collectBtn.Position = UDim2.fromScale(0.94, 0.74)
	collectBtn.Size = UDim2.fromScale(0.42, 0.28)
	collectBtn.BackgroundColor3 = Color3.fromRGB(35, 195, 110)
	collectBtn.Font = Enum.Font.GothamBold
	collectBtn.TextScaled = true
	collectBtn.TextColor3 = Color3.fromRGB(12, 22, 18)
	collectBtn.Text = "Cobrar"
	collectBtn.Parent = statsFrame
	collectButton = collectBtn

	local btnCorner = Instance.new("UICorner")
	btnCorner.CornerRadius = UDim.new(0, 8)
	btnCorner.Parent = collectBtn

	-- Barra inferior central (anomalía en mano + guía)
	local carryFrame = Instance.new("Frame")
	carryFrame.Name = "CarryPanel"
	carryFrame.AnchorPoint = Vector2.new(0.5, 1)
	carryFrame.Position = UDim2.fromScale(0.5, 0.96)
	carryFrame.Size = UDim2.fromScale(0.46, 0.11)
	carryFrame.BackgroundColor3 = Color3.fromRGB(16, 22, 34)
	carryFrame.BackgroundTransparency = 0.15
	carryFrame.BorderSizePixel = 0
	carryFrame.Parent = screenGui

	local carryConstraint = Instance.new("UISizeConstraint")
	carryConstraint.MinSize = Vector2.new(260, 62)
	carryConstraint.MaxSize = Vector2.new(540, 96)
	carryConstraint.Parent = carryFrame

	local carryCorner = Instance.new("UICorner")
	carryCorner.CornerRadius = UDim.new(0, 12)
	carryCorner.Parent = carryFrame

	local carryStroke = Instance.new("UIStroke")
	carryStroke.Color = Color3.fromRGB(85, 150, 210)
	carryStroke.Thickness = 1.5
	carryStroke.Parent = carryFrame

	local carry = Instance.new("TextLabel")
	carry.Name = "CarryLabel"
	carry.Position = UDim2.fromScale(0.04, 0.08)
	carry.Size = UDim2.fromScale(0.92, 0.45)
	carry.BackgroundTransparency = 1
	carry.Font = Enum.Font.GothamBold
	carry.TextScaled = true
	carry.TextColor3 = Color3.fromRGB(235, 245, 255)
	carry.Text = "Manos vacías"
	carry.Parent = carryFrame
	carryLabel = carry

	local hint = Instance.new("TextLabel")
	hint.Name = "HintLabel"
	hint.Position = UDim2.fromScale(0.04, 0.54)
	hint.Size = UDim2.fromScale(0.92, 0.38)
	hint.BackgroundTransparency = 1
	hint.Font = Enum.Font.Gotham
	hint.TextScaled = true
	hint.TextColor3 = Color3.fromRGB(160, 210, 245)
	hint.Text = ""
	hint.Parent = carryFrame
	hintLabel = hint

	-- Toast superior central
	local toast = Instance.new("TextLabel")
	toast.Name = "ToastLabel"
	toast.AnchorPoint = Vector2.new(0.5, 0)
	toast.Position = UDim2.fromScale(0.5, 0.04)
	toast.Size = UDim2.fromScale(0.36, 0.065)
	toast.BackgroundColor3 = Color3.fromRGB(18, 28, 44)
	toast.BackgroundTransparency = 0.15
	toast.Font = Enum.Font.GothamBold
	toast.TextScaled = true
	toast.TextColor3 = Color3.fromRGB(255, 240, 140)
	toast.Visible = false
	toast.Parent = screenGui
	toastLabel = toast

	local toastConstraint = Instance.new("UISizeConstraint")
	toastConstraint.MinSize = Vector2.new(220, 36)
	toastConstraint.MaxSize = Vector2.new(440, 56)
	toastConstraint.Parent = toast

	local toastCorner = Instance.new("UICorner")
	toastCorner.CornerRadius = UDim.new(0, 10)
	toastCorner.Parent = toast

	local collectRemote = Remotes.Get("CollectCash")
	collectBtn.Activated:Connect(function()
		collectRemote:FireServer()
	end)

	-- Banner de Alarma Global de Fuga
	local banner = Instance.new("Frame")
	banner.Name = "EscapeBanner"
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.Position = UDim2.fromScale(0.5, 0.12)
	banner.Size = UDim2.fromScale(0.46, 0.075)
	banner.BackgroundColor3 = Color3.fromRGB(58, 14, 22)
	banner.BackgroundTransparency = 0.1
	banner.Visible = false
	banner.Parent = screenGui
	escapeBanner = banner

	local bannerConstraint = Instance.new("UISizeConstraint")
	bannerConstraint.MinSize = Vector2.new(250, 42)
	bannerConstraint.MaxSize = Vector2.new(560, 66)
	bannerConstraint.Parent = banner

	local bannerCorner = Instance.new("UICorner")
	bannerCorner.CornerRadius = UDim.new(0, 10)
	bannerCorner.Parent = banner

	local bannerStroke = Instance.new("UIStroke")
	bannerStroke.Color = Color3.fromRGB(255, 75, 95)
	bannerStroke.Thickness = 2
	bannerStroke.Parent = banner

	local bannerText = Instance.new("TextLabel")
	bannerText.Name = "BannerText"
	bannerText.Size = UDim2.fromScale(0.96, 0.88)
	bannerText.Position = UDim2.fromScale(0.02, 0.06)
	bannerText.BackgroundTransparency = 1
	bannerText.Font = Enum.Font.GothamBold
	bannerText.TextScaled = true
	bannerText.TextColor3 = Color3.fromRGB(255, 225, 225)
	bannerText.Text = ""
	bannerText.Parent = banner
	escapeBannerLabel = bannerText

	-- Modal de Minijuego de Captura (timing bar PC + Móvil)
	local mgPanel = Instance.new("Frame")
	mgPanel.Name = "MinigamePanel"
	mgPanel.AnchorPoint = Vector2.new(0.5, 0.5)
	mgPanel.Position = UDim2.fromScale(0.5, 0.62)
	mgPanel.Size = UDim2.fromScale(0.44, 0.22)
	mgPanel.BackgroundColor3 = Color3.fromRGB(16, 22, 34)
	mgPanel.BackgroundTransparency = 0.08
	mgPanel.Visible = false
	mgPanel.Parent = screenGui
	minigamePanel = mgPanel

	local mgConstraint = Instance.new("UISizeConstraint")
	mgConstraint.MinSize = Vector2.new(280, 145)
	mgConstraint.MaxSize = Vector2.new(520, 210)
	mgConstraint.Parent = mgPanel

	local mgCorner = Instance.new("UICorner")
	mgCorner.CornerRadius = UDim.new(0, 14)
	mgCorner.Parent = mgPanel

	local mgStroke = Instance.new("UIStroke")
	mgStroke.Color = Color3.fromRGB(255, 190, 60)
	mgStroke.Thickness = 2
	mgStroke.Parent = mgPanel

	local mgTitle = Instance.new("TextLabel")
	mgTitle.Name = "Title"
	mgTitle.Position = UDim2.fromScale(0.05, 0.08)
	mgTitle.Size = UDim2.fromScale(0.78, 0.22)
	mgTitle.BackgroundTransparency = 1
	mgTitle.Font = Enum.Font.GothamBold
	mgTitle.TextScaled = true
	mgTitle.TextXAlignment = Enum.TextXAlignment.Left
	mgTitle.TextColor3 = Color3.fromRGB(255, 230, 140)
	mgTitle.Text = "¡Captura la anomalía!"
	mgTitle.Parent = mgPanel
	minigameTitle = mgTitle

	local closeBtn = Instance.new("TextButton")
	closeBtn.Name = "CloseButton"
	closeBtn.AnchorPoint = Vector2.new(1, 0)
	closeBtn.Position = UDim2.fromScale(0.96, 0.08)
	closeBtn.Size = UDim2.fromScale(0.1, 0.22)
	closeBtn.BackgroundColor3 = Color3.fromRGB(70, 34, 42)
	closeBtn.Font = Enum.Font.GothamBold
	closeBtn.TextScaled = true
	closeBtn.TextColor3 = Color3.fromRGB(255, 200, 200)
	closeBtn.Text = "X"
	closeBtn.Parent = mgPanel

	local closeCorner = Instance.new("UICorner")
	closeCorner.CornerRadius = UDim.new(0, 6)
	closeCorner.Parent = closeBtn

	local barTrack = Instance.new("Frame")
	barTrack.Name = "BarTrack"
	barTrack.Position = UDim2.fromScale(0.06, 0.38)
	barTrack.Size = UDim2.fromScale(0.88, 0.2)
	barTrack.BackgroundColor3 = Color3.fromRGB(32, 40, 58)
	barTrack.BorderSizePixel = 0
	barTrack.Parent = mgPanel

	local trackCorner = Instance.new("UICorner")
	trackCorner.CornerRadius = UDim.new(0, 8)
	trackCorner.Parent = barTrack

	local sweet = Instance.new("Frame")
	sweet.Name = "SweetSpot"
	sweet.Position = UDim2.fromScale(0.36, 0)
	sweet.Size = UDim2.fromScale(0.28, 1)
	sweet.BackgroundColor3 = Color3.fromRGB(50, 220, 125)
	sweet.BorderSizePixel = 0
	sweet.Parent = barTrack
	minigameSweetSpot = sweet

	local sweetCorner = Instance.new("UICorner")
	sweetCorner.CornerRadius = UDim.new(0, 8)
	sweetCorner.Parent = sweet

	local cursor = Instance.new("Frame")
	cursor.Name = "Cursor"
	cursor.AnchorPoint = Vector2.new(0.5, 0.5)
	cursor.Position = UDim2.fromScale(0.5, 0.5)
	cursor.Size = UDim2.fromScale(0.035, 1.25)
	cursor.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	cursor.BorderSizePixel = 0
	cursor.Parent = barTrack
	minigameCursor = cursor

	local catchBtn = Instance.new("TextButton")
	catchBtn.Name = "CatchButton"
	catchBtn.AnchorPoint = Vector2.new(0.5, 1)
	catchBtn.Position = UDim2.fromScale(0.5, 0.92)
	catchBtn.Size = UDim2.fromScale(0.68, 0.26)
	catchBtn.BackgroundColor3 = Color3.fromRGB(255, 185, 45)
	catchBtn.Font = Enum.Font.GothamBold
	catchBtn.TextScaled = true
	catchBtn.TextColor3 = Color3.fromRGB(24, 18, 8)
	catchBtn.Text = "¡ATRAPAR!"
	catchBtn.Parent = mgPanel
	minigameCatchBtn = catchBtn

	local catchCorner = Instance.new("UICorner")
	catchCorner.CornerRadius = UDim.new(0, 10)
	catchCorner.Parent = catchBtn

	local function closeMinigame()
		activeEscapeId = nil
		if minigameConn then
			minigameConn:Disconnect()
			minigameConn = nil
		end
		if minigamePanel then
			minigamePanel.Visible = false
		end
	end

	closeBtn.Activated:Connect(closeMinigame)

	local captureEscapedRemote = Remotes.Get("CaptureEscaped")
	catchBtn.Activated:Connect(function()
		if not activeEscapeId then
			return
		end
		local escapeId = activeEscapeId
		local hit = cursorPos >= sweetMin and cursorPos <= sweetMax
		closeMinigame()
		captureEscapedRemote:FireServer(escapeId, hit)
	end)
end

function HudController.Init()
	buildGui()
	applyInputStyle(false)

	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		applyInputStyle(currentCarrying)
	end)

	local syncRemote = Remotes.Get("PlayerDataSync")
	syncRemote.OnClientEvent:Connect(function(payload: any)
		if typeof(payload) ~= "table" then
			return
		end
		if cashLabel and typeof(payload.Cash) == "number" then
			cashLabel.Text = "$" .. formatNumber(payload.Cash)
		end
		if rateLabel and typeof(payload.CashPerSec) == "number" then
			rateLabel.Text = ("+$%s/s"):format(formatNumber(payload.CashPerSec))
		end
		if pendingLabel and typeof(payload.PendingCash) == "number" then
			pendingLabel.Text = "Pendiente: $" .. formatNumber(payload.PendingCash)
		end

		if typeof(payload.Carrying) == "table" and typeof(payload.Carrying.DisplayName) == "string" then
			currentCarrying = true
			if carryLabel then
				local mutLabel = if typeof(payload.Carrying.MutationDisplayName) == "string"
					then payload.Carrying.MutationDisplayName
					else "Estable"
				carryLabel.Text = ("Llevando: %s [%s] ($%d/s)"):format(
					payload.Carrying.DisplayName,
					mutLabel,
					payload.Carrying.BaseCashPerSec or 0
				)
				carryLabel.TextColor3 = Color3.fromRGB(120, 255, 190)
			end
		else
			currentCarrying = false
			if carryLabel then
				carryLabel.Text = "Manos vacías"
				carryLabel.TextColor3 = Color3.fromRGB(235, 245, 255)
			end
		end
		applyInputStyle(currentCarrying)

		if typeof(payload.Toast) == "string" and payload.Toast ~= "" then
			showToast(payload.Toast)
		end
	end)

	local escapedRemote = Remotes.Get("AnomalyEscaped")
	escapedRemote.OnClientEvent:Connect(function(payload: any)
		if typeof(payload) ~= "table" then
			return
		end
		if payload.Action == "Alarm" then
			alarmToken += 1
			local myToken = alarmToken
			local duration = if typeof(payload.Duration) == "number" then payload.Duration else 20
			local endsAt = os.clock() + duration
			local name = tostring(payload.DisplayName or "Anomalía")
			local mut = tostring(payload.MutationName or "")
			local cps = tonumber(payload.CashPerSec) or 0
			if escapeBanner and escapeBannerLabel then
				escapeBanner.Visible = true
				task.spawn(function()
					while alarmToken == myToken and escapeBanner and escapeBanner.Visible do
						local left = math.max(0, math.ceil(endsAt - os.clock()))
						escapeBannerLabel.Text = ("¡ALARMA DE FUGA! %s [%s] ($%d/s) — %ds"):format(name, mut, cps, left)
						if left <= 0 then
							escapeBanner.Visible = false
							break
						end
						task.wait(0.25)
					end
				end)
			end
		elseif payload.Action == "Captured" then
			alarmToken += 1
			if escapeBanner then
				escapeBanner.Visible = false
			end
			local winner = tostring(payload.WinnerName or "Alguien")
			local name = tostring(payload.DisplayName or "Anomalía")
			showToast(("%s atrapó la fuga: %s"):format(winner, name))
		elseif payload.Action == "Expired" then
			alarmToken += 1
			if escapeBanner then
				escapeBanner.Visible = false
			end
		elseif payload.Action == "OpenMinigame" then
			local escapeId = payload.EscapeId
			if typeof(escapeId) ~= "string" then
				return
			end
			activeEscapeId = escapeId
			local width = if typeof(payload.SweetSpotWidth) == "number" then math.clamp(payload.SweetSpotWidth, 0.15, 0.45) else 0.28
			local center = 0.3 + math.random() * 0.4
			sweetMin = math.clamp(center - width * 0.5, 0.1, 0.9 - width)
			sweetMax = sweetMin + width
			if minigameSweetSpot then
				minigameSweetSpot.Position = UDim2.fromScale(sweetMin, 0)
				minigameSweetSpot.Size = UDim2.fromScale(width, 1)
			end
			if minigameTitle then
				minigameTitle.Text = ("¡Atrapa %s ($%d/s)!"):format(
					tostring(payload.DisplayName or "Anomalía"),
					tonumber(payload.CashPerSec) or 0
				)
			end
			cursorPos = 0.05
			cursorDir = 1
			if minigameConn then
				minigameConn:Disconnect()
			end
			minigameConn = RunService.RenderStepped:Connect(function(dt: number)
				cursorPos += cursorDir * dt * 1.45
				if cursorPos >= 0.98 then
					cursorPos = 0.98
					cursorDir = -1
				elseif cursorPos <= 0.02 then
					cursorPos = 0.02
					cursorDir = 1
				end
				if minigameCursor then
					minigameCursor.Position = UDim2.fromScale(cursorPos, 0.5)
				end
			end)
			if minigamePanel then
				minigamePanel.Visible = true
			end
		end
	end)
end

return HudController
