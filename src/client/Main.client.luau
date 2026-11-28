--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local AuraController = require(script.Parent.AuraController)
local BreakthroughScene = require(script.Parent.BreakthroughScene)
local CultivationHud = require(script.Parent.CultivationHud)
local DebugCommands = require(script.Parent.DebugCommands)
local GardenState = require(script.Parent.GardenState)
local GardenUi = require(script.Parent.GardenUi)
local PlotVisuals = require(script.Parent.PlotVisuals)

AuraController.start()
BreakthroughScene.start()
CultivationHud.start()
DebugCommands.start()
GardenState.start()
GardenUi.start()
PlotVisuals.start()

print(`[{Config.GameName}] client started`)
