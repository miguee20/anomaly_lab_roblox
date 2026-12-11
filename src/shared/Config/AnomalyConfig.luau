--!strict
-- Fuente única de verdad para anomalías, mutaciones, cápsulas, mejoras, rebirths y audio.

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
		Weight = 36,
		BaseCashPerSec = 5,
		Color = Color3.fromRGB(70, 225, 255),
		Size = 2.1,
	},
	AquaPulse = {
		Id = "AquaPulse",
		DisplayName = "Pulso Acua",
		Rarity = "Común",
		Weight = 24,
		BaseCashPerSec = 10,
		Color = Color3.fromRGB(90, 165, 255),
		Size = 2.25,
	},
	NebulaOrb = {
		Id = "NebulaOrb",
		DisplayName = "Orbe Nebulosa",
		Rarity = "Poco Común",
		Weight = 16,
		BaseCashPerSec = 22,
		Color = Color3.fromRGB(95, 255, 145),
		Size = 2.45,
	},
	VoltCrystal = {
		Id = "VoltCrystal",
		DisplayName = "Cristal Volt",
		Rarity = "Poco Común",
		Weight = 10,
		BaseCashPerSec = 40,
		Color = Color3.fromRGB(255, 230, 65),
		Size = 2.6,
	},
	SolarShard = {
		Id = "SolarShard",
		DisplayName = "Fragmento Solar",
		Rarity = "Rara",
		Weight = 7,
		BaseCashPerSec = 90,
		Color = Color3.fromRGB(255, 145, 50),
		Size = 2.8,
	},
	FrostNova = {
		Id = "FrostNova",
		DisplayName = "Nova Glacial",
		Rarity = "Rara",
		Weight = 4,
		BaseCashPerSec = 160,
		Color = Color3.fromRGB(205, 245, 255),
		Size = 2.95,
	},
	VoidPrism = {
		Id = "VoidPrism",
		DisplayName = "Prisma del Vacío",
		Rarity = "Épica",
		Weight = 2,
		BaseCashPerSec = 380,
		Color = Color3.fromRGB(185, 85, 255),
		Size = 3.15,
	},
	ChronoRelic = {
		Id = "ChronoRelic",
		DisplayName = "Reliquia Crono",
		Rarity = "Mítica",
		Weight = 1,
		BaseCashPerSec = 1100,
		Color = Color3.fromRGB(255, 75, 145),
		Size = 3.4,
	},
}

AnomalyConfig.ANOMALY_ORDER = {
	"SparkCore",
	"AquaPulse",
	"NebulaOrb",
	"VoltCrystal",
	"SolarShard",
	"FrostNova",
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
		Color = Color3.fromRGB(0, 210, 255),
	},
	Glitch = {
		Id = "Glitch",
		DisplayName = "Glitch",
		Multiplier = 4,
		Color = Color3.fromRGB(120, 255, 95),
	},
	Abyss = {
		Id = "Abyss",
		DisplayName = "Abismo",
		Multiplier = 8,
		Color = Color3.fromRGB(185, 75, 255),
	},
	Golden = {
		Id = "Golden",
		DisplayName = "Dorado",
		Multiplier = 15,
		Color = Color3.fromRGB(255, 215, 45),
	},
}

AnomalyConfig.CAPSULES = {
	MaxCount = 6,
	InitialUnlocked = 1,
	InitialCount = 6,
	UnlockCosts = { 0, 30, 150, 600, 2500, 10000 },
	MaxCarry = 1,
	MaxInteractDistance = 16,
	IncomeTickSeconds = 1,
	OfflineCapSeconds = 14400,
	OfflineRate = 0.5,
}

AnomalyConfig.UPGRADES = {
	Stability = {
		MaxLevel = 10,
		BaseCost = 45,
		CostScale = 2.0,
		RiskReductionPerLevel = 0.05,
	},
	Speed = {
		MaxLevel = 5,
		BaseCost = 60,
		CostScale = 2.2,
		BaseWalkSpeed = 18,
		BonusPerLevel = 2.5,
	},
}

AnomalyConfig.REBIRTH = {
	BaseCost = 15000,
	CostScale = 2.5,
	MultiplierBonusPerRebirth = 1.0,
}

AnomalyConfig.DISCOVERY_BONUS_PER_ENTRY = 0.05

AnomalyConfig.CRATER = {
	MaxActiveNodes = 12,
	SpawnIntervalSeconds = 2.0,
	NodeLifetimeSeconds = 45,
	Radius = 24,
}

AnomalyConfig.STATIONS = {
	Count = 4,
	DistanceFromCenter = 58,
	Colors = {
		Color3.fromRGB(45, 175, 255),
		Color3.fromRGB(55, 225, 130),
		Color3.fromRGB(255, 155, 45),
		Color3.fromRGB(255, 85, 175),
	},
}

AnomalyConfig.OVERLOAD = {
	Sequence = { "Stable", "Plasma", "Glitch", "Abyss", "Golden" },
	Steps = {
		Plasma = { CostMultiplier = 12, BreakChance = 0.22 },
		Glitch = { CostMultiplier = 35, BreakChance = 0.35 },
		Abyss = { CostMultiplier = 90, BreakChance = 0.48 },
		Golden = { CostMultiplier = 220, BreakChance = 0.62 },
	},
	CooldownSeconds = 0.8,
	RepairSeconds = 6,
}

AnomalyConfig.ESCAPE = {
	DurationSeconds = 20,
	MaxCatchDistance = 34,
	RoamRadius = 40,
	BounceInterval = 1.6,
	FullHandsBonusSeconds = 12,
}

AnomalyConfig.AUDIO_IDS = {
	Coin = "rbxassetid://135483737426662",
	PowerUp = "rbxassetid://3406813517",
	GlassBreak = "rbxassetid://128763165071133",
	Alarm = "rbxassetid://3165700530",
	UiClick = "rbxassetid://116080744084010",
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

function AnomalyConfig.GetNextMutation(currentMutationId: string?): MutationDef?
	local current = AnomalyConfig.GetMutation(currentMutationId).Id
	local seq = AnomalyConfig.OVERLOAD.Sequence
	for i, mutId in ipairs(seq) do
		if mutId == current then
			local nextId = seq[i + 1]
			if nextId then
				return AnomalyConfig.MUTATIONS[nextId]
			end
			return nil
		end
	end
	return nil
end

function AnomalyConfig.GetOverloadStep(nextMutationId: string): { CostMultiplier: number, BreakChance: number }?
	return AnomalyConfig.OVERLOAD.Steps[nextMutationId]
end

function AnomalyConfig.GetOverloadCost(anomalyId: string?, nextMutationId: string): number
	local anomaly = AnomalyConfig.GetAnomaly(anomalyId)
	local step = AnomalyConfig.GetOverloadStep(nextMutationId)
	if not anomaly or not step then
		return 0
	end
	return math.floor(anomaly.BaseCashPerSec * step.CostMultiplier)
end

function AnomalyConfig.GetCapsuleUnlockCost(capsuleIndex: number): number
	return AnomalyConfig.CAPSULES.UnlockCosts[capsuleIndex] or 9999999
end

function AnomalyConfig.GetUpgradeCost(upgradeKey: string, currentLevel: number): number?
	local cfg = AnomalyConfig.UPGRADES[upgradeKey]
	if not cfg or currentLevel >= cfg.MaxLevel then
		return nil
	end
	return math.floor(cfg.BaseCost * (cfg.CostScale ^ currentLevel))
end

function AnomalyConfig.GetRebirthCost(currentRebirths: number): number
	return math.floor(AnomalyConfig.REBIRTH.BaseCost * (AnomalyConfig.REBIRTH.CostScale ^ math.max(0, currentRebirths)))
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
