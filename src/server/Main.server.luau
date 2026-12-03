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
local SecretRealm = require(script.Parent.SecretRealm)
local Season = require(script.Parent.Season)
local Album = require(script.Parent.Album)
local Blessing = require(script.Parent.Blessing)
local Training = require(script.Parent.Training)
local SpiritVein = require(script.Parent.SpiritVein)
local Furnace = require(script.Parent.Furnace)
local Elder = require(script.Parent.Elder)
local Flight = require(script.Parent.Flight)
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
Flight.isCarrying = Nest.carryingEgg
Flight.isBusy = Cultivation.isBusy
SecretRealm.isBusy = Cultivation.isBusy
Flight.start()
Monetization.start()
Elder.start()
task.spawn(King.start) -- KingStore.init bisa menunggu DataStore (sampai ~9 dtk): jangan menahan modul lain (audit M14)
SecretRealm.start()
Season.start()
Training.start()
Album.start()
Blessing.start()
DebugCommands.start()

print(`[{Config.GameName}] server started (max {Config.MaxPlayers} players)`)
