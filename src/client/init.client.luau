--!strict
-- Punto de arranque del cliente para Anomaly Lab.

local Controllers = (script:FindFirstChild("Controllers") or script.Parent:WaitForChild("Controllers")) :: Folder
local HudController = require(Controllers.HudController)
local CapsuleVisualController = require(Controllers.CapsuleVisualController)

HudController.Init()
CapsuleVisualController.Init()
