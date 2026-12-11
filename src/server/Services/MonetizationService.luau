--!strict
-- Gestiona Gamepasses, Developer Products (ProcessReceipt), Auto-Cobro y Tormenta Cuántica Global.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MonetizationConfig = require(Shared.Config.MonetizationConfig)
local Remotes = require(Shared.Net.Remotes)

local DataService = require(script.Parent.DataService)

local PURCHASE_COOLDOWN = 0.5
local AUTO_COLLECT_INTERVAL = 2

local MonetizationService = {}

local ownedPasses: { [number]: { [string]: boolean } } = {}
local processedReceipts: { [string]: boolean } = {}
local lastPurchaseTick: { [number]: number } = {}
local stormEndsAt = 0
local stormActivator = ""
local stormToken = 0
local serverEventStateRemote: RemoteEvent? = nil

local function grantDevProductEffect(player: Player, productKey: string): boolean
	if productKey == "EmergencyStabilize" then
		DataService.AddStabilizeCharge(player, 1)
		DataService.SyncPlayer(player, "+1 Estabilizador de Emergencia (sobrecarga 100% segura)")
		return true
	elseif productKey == "InstantCashBoost" then
		DataService.ExtendCashBoost(player, MonetizationConfig.CASH_BOOST_DURATION)
		DataService.SyncPlayer(player, "¡Boost x2 Ingresos activado por 15 minutos!")
		return true
	elseif productKey == "QuantumStormGlobal" then
		MonetizationService.ActivateQuantumStorm(player.DisplayName)
		DataService.SyncPlayer(player, "¡Invocaste una Tormenta Cuántica Global!")
		return true
	end
	return false
end

function MonetizationService.IsQuantumStormActive(): boolean
	return os.time() < stormEndsAt
end

function MonetizationService.ActivateQuantumStorm(activatorName: string)
	local now = os.time()
	local base = math.max(now, stormEndsAt)
	stormEndsAt = base + MonetizationConfig.QUANTUM_STORM_DURATION
	stormActivator = activatorName
	stormToken += 1
	local myToken = stormToken
	local durationLeft = math.max(1, stormEndsAt - now)

	if serverEventStateRemote then
		serverEventStateRemote:FireAllClients({
			Active = true,
			Activator = stormActivator,
			Duration = durationLeft,
		})
	end

	task.delay(durationLeft, function()
		if stormToken ~= myToken then
			return
		end
		stormEndsAt = 0
		stormActivator = ""
		if serverEventStateRemote then
			serverEventStateRemote:FireAllClients({
				Active = false,
			})
		end
	end)
end

function MonetizationService.LoadPlayer(player: Player)
	local passes: { [string]: boolean } = {}
	for _, pass in ipairs(MonetizationConfig.GAMEPASSES) do
		if pass.Id > 0 then
			local ok, owns = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, pass.Id)
			end)
			if ok and owns then
				passes[pass.Key] = true
			end
		end
	end
	ownedPasses[player.UserId] = passes

	if MonetizationService.IsQuantumStormActive() and serverEventStateRemote then
		serverEventStateRemote:FireClient(player, {
			Active = true,
			Activator = stormActivator,
			Duration = math.max(1, stormEndsAt - os.time()),
		})
	end
end

function MonetizationService.UnloadPlayer(player: Player)
	ownedPasses[player.UserId] = nil
	lastPurchaseTick[player.UserId] = nil
end

function MonetizationService.HasPass(player: Player, passKey: string): boolean
	local passes = ownedPasses[player.UserId]
	return if passes then passes[passKey] == true else false
end

function MonetizationService.GetIncomeMultiplier(player: Player): number
	local mult = 1
	if MonetizationService.HasPass(player, "DoubleCapsules") then
		mult *= 2
	end
	if DataService.HasActiveCashBoost(player) then
		mult *= 2
	end
	return mult
end

function MonetizationService.GetBreakChanceModifier(player: Player): number
	local mod = 1
	if MonetizationService.HasPass(player, "StabilizerShield") then
		mod -= MonetizationConfig.SHIELD_RISK_REDUCTION
	end
	if MonetizationService.IsQuantumStormActive() then
		mod -= MonetizationConfig.STORM_RISK_REDUCTION
	end
	return math.max(0.2, mod)
end

function MonetizationService.Init()
	serverEventStateRemote = Remotes.Get("ServerEventState")
	local requestPurchaseRemote = Remotes.Get("RequestPurchase")

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, gamePassId: number, wasPurchased: boolean)
		if not wasPurchased or not player.Parent then
			return
		end
		for _, pass in ipairs(MonetizationConfig.GAMEPASSES) do
			if pass.Id > 0 and pass.Id == gamePassId then
				if not ownedPasses[player.UserId] then
					ownedPasses[player.UserId] = {}
				end
				ownedPasses[player.UserId][pass.Key] = true
				DataService.SyncPlayer(player, ("¡Gamepass desbloqueado: %s!"):format(pass.DisplayName))
				break
			end
		end
	end)

	MarketplaceService.ProcessReceipt = function(receiptInfo: {
		PurchaseId: string,
		PlayerId: number,
		ProductId: number,
	}): Enum.ProductPurchaseDecision
		if processedReceipts[receiptInfo.PurchaseId] then
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end

		local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
		if not player or not DataService.IsLoaded(player) then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end

		local product = MonetizationConfig.GetDevProductById(receiptInfo.ProductId)
		if not product then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end

		if grantDevProductEffect(player, product.Key) then
			processedReceipts[receiptInfo.PurchaseId] = true
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end

		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	requestPurchaseRemote.OnServerEvent:Connect(function(player: Player, kind: any, key: any)
		if typeof(kind) ~= "string" or typeof(key) ~= "string" or #key > 48 then
			return
		end
		if not DataService.IsLoaded(player) then
			return
		end
		local nowClock = os.clock()
		if (nowClock - (lastPurchaseTick[player.UserId] or 0)) < PURCHASE_COOLDOWN then
			return
		end
		lastPurchaseTick[player.UserId] = nowClock

		if kind == "GamePass" then
			local pass = MonetizationConfig.GetGamepass(key)
			if not pass then
				return
			end
			if MonetizationService.HasPass(player, pass.Key) then
				DataService.SyncPlayer(player, "Ya posees este Gamepass.")
				return
			end
			if pass.Id <= 0 then
				DataService.SyncPlayer(player, "Producto en modo prueba (ID pendiente en Creator Dashboard)")
				return
			end
			MarketplaceService:PromptGamePassPurchase(player, pass.Id)
		elseif kind == "DevProduct" then
			local product = MonetizationConfig.GetDevProduct(key)
			if not product then
				return
			end
			if product.Id <= 0 then
				DataService.SyncPlayer(player, "Producto en modo prueba (ID pendiente en Creator Dashboard)")
				return
			end
			MarketplaceService:PromptProductPurchase(player, product.Id)
		end
	end)

	-- Auto-Cobro cada 2 segundos para jugadores con AutoCollect
	task.spawn(function()
		while true do
			task.wait(AUTO_COLLECT_INTERVAL)
			for _, player in ipairs(Players:GetPlayers()) do
				if DataService.IsLoaded(player) and MonetizationService.HasPass(player, "AutoCollect") then
					local gained = DataService.CollectPendingCash(player)
					if gained > 0 then
						DataService.SyncPlayer(player)
					end
				end
			end
		end
	end)
end

return MonetizationService
