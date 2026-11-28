--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local AuraController = require(script.Parent.AuraController)
local BreakthroughScene = require(script.Parent.BreakthroughScene)
local CultivationHud = require(script.Parent.CultivationHud)
local DebugCommands = require(script.Parent.DebugCommands)

AuraController.start()
BreakthroughScene.start()
CultivationHud.start()
DebugCommands.start()

print(`[{Config.GameName}] client started`)
