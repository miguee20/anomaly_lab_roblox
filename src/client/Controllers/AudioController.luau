--!strict
-- Controlador de audio moderno usando AudioPlayer + Wire + AudioDeviceOutput.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AnomalyConfig = require(Shared.Config.AnomalyConfig)

local AudioController = {}

local playersByKey: { [string]: AudioPlayer } = {}
local outputDevice: AudioDeviceOutput? = nil

function AudioController.Init()
	local existingOut = SoundService:FindFirstChild("LabAudioOutput")
	if existingOut and existingOut:IsA("AudioDeviceOutput") then
		outputDevice = existingOut
	else
		local ok, dev = pcall(function()
			local out = Instance.new("AudioDeviceOutput")
			out.Name = "LabAudioOutput"
			out.Parent = SoundService
			return out
		end)
		if ok and dev then
			outputDevice = dev
		end
	end

	if not outputDevice then
		return
	end

	for key, assetId in pairs(AnomalyConfig.AUDIO_IDS) do
		local ok, player = pcall(function()
			local ap = Instance.new("AudioPlayer")
			ap.Name = "SFX_" .. key
			ap.Asset = assetId
			ap.Volume = if key == "UiClick" then 0.35 else 0.55
			ap.Parent = SoundService

			local wire = Instance.new("Wire")
			wire.SourceInstance = ap
			wire.TargetInstance = outputDevice
			wire.Parent = ap
			return ap
		end)
		if ok and player then
			playersByKey[key] = player
		end
	end
end

function AudioController.Play(soundKey: string, volume: number?)
	local ap = playersByKey[soundKey]
	if not ap then
		return
	end
	pcall(function()
		if typeof(volume) == "number" then
			ap.Volume = volume
		end
		ap.TimePosition = 0
		ap:Play()
	end)
end

return AudioController
