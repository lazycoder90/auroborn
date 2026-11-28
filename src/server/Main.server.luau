--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local PlayerData = require(script.Parent.PlayerData)

PlayerData.start()

print(`[{Config.GameName}] server started (max {Config.MaxPlayers} players)`)
