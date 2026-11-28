--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))

print(`[{Config.GameName}] client started`)

-- Sementara (M1): tampilkan data yang diterima dari server untuk memverifikasi penyimpanan.
local data = Remotes.func("GetData"):InvokeServer()
if data then
	print(
		`[{Config.GameName}] data loaded: tier {data.tier} level {data.level}, stones {data.spiritStones}`
	)
end

Remotes.event("DataUpdated").OnClientEvent:Connect(function(newData)
	print(
		`[{Config.GameName}] data updated: tier {newData.tier} level {newData.level}, stones {newData.spiritStones}`
	)
end)
