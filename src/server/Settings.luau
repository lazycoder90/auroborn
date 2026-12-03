--!strict
-- Pengaturan pemain (M19): satu remote, SetSetting(kunci, nilai). Server memvalidasi kunci, tipe, rentang, dan laju
-- (SettingsMath.set), lalu menyimpan di profil dan mengirim ulang snapshot. Tidak ada efek pada permainan selain tampilan klien.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Remotes = require(Shared.Remotes)
local SettingsMath = require(Shared.SettingsMath)
local Limiter = require(script.Parent.Limiter)
local PlayerData = require(script.Parent.PlayerData)

local Settings = {}

function Settings.start()
	Remotes.event("SetSetting").OnServerEvent
		:Connect(function(player: Player, key: unknown, value: unknown)
			if not Limiter.consume(player, 1) then
				return
			end
			local data = PlayerData.get(player)
			if data == nil then
				return
			end
			if SettingsMath.set(data.settings, key, value) then
				PlayerData.replicate(player)
			end
		end)
end

return Settings
