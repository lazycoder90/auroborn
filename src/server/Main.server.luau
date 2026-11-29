--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Cultivation = require(script.Parent.Cultivation)
local DebugCommands = require(script.Parent.DebugCommands)
local Hatch = require(script.Parent.Hatch)
local Nest = require(script.Parent.Nest)
local Monetization = require(script.Parent.Monetization)
local Movement = require(script.Parent.Movement)
local Phenomenon = require(script.Parent.Phenomenon)
local Routine = require(script.Parent.Routine)
local SpiritVein = require(script.Parent.SpiritVein)
local Furnace = require(script.Parent.Furnace)
local Elder = require(script.Parent.Elder)
local King = require(script.Parent.King)
local Garden = require(script.Parent.Garden)
local PlayerData = require(script.Parent.PlayerData)
local Shop = require(script.Parent.Shop)
local World = require(script.Parent.World)

-- Urutan penting: dunia (pulau) harus ada sebelum pemain pertama masuk dan datanya dimuat.
World.start()
PlayerData.start()
Cultivation.start()
Shop.start()
Garden.start()
Furnace.start()
Nest.start()
Hatch.start()
Phenomenon.onRolled = Garden.refresh
Routine.grantQi = Cultivation.grantQi
Routine.start()
Phenomenon.start()
SpiritVein.start()
Monetization.onChanged = Movement.refresh
Movement.start()
Monetization.start()
Elder.start()
King.start()
DebugCommands.start()

print(`[{Config.GameName}] server started (max {Config.MaxPlayers} players)`)
