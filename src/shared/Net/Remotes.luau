--!strict
-- Registro único de RemoteEvents en ReplicatedStorage.Remotes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FOLDER_NAME = "Remotes"
local REMOTE_NAMES = {
	-- Fase 1
	"CaptureAnomaly",
	"DepositAnomaly",
	"CollectCash",
	"PlayerDataSync",
	-- Fase 2
	"OverloadCapsule",
	"AnomalyEscaped",
	"CaptureEscaped",
	"CapsuleEffect",
	-- Fase 3
	"RequestPurchase",
	"ServerEventState",
	"EmergencyStabilize",
	-- Fase 4
	"BuyUpgrade",
	"UnlockCapsule",
	"TriggerRebirth",
	"PlayFeedback",
}

local Remotes = {}

function Remotes.InitServer(): Folder
	local folder = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
	if folder and not folder:IsA("Folder") then
		folder:Destroy()
		folder = nil
	end
	if not folder then
		local newFolder = Instance.new("Folder")
		newFolder.Name = FOLDER_NAME
		newFolder.Parent = ReplicatedStorage
		folder = newFolder
	end

	for _, name in ipairs(REMOTE_NAMES) do
		local existing = (folder :: Folder):FindFirstChild(name)
		if existing and not existing:IsA("RemoteEvent") then
			existing:Destroy()
			existing = nil
		end
		if not existing then
			local remote = Instance.new("RemoteEvent")
			remote.Name = name
			remote.Parent = folder
		end
	end

	return folder :: Folder
end

function Remotes.Get(name: string): RemoteEvent
	local folder = ReplicatedStorage:WaitForChild(FOLDER_NAME, 10)
	if not folder then
		error("Remotes: carpeta 'Remotes' no encontrada en ReplicatedStorage")
	end
	local remote = folder:WaitForChild(name, 10)
	if not remote or not remote:IsA("RemoteEvent") then
		error(("Remotes: RemoteEvent '%s' no encontrado en ReplicatedStorage/Remotes"):format(name))
	end
	return remote
end

return Remotes
