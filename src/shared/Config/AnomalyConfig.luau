--!strict
-- Fuente única de verdad para anomalías, mutaciones, cápsulas y mapa de Anomaly Lab.

export type AnomalyDef = {
	Id: string,
	DisplayName: string,
	Rarity: string,
	Weight: number,
	BaseCashPerSec: number,
	Color: Color3,
	Size: number,
}

export type MutationDef = {
	Id: string,
	DisplayName: string,
	Multiplier: number,
	Color: Color3,
}

local AnomalyConfig = {}

AnomalyConfig.ANOMALIES = {
	SparkCore = {
		Id = "SparkCore",
		DisplayName = "Núcleo Chispa",
		Rarity = "Común",
		Weight = 55,
		BaseCashPerSec = 5,
		Color = Color3.fromRGB(80, 220, 255),
		Size = 2.2,
	},
	NebulaOrb = {
		Id = "NebulaOrb",
		DisplayName = "Orbe Nebulosa",
		Rarity = "Poco Común",
		Weight = 25,
		BaseCashPerSec = 15,
		Color = Color3.fromRGB(110, 255, 140),
		Size = 2.5,
	},
	SolarShard = {
		Id = "SolarShard",
		DisplayName = "Fragmento Solar",
		Rarity = "Rara",
		Weight = 13,
		BaseCashPerSec = 45,
		Color = Color3.fromRGB(255, 190, 60),
		Size = 2.8,
	},
	VoidPrism = {
		Id = "VoidPrism",
		DisplayName = "Prisma del Vacío",
		Rarity = "Épica",
		Weight = 5,
		BaseCashPerSec = 140,
		Color = Color3.fromRGB(185, 85, 255),
		Size = 3.1,
	},
	ChronoRelic = {
		Id = "ChronoRelic",
		DisplayName = "Reliquia Crono",
		Rarity = "Mítica",
		Weight = 2,
		BaseCashPerSec = 450,
		Color = Color3.fromRGB(255, 70, 125),
		Size = 3.4,
	},
}

AnomalyConfig.ANOMALY_ORDER = {
	"SparkCore",
	"NebulaOrb",
	"SolarShard",
	"VoidPrism",
	"ChronoRelic",
}

AnomalyConfig.MUTATIONS = {
	Stable = {
		Id = "Stable",
		DisplayName = "Estable",
		Multiplier = 1,
		Color = Color3.fromRGB(210, 240, 255),
	},
	Plasma = {
		Id = "Plasma",
		DisplayName = "Plasma",
		Multiplier = 2,
		Color = Color3.fromRGB(0, 200, 255),
	},
	Glitch = {
		Id = "Glitch",
		DisplayName = "Glitch",
		Multiplier = 4,
		Color = Color3.fromRGB(140, 255, 90),
	},
	Abyss = {
		Id = "Abyss",
		DisplayName = "Abismo",
		Multiplier = 8,
		Color = Color3.fromRGB(175, 65, 255),
	},
	Golden = {
		Id = "Golden",
		DisplayName = "Dorado",
		Multiplier = 15,
		Color = Color3.fromRGB(255, 215, 45),
	},
}

AnomalyConfig.CAPSULES = {
	InitialCount = 4,
	MaxCarry = 1,
	MaxInteractDistance = 16,
	IncomeTickSeconds = 1,
	OfflineCapSeconds = 14400,
	OfflineRate = 0.5,
}

AnomalyConfig.CRATER = {
	MaxActiveNodes = 10,
	SpawnIntervalSeconds = 2.5,
	NodeLifetimeSeconds = 45,
	Radius = 24,
}

AnomalyConfig.STATIONS = {
	Count = 4,
	DistanceFromCenter = 54,
}

function AnomalyConfig.GetAnomaly(anomalyId: string?): AnomalyDef?
	if typeof(anomalyId) ~= "string" then
		return nil
	end
	return AnomalyConfig.ANOMALIES[anomalyId]
end

function AnomalyConfig.GetMutation(mutationId: string?): MutationDef
	if typeof(mutationId) == "string" and AnomalyConfig.MUTATIONS[mutationId] ~= nil then
		return AnomalyConfig.MUTATIONS[mutationId]
	end
	return AnomalyConfig.MUTATIONS.Stable
end

function AnomalyConfig.ComputeCashPerSec(anomalyId: string?, mutationId: string?): number
	local anomaly = AnomalyConfig.GetAnomaly(anomalyId)
	if not anomaly then
		return 0
	end
	local mutation = AnomalyConfig.GetMutation(mutationId)
	return math.floor(anomaly.BaseCashPerSec * mutation.Multiplier)
end

function AnomalyConfig.RollAnomaly(rng: Random?): AnomalyDef
	local generator = rng or Random.new()
	local totalWeight = 0
	for _, id in ipairs(AnomalyConfig.ANOMALY_ORDER) do
		totalWeight += AnomalyConfig.ANOMALIES[id].Weight
	end

	local roll = generator:NextNumber(0, totalWeight)
	local acc = 0
	for _, id in ipairs(AnomalyConfig.ANOMALY_ORDER) do
		local def = AnomalyConfig.ANOMALIES[id]
		acc += def.Weight
		if roll <= acc then
			return def
		end
	end
	return AnomalyConfig.ANOMALIES.SparkCore
end

return AnomalyConfig
