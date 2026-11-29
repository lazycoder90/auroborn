--!strict
-- Kebijakan "paid random items" per pemain. Server menegakkannya pada EFEK (bukan hanya tombol): pemain yang dibatasi tidak
-- mendapat bonus hoki/mutasi dari ramuan atau pass walau memilikinya. Default sebelum diketahui = dibatasi (aman).

local Players = game:GetService("Players")

local Policy = {}

local restricted: { [Player]: boolean } = {}

function Policy.set(player: Player, value: boolean)
	restricted[player] = value -- dikirim ke pemain itu lewat PlayerData.replicate/GetData (bukan atribut: terlihat semua klien)
end

function Policy.isRestricted(player: Player): boolean
	return restricted[player] ~= false
end

Players.PlayerRemoving:Connect(function(player)
	restricted[player] = nil
end)

return Policy
