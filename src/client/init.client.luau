--!strict
-- Punto de arranque del cliente para Anomaly Lab.

local Controllers = (script:FindFirstChild("Controllers") or script.Parent:WaitForChild("Controllers")) :: Folder
local AudioController = require(Controllers.AudioController)
local HudController = require(Controllers.HudController)
local CapsuleVisualController = require(Controllers.CapsuleVisualController)
local WorldAnimController = require(Controllers.WorldAnimController)
local GuideController = require(Controllers.GuideController)

AudioController.Init()
HudController.Init()
CapsuleVisualController.Init()
WorldAnimController.Init()
GuideController.Init()
