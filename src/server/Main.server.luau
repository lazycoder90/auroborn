--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Cultivation = require(script.Parent.Cultivation)
local DebugCommands = require(script.Parent.DebugCommands)
local PlayerData = require(script.Parent.PlayerData)

PlayerData.start()
Cultivation.start()
DebugCommands.start()

print(`[{Config.GameName}] server started (max {Config.MaxPlayers} players)`)
