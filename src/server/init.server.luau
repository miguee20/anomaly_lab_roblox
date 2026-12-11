--!strict
-- Punto de arranque del servidor para Anomaly Lab.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Net.Remotes)

local Services = (script:FindFirstChild("Services") or script.Parent:WaitForChild("Services")) :: Folder
local DataService = require(Services.DataService)
local LabMapService = require(Services.LabMapService)
local MonetizationService = require(Services.MonetizationService)
local AnomalySpawnService = require(Services.AnomalySpawnService)
local EscapeService = require(Services.EscapeService)
local CapsuleService = require(Services.CapsuleService)

Remotes.InitServer()
LabMapService.Init()
DataService.Init()
MonetizationService.Init()
AnomalySpawnService.Init()
EscapeService.Init()
CapsuleService.Init()

local initializedPlayers: { [number]: boolean } = {}

local function setupCharacter(player: Player, stationIndex: number?)
	local char = player.Character
	if not char then
		return
	end
	task.defer(function()
		if not player.Parent or not char.Parent then
			return
		end
		CapsuleService.ApplySpeedUpgrade(player)
		if stationIndex then
			LabMapService.TeleportPlayerToStation(player, stationIndex)
		end
		local profile = DataService.GetProfile(player)
		if profile and profile.CarryingAnomalyId then
			AnomalySpawnService.SetCarryVisual(player, profile.CarryingAnomalyId, profile.CarryingMutation)
		end
	end)
end

local function onPlayerAdded(player: Player)
	if initializedPlayers[player.UserId] then
		return
	end
	initializedPlayers[player.UserId] = true

	local stationIndex = LabMapService.AssignStation(player)
	DataService.LoadPlayer(player)
	if not player.Parent then
		if stationIndex then
			LabMapService.ReleaseStation(player)
		end
		initializedPlayers[player.UserId] = nil
		return
	end

	MonetizationService.LoadPlayer(player)
	CapsuleService.RestorePlayerCapsules(player)
	DataService.SyncPlayer(player, if stationIndex then ("¡Bienvenido a tu Lab #%d!"):format(stationIndex) else "Estaciones llenas")

	player.CharacterAdded:Connect(function()
		setupCharacter(player, stationIndex)
	end)
	if player.Character then
		setupCharacter(player, stationIndex)
	end
end

local function onPlayerRemoving(player: Player)
	initializedPlayers[player.UserId] = nil
	local stationIndex = LabMapService.GetPlayerStation(player)
	MonetizationService.UnloadPlayer(player)
	DataService.UnloadPlayer(player)
	if stationIndex then
		CapsuleService.ClearStationCapsules(stationIndex)
		LabMapService.ReleaseStation(player)
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)

for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, player)
end
