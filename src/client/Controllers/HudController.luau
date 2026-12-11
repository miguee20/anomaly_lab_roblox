--!strict
-- UI comercial estilo Roblox Top Simulator/Tycoon (vibrante, chunky 3D, responsive PC y móvil).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AnomalyConfig = require(Shared.Config.AnomalyConfig)
local MonetizationConfig = require(Shared.Config.MonetizationConfig)
local Remotes = require(Shared.Net.Remotes)

local AudioController = require(script.Parent.AudioController)
local GuideController = require(script.Parent.GuideController)

local HudController = {}

local localPlayer = Players.LocalPlayer
local cashLabel: TextLabel? = nil
local rateLabel: TextLabel? = nil
local multLabel: TextLabel? = nil
local collectButton: TextButton? = nil
local carryLabel: TextLabel? = nil
local hintLabel: TextLabel? = nil
local toastLabel: TextLabel? = nil

local shopPanel: Frame? = nil
local indexPanel: Frame? = nil
local indexSummaryLabel: TextLabel? = nil
local indexCards: { [string]: { Frame: Frame, Title: TextLabel, Sub: TextLabel, Dot: Frame } } = {}
local rebirthPanel: Frame? = nil
local rebirthInfoLabel: TextLabel? = nil
local rebirthBarFill: Frame? = nil
local rebirthBarText: TextLabel? = nil
local rebirthActionBtn: TextButton? = nil

local escapeBanner: Frame? = nil
local escapeBannerLabel: TextLabel? = nil
local stormBanner: Frame? = nil
local stormBannerLabel: TextLabel? = nil
local minigamePanel: Frame? = nil
local minigameTitle: TextLabel? = nil
local minigameSweetSpot: Frame? = nil
local minigameCursor: Frame? = nil
local minigameCatchBtn: TextButton? = nil

local toastToken = 0
local alarmToken = 0
local stormToken = 0
local activeEscapeId: string? = nil
local sweetMin = 0.36
local sweetMax = 0.64
local cursorPos = 0.5
local cursorDir = 1
local minigameConn: RBXScriptConnection? = nil
local currentCarrying = false
local lastState = {
	Cash = 0,
	PendingCash = 0,
	UnlockedCapsules = 1,
	Rebirths = 0,
	ProgressionMult = 1,
}

local function formatNumber(amount: number): string
	local rounded = math.floor(amount)
	if rounded >= 1000000000 then
		return ("%.2fB"):format(rounded / 1000000000)
	elseif rounded >= 1000000 then
		return ("%.2fM"):format(rounded / 1000000)
	elseif rounded >= 1000 then
		return ("%.1fK"):format(rounded / 1000)
	end
	return tostring(rounded)
end

local function styleStroke(parent: Instance, color: Color3, thickness: number)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = parent
end

local function styleTextStroke(label: TextLabel | TextButton, color: Color3?, thickness: number?)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color or Color3.fromRGB(16, 20, 34)
	stroke.Thickness = thickness or 2.2
	stroke.Parent = label
end

local function addGradient(parent: GuiObject, topColor: Color3, bottomColor: Color3)
	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new(topColor, bottomColor)
	grad.Parent = parent
end

local function attachBounceClick(btn: GuiButton)
	local origSize = btn.Size
	btn.MouseButton1Down:Connect(function()
		TweenService:Create(btn, TweenInfo.new(0.08), {
			Size = UDim2.new(origSize.X.Scale * 0.94, origSize.X.Offset, origSize.Y.Scale * 0.94, origSize.Y.Offset),
		}):Play()
	end)
	local function restore()
		TweenService:Create(btn, TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Size = origSize,
		}):Play()
	end
	btn.MouseButton1Up:Connect(restore)
	btn.MouseLeave:Connect(restore)
	btn.Activated:Connect(function()
		AudioController.Play("UiClick")
	end)
end

local function makeChunkyButton(props: {
	Name: string,
	Text: string,
	Pos: UDim2,
	Size: UDim2,
	TopColor: Color3,
	BottomColor: Color3,
	Parent: Instance,
}): TextButton
	local btn = Instance.new("TextButton")
	btn.Name = props.Name
	btn.Position = props.Pos
	btn.Size = props.Size
	btn.BackgroundColor3 = Color3.new(1, 1, 1)
	btn.Font = Enum.Font.FredokaOne
	btn.TextScaled = true
	btn.TextColor3 = Color3.new(1, 1, 1)
	btn.Text = props.Text
	btn.AutoButtonColor = false
	btn.Parent = props.Parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 14)
	corner.Parent = btn

	addGradient(btn, props.TopColor, props.BottomColor)
	styleStroke(btn, Color3.fromRGB(18, 22, 36), 3)
	styleTextStroke(btn, Color3.fromRGB(18, 22, 36), 2.5)
	attachBounceClick(btn)
	return btn
end

local function openModal(target: Frame?)
	for _, panel in ipairs({ shopPanel, indexPanel, rebirthPanel }) do
		if panel then
			panel.Visible = (panel == target) and (not panel.Visible)
		end
	end
end

local function applyInputStyle(isCarrying: boolean)
	local preferred = UserInputService.PreferredInput
	local verb = if preferred == Enum.PreferredInput.Touch
		then "Toca"
		elseif preferred == Enum.PreferredInput.Gamepad then "Pulsa botón"
		else "Pulsa [E]"

	if hintLabel then
		if isCarrying then
			hintLabel.Text = verb .. " en una cápsula libre de tu Lab para conectarla"
		elseif lastState.UnlockedCapsules < 2 then
			if lastState.Cash >= 30 then
				hintLabel.Text = "¡Pisa el botón amarillo frente a Cápsula #2 ($30)!"
			elseif lastState.PendingCash >= 30 then
				hintLabel.Text = "¡Pisa COBRAR o toca el botón verde para recoger tu dinero!"
			else
				hintLabel.Text = "Sigue la flecha luminosa al cráter y captura una anomalía (" .. verb .. ")"
			end
		else
			hintLabel.Text = verb .. " en un núcleo del cráter · Pulsa [F] en tu cápsula para Sobrecargar"
		end
	end
	if minigameCatchBtn then
		minigameCatchBtn.Text = if preferred == Enum.PreferredInput.Touch then "¡TOCA PARA ATRAPAR!" else "¡ATRAPAR!"
	end
end

local function showToast(message: string)
	if not toastLabel or message == "" then
		return
	end
	toastToken += 1
	local myToken = toastToken
	toastLabel.Text = message
	toastLabel.Visible = true
	toastLabel.TextTransparency = 0
	toastLabel.BackgroundTransparency = 0.08

	task.delay(2.4, function()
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

local function createModalBase(screenGui: ScreenGui, name: string, titleText: string, accentColor: Color3): (Frame, Frame)
	local modal = Instance.new("Frame")
	modal.Name = name
	modal.AnchorPoint = Vector2.new(0.5, 0.5)
	modal.Position = UDim2.fromScale(0.5, 0.5)
	modal.Size = UDim2.fromScale(0.62, 0.7)
	modal.BackgroundColor3 = Color3.fromRGB(24, 34, 58)
	modal.Visible = false
	modal.ZIndex = 10
	modal.Parent = screenGui

	local constraint = Instance.new("UISizeConstraint")
	constraint.MinSize = Vector2.new(310, 320)
	constraint.MaxSize = Vector2.new(700, 520)
	constraint.Parent = modal

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 18)
	corner.Parent = modal
	styleStroke(modal, accentColor, 3.5)

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.fromScale(1, 0.14)
	header.BackgroundColor3 = Color3.new(1, 1, 1)
	header.BorderSizePixel = 0
	header.ZIndex = 11
	header.Parent = modal

	local hCorner = Instance.new("UICorner")
	hCorner.CornerRadius = UDim.new(0, 16)
	hCorner.Parent = header
	addGradient(header, accentColor, Color3.fromRGB(28, 42, 74))

	local title = Instance.new("TextLabel")
	title.Position = UDim2.fromScale(0.04, 0.12)
	title.Size = UDim2.fromScale(0.8, 0.76)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.FredokaOne
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextScaled = true
	title.TextColor3 = Color3.new(1, 1, 1)
	title.Text = titleText
	title.ZIndex = 12
	title.Parent = header
	styleTextStroke(title)

	local closeBtn = makeChunkyButton({
		Name = "CloseButton",
		Text = "X",
		Pos = UDim2.fromScale(0.89, 0.14),
		Size = UDim2.fromScale(0.085, 0.72),
		TopColor = Color3.fromRGB(255, 95, 95),
		BottomColor = Color3.fromRGB(190, 35, 50),
		Parent = header,
	})
	closeBtn.ZIndex = 12
	closeBtn.Activated:Connect(function()
		modal.Visible = false
	end)

	local body = Instance.new("Frame")
	body.Name = "Body"
	body.Position = UDim2.fromScale(0.03, 0.16)
	body.Size = UDim2.fromScale(0.94, 0.81)
	body.BackgroundTransparency = 1
	body.ZIndex = 11
	body.Parent = modal

	return modal, body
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

	-- Barra superior central (Efectivo + Tasa/s + Multiplicador)
	local topBar = Instance.new("Frame")
	topBar.Name = "StatsPanel"
	topBar.AnchorPoint = Vector2.new(0.5, 0)
	topBar.Position = UDim2.fromScale(0.5, 0.02)
	topBar.Size = UDim2.fromScale(0.56, 0.085)
	topBar.BackgroundTransparency = 1
	topBar.Parent = screenGui

	local topConstraint = Instance.new("UISizeConstraint")
	topConstraint.MinSize = Vector2.new(300, 44)
	topConstraint.MaxSize = Vector2.new(660, 72)
	topConstraint.Parent = topBar

	local function makeStatPill(name: string, pos: UDim2, size: UDim2, topC: Color3, botC: Color3, txtC: Color3, initText: string): TextLabel
		local pill = Instance.new("Frame")
		pill.Name = name .. "Pill"
		pill.Position = pos
		pill.Size = size
		pill.BackgroundColor3 = Color3.new(1, 1, 1)
		pill.Parent = topBar
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 14)
		c.Parent = pill
		addGradient(pill, topC, botC)
		styleStroke(pill, Color3.fromRGB(18, 22, 36), 3)

		local lbl = Instance.new("TextLabel")
		lbl.Name = name
		lbl.Size = UDim2.fromScale(0.9, 0.82)
		lbl.Position = UDim2.fromScale(0.05, 0.09)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.FredokaOne
		lbl.TextScaled = true
		lbl.TextColor3 = txtC
		lbl.Text = initText
		lbl.Parent = pill
		styleTextStroke(lbl, Color3.fromRGB(16, 20, 32), 2.5)
		return lbl
	end

	cashLabel = makeStatPill(
		"CashLabel",
		UDim2.fromScale(0, 0),
		UDim2.fromScale(0.42, 1),
		Color3.fromRGB(52, 225, 125),
		Color3.fromRGB(24, 150, 75),
		Color3.new(1, 1, 1),
		"$0"
	)
	rateLabel = makeStatPill(
		"RateLabel",
		UDim2.fromScale(0.44, 0),
		UDim2.fromScale(0.34, 1),
		Color3.fromRGB(45, 185, 255),
		Color3.fromRGB(25, 115, 205),
		Color3.new(1, 1, 1),
		"+$0/s"
	)
	multLabel = makeStatPill(
		"MultLabel",
		UDim2.fromScale(0.8, 0),
		UDim2.fromScale(0.2, 1),
		Color3.fromRGB(195, 95, 255),
		Color3.fromRGB(125, 45, 195),
		Color3.fromRGB(255, 235, 130),
		"x1.0"
	)

	-- Columna izquierda: 3 botones llamativos (TIENDA, ÍNDICE, REBIRTH)
	local leftMenu = Instance.new("Frame")
	leftMenu.Name = "LeftMenu"
	leftMenu.AnchorPoint = Vector2.new(0, 0.5)
	leftMenu.Position = UDim2.fromScale(0.015, 0.48)
	leftMenu.Size = UDim2.fromScale(0.11, 0.36)
	leftMenu.BackgroundTransparency = 1
	leftMenu.Parent = screenGui

	local leftConstraint = Instance.new("UISizeConstraint")
	leftConstraint.MinSize = Vector2.new(84, 210)
	leftConstraint.MaxSize = Vector2.new(135, 310)
	leftConstraint.Parent = leftMenu

	local shopBtn = makeChunkyButton({
		Name = "ShopButton",
		Text = "TIENDA",
		Pos = UDim2.fromScale(0, 0),
		Size = UDim2.fromScale(1, 0.3),
		TopColor = Color3.fromRGB(255, 195, 55),
		BottomColor = Color3.fromRGB(225, 120, 20),
		Parent = leftMenu,
	})
	local indexBtn = makeChunkyButton({
		Name = "IndexButton",
		Text = "ÍNDICE",
		Pos = UDim2.fromScale(0, 0.34),
		Size = UDim2.fromScale(1, 0.3),
		TopColor = Color3.fromRGB(65, 205, 255),
		BottomColor = Color3.fromRGB(30, 125, 215),
		Parent = leftMenu,
	})
	local rebirthBtn = makeChunkyButton({
		Name = "RebirthButton",
		Text = "REBIRTH",
		Pos = UDim2.fromScale(0, 0.68),
		Size = UDim2.fromScale(1, 0.3),
		TopColor = Color3.fromRGB(205, 95, 255),
		BottomColor = Color3.fromRGB(130, 45, 200),
		Parent = leftMenu,
	})

	-- Barra inferior central (Anomalía en mano / Guía rápida + Botón Cobrar flotante)
	local bottomWrap = Instance.new("Frame")
	bottomWrap.Name = "CarryPanel"
	bottomWrap.AnchorPoint = Vector2.new(0.5, 1)
	bottomWrap.Position = UDim2.fromScale(0.5, 0.97)
	bottomWrap.Size = UDim2.fromScale(0.52, 0.12)
	bottomWrap.BackgroundColor3 = Color3.fromRGB(22, 32, 54)
	bottomWrap.BackgroundTransparency = 0.08
	bottomWrap.Parent = screenGui

	local bottomConstraint = Instance.new("UISizeConstraint")
	bottomConstraint.MinSize = Vector2.new(290, 64)
	bottomConstraint.MaxSize = Vector2.new(620, 96)
	bottomConstraint.Parent = bottomWrap

	local bCorner = Instance.new("UICorner")
	bCorner.CornerRadius = UDim.new(0, 16)
	bCorner.Parent = bottomWrap
	styleStroke(bottomWrap, Color3.fromRGB(70, 200, 255), 2.5)

	local carry = Instance.new("TextLabel")
	carry.Name = "CarryLabel"
	carry.Position = UDim2.fromScale(0.03, 0.08)
	carry.Size = UDim2.fromScale(0.62, 0.44)
	carry.BackgroundTransparency = 1
	carry.Font = Enum.Font.FredokaOne
	carry.TextXAlignment = Enum.TextXAlignment.Left
	carry.TextScaled = true
	carry.TextColor3 = Color3.fromRGB(240, 248, 255)
	carry.Text = "Manos vacías"
	carry.Parent = bottomWrap
	styleTextStroke(carry)
	carryLabel = carry

	local hint = Instance.new("TextLabel")
	hint.Name = "HintLabel"
	hint.Position = UDim2.fromScale(0.03, 0.54)
	hint.Size = UDim2.fromScale(0.62, 0.38)
	hint.BackgroundTransparency = 1
	hint.Font = Enum.Font.GothamBold
	hint.TextXAlignment = Enum.TextXAlignment.Left
	hint.TextScaled = true
	hint.TextColor3 = Color3.fromRGB(165, 220, 255)
	hint.Text = ""
	hint.Parent = bottomWrap
	hintLabel = hint

	local collectBtn = makeChunkyButton({
		Name = "CollectButton",
		Text = "COBRAR $0",
		Pos = UDim2.fromScale(0.67, 0.14),
		Size = UDim2.fromScale(0.3, 0.72),
		TopColor = Color3.fromRGB(70, 235, 130),
		BottomColor = Color3.fromRGB(30, 165, 80),
		Parent = bottomWrap,
	})
	collectButton = collectBtn
	local collectRemote = Remotes.Get("CollectCash")
	collectBtn.Activated:Connect(function()
		collectRemote:FireServer()
	end)

	-- Toast superior
	local toast = Instance.new("TextLabel")
	toast.Name = "ToastLabel"
	toast.AnchorPoint = Vector2.new(0.5, 0)
	toast.Position = UDim2.fromScale(0.5, 0.12)
	toast.Size = UDim2.fromScale(0.42, 0.06)
	toast.BackgroundColor3 = Color3.fromRGB(24, 36, 62)
	toast.BackgroundTransparency = 0.08
	toast.Font = Enum.Font.FredokaOne
	toast.TextScaled = true
	toast.TextColor3 = Color3.fromRGB(255, 235, 110)
	toast.Visible = false
	toast.Parent = screenGui
	local tCorner = Instance.new("UICorner")
	tCorner.CornerRadius = UDim.new(0, 12)
	tCorner.Parent = toast
	styleStroke(toast, Color3.fromRGB(255, 200, 60), 2)
	styleTextStroke(toast)
	toastLabel = toast

	-- Banner Alarma Fuga + Banner Tormenta
	local function makeTopBanner(name: string, posY: number, bgC: Color3, strokeC: Color3, txtC: Color3): (Frame, TextLabel)
		local f = Instance.new("Frame")
		f.Name = name
		f.AnchorPoint = Vector2.new(0.5, 0)
		f.Position = UDim2.fromScale(0.5, posY)
		f.Size = UDim2.fromScale(0.48, 0.062)
		f.BackgroundColor3 = bgC
		f.BackgroundTransparency = 0.08
		f.Visible = false
		f.Parent = screenGui
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 12)
		c.Parent = f
		styleStroke(f, strokeC, 2.5)
		local l = Instance.new("TextLabel")
		l.Size = UDim2.fromScale(0.94, 0.84)
		l.Position = UDim2.fromScale(0.03, 0.08)
		l.BackgroundTransparency = 1
		l.Font = Enum.Font.FredokaOne
		l.TextScaled = true
		l.TextColor3 = txtC
		l.Text = ""
		l.Parent = f
		styleTextStroke(l)
		return f, l
	end

	escapeBanner, escapeBannerLabel = makeTopBanner("EscapeBanner", 0.19, Color3.fromRGB(110, 20, 35), Color3.fromRGB(255, 80, 100), Color3.fromRGB(255, 230, 230))
	stormBanner, stormBannerLabel = makeTopBanner("StormBanner", 0.26, Color3.fromRGB(68, 24, 110), Color3.fromRGB(200, 95, 255), Color3.fromRGB(240, 210, 255))

	-- Modal 1: TIENDA
	local sPanel, sBody = createModalBase(screenGui, "ShopPanel", "TIENDA DEL LABORATORIO", Color3.fromRGB(255, 185, 45))
	shopPanel = sPanel
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "ItemsScroll"
	scroll.Size = UDim2.fromScale(1, 1)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	scroll.ScrollBarThickness = 6
	scroll.ZIndex = 12
	scroll.Parent = sBody

	local sLayout = Instance.new("UIListLayout")
	sLayout.Padding = UDim.new(0, 8)
	sLayout.SortOrder = Enum.SortOrder.LayoutOrder
	sLayout.Parent = scroll

	local requestPurchaseRemote = Remotes.Get("RequestPurchase")
	local orderIndex = 0

	local function addShopHeader(text: string)
		orderIndex += 1
		local h = Instance.new("TextLabel")
		h.LayoutOrder = orderIndex
		h.Size = UDim2.new(1, -8, 0, 28)
		h.BackgroundTransparency = 1
		h.Font = Enum.Font.FredokaOne
		h.TextXAlignment = Enum.TextXAlignment.Left
		h.TextScaled = true
		h.TextColor3 = Color3.fromRGB(255, 225, 115)
		h.Text = text
		h.ZIndex = 12
		h.Parent = scroll
		styleTextStroke(h)
	end

	local function addShopRow(item: MonetizationConfig.CatalogItem, badgeText: string?)
		orderIndex += 1
		local row = Instance.new("Frame")
		row.Name = "Item_" .. item.Key
		row.LayoutOrder = orderIndex
		row.Size = UDim2.new(1, -8, 0, 68)
		row.BackgroundColor3 = Color3.fromRGB(34, 48, 80)
		row.ZIndex = 12
		row.Parent = scroll
		local rc = Instance.new("UICorner")
		rc.CornerRadius = UDim.new(0, 12)
		rc.Parent = row
		styleStroke(row, Color3.fromRGB(65, 105, 165), 2)

		local titleText = if badgeText then ("[%s] %s"):format(badgeText, item.DisplayName) else item.DisplayName
		local nLbl = Instance.new("TextLabel")
		nLbl.Position = UDim2.fromScale(0.03, 0.08)
		nLbl.Size = UDim2.fromScale(0.64, 0.44)
		nLbl.BackgroundTransparency = 1
		nLbl.Font = Enum.Font.FredokaOne
		nLbl.TextXAlignment = Enum.TextXAlignment.Left
		nLbl.TextScaled = true
		nLbl.TextColor3 = Color3.new(1, 1, 1)
		nLbl.Text = titleText
		nLbl.ZIndex = 13
		nLbl.Parent = row
		styleTextStroke(nLbl)

		local dLbl = Instance.new("TextLabel")
		dLbl.Position = UDim2.fromScale(0.03, 0.54)
		dLbl.Size = UDim2.fromScale(0.64, 0.36)
		dLbl.BackgroundTransparency = 1
		dLbl.Font = Enum.Font.GothamBold
		dLbl.TextXAlignment = Enum.TextXAlignment.Left
		dLbl.TextScaled = true
		dLbl.TextColor3 = Color3.fromRGB(165, 220, 255)
		dLbl.Text = item.Description
		dLbl.ZIndex = 13
		dLbl.Parent = row

		local buyBtn = makeChunkyButton({
			Name = "BuyButton",
			Text = tostring(item.PriceRobux) .. " R$",
			Pos = UDim2.fromScale(0.7, 0.15),
			Size = UDim2.fromScale(0.27, 0.7),
			TopColor = if item.Kind == "GamePass" then Color3.fromRGB(65, 225, 130) else Color3.fromRGB(190, 95, 255),
			BottomColor = if item.Kind == "GamePass" then Color3.fromRGB(25, 155, 75) else Color3.fromRGB(125, 45, 195),
			Parent = row,
		})
		buyBtn.ZIndex = 13
		buyBtn.Activated:Connect(function()
			requestPurchaseRemote:FireServer(item.Kind, item.Key)
		end)
	end

	addShopHeader("Gamepasses Permanentes")
	for _, pass in ipairs(MonetizationConfig.GAMEPASSES) do
		local badge = if pass.Key == "AutoCollect" then "POPULAR" elseif pass.Key == "DoubleCapsules" then "x2 VALOR" else nil
		addShopRow(pass, badge)
	end
	addShopHeader("Eventos y Potenciadores")
	for _, product in ipairs(MonetizationConfig.DEV_PRODUCTS) do
		local badge = if product.Key == "QuantumStormGlobal" then "SERVIDOR" else nil
		addShopRow(product, badge)
	end

	-- Modal 2: ÍNDICE DE ANOMALÍAS (8 entradas)
	local iPanel, iBody = createModalBase(screenGui, "IndexPanel", "ÍNDICE DE ANOMALÍAS", Color3.fromRGB(60, 200, 255))
	indexPanel = iPanel
	local iSummary = Instance.new("TextLabel")
	iSummary.Size = UDim2.fromScale(1, 0.1)
	iSummary.BackgroundTransparency = 1
	iSummary.Font = Enum.Font.FredokaOne
	iSummary.TextScaled = true
	iSummary.TextColor3 = Color3.fromRGB(140, 255, 175)
	iSummary.Text = "Descubiertas: 0 / 8 (+0% Ingresos permanentes)"
	iSummary.ZIndex = 12
	iSummary.Parent = iBody
	styleTextStroke(iSummary)
	indexSummaryLabel = iSummary

	local gridWrap = Instance.new("Frame")
	gridWrap.Position = UDim2.fromScale(0, 0.13)
	gridWrap.Size = UDim2.fromScale(1, 0.87)
	gridWrap.BackgroundTransparency = 1
	gridWrap.ZIndex = 12
	gridWrap.Parent = iBody

	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromScale(0.48, 0.22)
	grid.CellPadding = UDim2.fromScale(0.03, 0.03)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = gridWrap

	for i, id in ipairs(AnomalyConfig.ANOMALY_ORDER) do
		local def = AnomalyConfig.ANOMALIES[id]
		local card = Instance.new("Frame")
		card.Name = "Card_" .. id
		card.LayoutOrder = i
		card.BackgroundColor3 = Color3.fromRGB(32, 44, 72)
		card.ZIndex = 12
		card.Parent = gridWrap
		local cc = Instance.new("UICorner")
		cc.CornerRadius = UDim.new(0, 12)
		cc.Parent = card
		styleStroke(card, Color3.fromRGB(55, 75, 115), 2)

		local dot = Instance.new("Frame")
		dot.Position = UDim2.fromScale(0.05, 0.2)
		dot.Size = UDim2.fromScale(0.18, 0.6)
		dot.BackgroundColor3 = Color3.fromRGB(45, 55, 75)
		dot.ZIndex = 13
		dot.Parent = card
		local dc = Instance.new("UICorner")
		dc.CornerRadius = UDim.new(1, 0)
		dc.Parent = dot

		local cTitle = Instance.new("TextLabel")
		cTitle.Position = UDim2.fromScale(0.27, 0.12)
		cTitle.Size = UDim2.fromScale(0.7, 0.44)
		cTitle.BackgroundTransparency = 1
		cTitle.Font = Enum.Font.FredokaOne
		cTitle.TextXAlignment = Enum.TextXAlignment.Left
		cTitle.TextScaled = true
		cTitle.TextColor3 = Color3.fromRGB(160, 175, 200)
		cTitle.Text = "???"
		cTitle.ZIndex = 13
		cTitle.Parent = card

		local cSub = Instance.new("TextLabel")
		cSub.Position = UDim2.fromScale(0.27, 0.56)
		cSub.Size = UDim2.fromScale(0.7, 0.34)
		cSub.BackgroundTransparency = 1
		cSub.Font = Enum.Font.GothamBold
		cSub.TextXAlignment = Enum.TextXAlignment.Left
		cSub.TextScaled = true
		cSub.TextColor3 = Color3.fromRGB(130, 150, 180)
		cSub.Text = def.Rarity
		cSub.ZIndex = 13
		cSub.Parent = card

		indexCards[id] = { Frame = card, Title = cTitle, Sub = cSub, Dot = dot }
	end

	-- Modal 3: REBIRTH
	local rPanel, rBody = createModalBase(screenGui, "RebirthPanel", "RENACER (REBIRTH)", Color3.fromRGB(195, 95, 255))
	rebirthPanel = rPanel
	local rInfo = Instance.new("TextLabel")
	rInfo.Position = UDim2.fromScale(0.04, 0.06)
	rInfo.Size = UDim2.fromScale(0.92, 0.36)
	rInfo.BackgroundTransparency = 1
	rInfo.Font = Enum.Font.FredokaOne
	rInfo.TextScaled = true
	rInfo.TextWrapped = true
	rInfo.TextColor3 = Color3.new(1, 1, 1)
	rInfo.Text = "Rebirth actual: 0 (x1)\nSiguiente Rebirth: x2 ingresos permanentes!"
	rInfo.ZIndex = 12
	rInfo.Parent = rBody
	styleTextStroke(rInfo)
	rebirthInfoLabel = rInfo

	local rTrack = Instance.new("Frame")
	rTrack.Position = UDim2.fromScale(0.06, 0.48)
	rTrack.Size = UDim2.fromScale(0.88, 0.14)
	rTrack.BackgroundColor3 = Color3.fromRGB(18, 24, 42)
	rTrack.ZIndex = 12
	rTrack.Parent = rBody
	local rtc = Instance.new("UICorner")
	rtc.CornerRadius = UDim.new(0, 12)
	rtc.Parent = rTrack
	styleStroke(rTrack, Color3.fromRGB(140, 80, 210), 2)

	local rFill = Instance.new("Frame")
	rFill.Size = UDim2.fromScale(0, 1)
	rFill.BackgroundColor3 = Color3.fromRGB(185, 85, 255)
	rFill.BorderSizePixel = 0
	rFill.ZIndex = 13
	rFill.Parent = rTrack
	local rfc = Instance.new("UICorner")
	rfc.CornerRadius = UDim.new(0, 12)
	rfc.Parent = rFill
	rebirthBarFill = rFill

	local rBarTxt = Instance.new("TextLabel")
	rBarTxt.Size = UDim2.fromScale(1, 1)
	rBarTxt.BackgroundTransparency = 1
	rBarTxt.Font = Enum.Font.FredokaOne
	rBarTxt.TextScaled = true
	rBarTxt.TextColor3 = Color3.new(1, 1, 1)
	rBarTxt.Text = "$0 / $15K"
	rBarTxt.ZIndex = 14
	rBarTxt.Parent = rTrack
	styleTextStroke(rBarTxt)
	rebirthBarText = rBarTxt

	local rActionBtn = makeChunkyButton({
		Name = "DoRebirthButton",
		Text = "¡RENACER AHORA!",
		Pos = UDim2.fromScale(0.2, 0.72),
		Size = UDim2.fromScale(0.6, 0.2),
		TopColor = Color3.fromRGB(205, 95, 255),
		BottomColor = Color3.fromRGB(130, 45, 200),
		Parent = rBody,
	})
	rActionBtn.ZIndex = 12
	rebirthActionBtn = rActionBtn
	local triggerRebirthRemote = Remotes.Get("TriggerRebirth")
	rActionBtn.Activated:Connect(function()
		triggerRebirthRemote:FireServer()
	end)

	shopBtn.Activated:Connect(function()
		openModal(shopPanel)
	end)
	indexBtn.Activated:Connect(function()
		openModal(indexPanel)
	end)
	rebirthBtn.Activated:Connect(function()
		openModal(rebirthPanel)
	end)

	-- Modal Minijuego de Captura (Fuga)
	local mgPanel = Instance.new("Frame")
	mgPanel.Name = "MinigamePanel"
	mgPanel.AnchorPoint = Vector2.new(0.5, 0.5)
	mgPanel.Position = UDim2.fromScale(0.5, 0.58)
	mgPanel.Size = UDim2.fromScale(0.46, 0.23)
	mgPanel.BackgroundColor3 = Color3.fromRGB(24, 34, 58)
	mgPanel.Visible = false
	mgPanel.ZIndex = 15
	mgPanel.Parent = screenGui
	minigamePanel = mgPanel
	local mgC = Instance.new("UICorner")
	mgC.CornerRadius = UDim.new(0, 16)
	mgC.Parent = mgPanel
	styleStroke(mgPanel, Color3.fromRGB(255, 190, 50), 3)

	local mgTitle = Instance.new("TextLabel")
	mgTitle.Position = UDim2.fromScale(0.05, 0.08)
	mgTitle.Size = UDim2.fromScale(0.78, 0.22)
	mgTitle.BackgroundTransparency = 1
	mgTitle.Font = Enum.Font.FredokaOne
	mgTitle.TextScaled = true
	mgTitle.TextXAlignment = Enum.TextXAlignment.Left
	mgTitle.TextColor3 = Color3.fromRGB(255, 230, 120)
	mgTitle.Text = "¡Captura la anomalía!"
	mgTitle.ZIndex = 16
	mgTitle.Parent = mgPanel
	styleTextStroke(mgTitle)
	minigameTitle = mgTitle

	local mgClose = makeChunkyButton({
		Name = "CloseButton",
		Text = "X",
		Pos = UDim2.fromScale(0.86, 0.08),
		Size = UDim2.fromScale(0.1, 0.22),
		TopColor = Color3.fromRGB(240, 80, 90),
		BottomColor = Color3.fromRGB(165, 35, 45),
		Parent = mgPanel,
	})
	mgClose.ZIndex = 16

	local barTrack = Instance.new("Frame")
	barTrack.Position = UDim2.fromScale(0.06, 0.38)
	barTrack.Size = UDim2.fromScale(0.88, 0.2)
	barTrack.BackgroundColor3 = Color3.fromRGB(16, 22, 38)
	barTrack.ZIndex = 16
	barTrack.Parent = mgPanel
	local btc = Instance.new("UICorner")
	btc.CornerRadius = UDim.new(0, 10)
	btc.Parent = barTrack

	local sweet = Instance.new("Frame")
	sweet.Position = UDim2.fromScale(0.36, 0)
	sweet.Size = UDim2.fromScale(0.28, 1)
	sweet.BackgroundColor3 = Color3.fromRGB(60, 230, 130)
	sweet.ZIndex = 17
	sweet.Parent = barTrack
	local swc = Instance.new("UICorner")
	swc.CornerRadius = UDim.new(0, 10)
	swc.Parent = sweet
	minigameSweetSpot = sweet

	local cursor = Instance.new("Frame")
	cursor.AnchorPoint = Vector2.new(0.5, 0.5)
	cursor.Position = UDim2.fromScale(0.5, 0.5)
	cursor.Size = UDim2.fromScale(0.04, 1.25)
	cursor.BackgroundColor3 = Color3.new(1, 1, 1)
	cursor.ZIndex = 18
	cursor.Parent = barTrack
	minigameCursor = cursor

	local catchBtn = makeChunkyButton({
		Name = "CatchButton",
		Text = "¡ATRAPAR!",
		Pos = UDim2.fromScale(0.16, 0.66),
		Size = UDim2.fromScale(0.68, 0.26),
		TopColor = Color3.fromRGB(255, 200, 55),
		BottomColor = Color3.fromRGB(225, 130, 20),
		Parent = mgPanel,
	})
	catchBtn.ZIndex = 16
	minigameCatchBtn = catchBtn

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
	mgClose.Activated:Connect(closeMinigame)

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

local function refreshIndexAndRebirth(payload: { [string]: any })
	if typeof(payload.Discovered) == "table" then
		local count = 0
		for _, id in ipairs(AnomalyConfig.ANOMALY_ORDER) do
			local def = AnomalyConfig.ANOMALIES[id]
			local seen = payload.Discovered[id] == true
			if seen then
				count += 1
			end
			local card = indexCards[id]
			if card then
				if seen then
					card.Dot.BackgroundColor3 = def.Color
					card.Title.Text = def.DisplayName
					card.Title.TextColor3 = def.Color
					card.Sub.Text = ("%s · $%d/s"):format(def.Rarity, def.BaseCashPerSec)
					card.Sub.TextColor3 = Color3.fromRGB(165, 235, 190)
				else
					card.Dot.BackgroundColor3 = Color3.fromRGB(45, 55, 75)
					card.Title.Text = "???"
					card.Title.TextColor3 = Color3.fromRGB(150, 165, 190)
					card.Sub.Text = def.Rarity
					card.Sub.TextColor3 = Color3.fromRGB(120, 135, 165)
				end
			end
		end
		if indexSummaryLabel then
			local bonusPct = math.floor(count * AnomalyConfig.DISCOVERY_BONUS_PER_ENTRY * 100)
			indexSummaryLabel.Text = ("Descubiertas: %d / %d (+%d%% Ingresos permanentes)"):format(
				count,
				#AnomalyConfig.ANOMALY_ORDER,
				bonusPct
			)
		end
	end

	local rebirths = if typeof(payload.Rebirths) == "number" then payload.Rebirths else lastState.Rebirths
	local cash = if typeof(payload.Cash) == "number" then payload.Cash else lastState.Cash
	local cost = AnomalyConfig.GetRebirthCost(rebirths)
	if rebirthInfoLabel then
		rebirthInfoLabel.Text = ("Rebirths actuales: %d (x%d base)\nSiguiente Rebirth: x%d permanente · Conservas Índice y Pases"):format(
			rebirths,
			rebirths + 1,
			rebirths + 2
		)
	end
	if rebirthBarFill and rebirthBarText then
		local ratio = math.clamp(cash / math.max(1, cost), 0, 1)
		rebirthBarFill.Size = UDim2.fromScale(ratio, 1)
		rebirthBarText.Text = ("$%s / $%s"):format(formatNumber(cash), formatNumber(cost))
	end
	if rebirthActionBtn then
		rebirthActionBtn.Text = if cash >= cost then "¡RENACER AHORA!" else ("Faltan $%s"):format(formatNumber(cost - cash))
	end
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
		GuideController.UpdateState(payload)

		if typeof(payload.Cash) == "number" then
			lastState.Cash = payload.Cash
			if cashLabel then
				cashLabel.Text = "$" .. formatNumber(payload.Cash)
			end
		end
		if typeof(payload.PendingCash) == "number" then
			lastState.PendingCash = payload.PendingCash
			if collectButton then
				collectButton.Text = if payload.PendingCash > 0
					then "COBRAR $" .. formatNumber(payload.PendingCash)
					else "COBRAR $0"
			end
		end
		if typeof(payload.UnlockedCapsules) == "number" then
			lastState.UnlockedCapsules = payload.UnlockedCapsules
		end
		if typeof(payload.Rebirths) == "number" then
			lastState.Rebirths = payload.Rebirths
		end
		if typeof(payload.ProgressionMult) == "number" then
			lastState.ProgressionMult = payload.ProgressionMult
		end

		if rateLabel and typeof(payload.CashPerSec) == "number" then
			rateLabel.Text = ("+$%s/s"):format(formatNumber(payload.CashPerSec))
		end
		if multLabel then
			local mult = lastState.ProgressionMult
			if typeof(payload.CashBoostLeft) == "number" and payload.CashBoostLeft > 0 then
				mult *= 2
			end
			multLabel.Text = ("x%.1f"):format(mult)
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
				carryLabel.TextColor3 = Color3.fromRGB(115, 255, 185)
			end
		else
			currentCarrying = false
			if carryLabel then
				carryLabel.Text = "Manos vacías"
				carryLabel.TextColor3 = Color3.fromRGB(240, 248, 255)
			end
		end

		applyInputStyle(currentCarrying)
		refreshIndexAndRebirth(payload)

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
			AudioController.Play("Alarm", 0.45)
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
			showToast(("%s atrapó la fuga: %s"):format(tostring(payload.WinnerName or "Alguien"), tostring(payload.DisplayName or "Anomalía")))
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

	local stormRemote = Remotes.Get("ServerEventState")
	stormRemote.OnClientEvent:Connect(function(payload: any)
		if typeof(payload) ~= "table" then
			return
		end
		if payload.Active == true then
			stormToken += 1
			local myToken = stormToken
			local duration = if typeof(payload.Duration) == "number" then payload.Duration else 300
			local endsAt = os.clock() + duration
			local activator = tostring(payload.Activator or "Alguien")
			if stormBanner and stormBannerLabel then
				stormBanner.Visible = true
				task.spawn(function()
					while stormToken == myToken and stormBanner and stormBanner.Visible do
						local left = math.max(0, math.ceil(endsAt - os.clock()))
						local mins = math.floor(left / 60)
						local secs = left % 60
						stormBannerLabel.Text = ("TORMENTA CUÁNTICA (por %s) — %02d:%02d"):format(activator, mins, secs)
						if left <= 0 then
							stormBanner.Visible = false
							break
						end
						task.wait(0.5)
					end
				end)
			end
		else
			stormToken += 1
			if stormBanner then
				stormBanner.Visible = false
			end
		end
	end)
end

return HudController
