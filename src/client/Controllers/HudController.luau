--!strict
-- HUD responsive para móvil y PC usando UserInputService.PreferredInput.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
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
local toastToken = 0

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
			hintLabel.Text = actionVerb .. " sobre un núcleo en el cráter central para capturar"
		end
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
				carryLabel.Text = ("Llevando: %s ($%d/s)"):format(
					payload.Carrying.DisplayName,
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
end

return HudController
