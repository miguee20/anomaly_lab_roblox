--!strict
-- Catálogo único de Gamepasses, Developer Products y modificadores de monetización.

export type CatalogItem = {
	Key: string,
	Kind: "GamePass" | "DevProduct",
	Id: number,
	PriceRobux: number,
	DisplayName: string,
	Description: string,
}

local MonetizationConfig = {}

MonetizationConfig.QUANTUM_STORM_DURATION = 300
MonetizationConfig.CASH_BOOST_DURATION = 900
MonetizationConfig.SHIELD_RISK_REDUCTION = 0.35
MonetizationConfig.STORM_RISK_REDUCTION = 0.25

MonetizationConfig.GAMEPASSES = {
	{
		Key = "MutationRadar",
		Kind = "GamePass",
		Id = 0,
		PriceRobux = 99,
		DisplayName = "Radar de Mutaciones",
		Description = "Resalta rarezas en el cráter",
	},
	{
		Key = "AutoCollect",
		Kind = "GamePass",
		Id = 0,
		PriceRobux = 149,
		DisplayName = "Auto-Cobro",
		Description = "Cobra tus ingresos automáticamente cada 2s",
	},
	{
		Key = "DoubleCapsules",
		Kind = "GamePass",
		Id = 0,
		PriceRobux = 249,
		DisplayName = "Doble Eficiencia",
		Description = "x2 ingresos en todas tus cápsulas",
	},
	{
		Key = "StabilizerShield",
		Kind = "GamePass",
		Id = 0,
		PriceRobux = 299,
		DisplayName = "Escudo Estabilizador",
		Description = "-35% riesgo de ruptura al sobrecargar",
	},
}

MonetizationConfig.DEV_PRODUCTS = {
	{
		Key = "EmergencyStabilize",
		Kind = "DevProduct",
		Id = 0,
		PriceRobux = 39,
		DisplayName = "Estabilizador de Emergencia",
		Description = "+1 carga de sobrecarga 100% segura",
	},
	{
		Key = "InstantCashBoost",
		Kind = "DevProduct",
		Id = 0,
		PriceRobux = 79,
		DisplayName = "Boost x2 Ingresos (15m)",
		Description = "Duplica tus ingresos por 15 minutos",
	},
	{
		Key = "QuantumStormGlobal",
		Kind = "DevProduct",
		Id = 0,
		PriceRobux = 149,
		DisplayName = "Tormenta Cuántica Global",
		Description = "x3 anomalías raras y -25% ruptura para TODOS (5m)",
	},
}

local passByKey: { [string]: CatalogItem } = {}
for _, item in ipairs(MonetizationConfig.GAMEPASSES) do
	passByKey[item.Key] = item
end

local productByKey: { [string]: CatalogItem } = {}
local productById: { [number]: CatalogItem } = {}
for _, item in ipairs(MonetizationConfig.DEV_PRODUCTS) do
	productByKey[item.Key] = item
	if item.Id > 0 then
		productById[item.Id] = item
	end
end

function MonetizationConfig.GetGamepass(key: string?): CatalogItem?
	if typeof(key) ~= "string" then
		return nil
	end
	return passByKey[key]
end

function MonetizationConfig.GetDevProduct(key: string?): CatalogItem?
	if typeof(key) ~= "string" then
		return nil
	end
	return productByKey[key]
end

function MonetizationConfig.GetDevProductById(productId: number?): CatalogItem?
	if typeof(productId) ~= "number" or productId <= 0 then
		return nil
	end
	return productById[productId]
end

return MonetizationConfig
