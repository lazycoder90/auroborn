--!strict
-- Siapa "Elder" (admin). Satu pintu untuk perintah debug dan panel Elder. Daftar UserId ada di ServerConfig (server saja).
-- Di Studio semua pemain boleh (uji); di server nyata hanya UserId yang terdaftar.

local RunService = game:GetService("RunService")

local ServerConfig = require(script.Parent.ServerConfig)

local Admin = {}

function Admin.isAdmin(player: Player): boolean
	return RunService:IsStudio() or table.find(ServerConfig.AdminUserIds, player.UserId) ~= nil
end

-- Admin SUNGGUHAN (terdaftar), tidak termasuk kelonggaran Studio: dipakai untuk melindungi admin dari kick.
function Admin.isListed(userId: number): boolean
	return table.find(ServerConfig.AdminUserIds, userId) ~= nil
end

return Admin
