--!strict
-- Paviliun Puncak di server (M15): membaca posisi karakter dan tingkat pemain, menulis atribut Player "OnPeak".
-- Tidak memberi Qi sendiri: Cultivation memakai Peak.multiplier di tick meditasi.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local PeakMath = require(Shared.PeakMath)
local PlayerData = require(script.Parent.PlayerData)

local Peak = {}

local function rootPosition(player: Player): Vector3?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid == nil or humanoid.Health <= 0 or root == nil or not root:IsA("BasePart") then
		return nil
	end
	return root.Position
end

-- Apakah pemain berdiri di puncak (tanpa syarat tingkat).
function Peak.inside(player: Player): boolean
	local p = rootPosition(player)
	return p ~= nil and PeakMath.inside({ x = p.X, y = p.Y, z = p.Z })
end

-- Pengali meditasi untuk pemain ini; menulis atribut "OnPeak" hanya bila berubah.
function Peak.multiplier(player: Player): number
	local data = PlayerData.get(player)
	local inside = Peak.inside(player)
	local multiplier = PeakMath.multiplier(if data then data.tier else 0, inside)
	local onPeak = multiplier > 1
	if (player:GetAttribute("OnPeak") == true) ~= onPeak then
		player:SetAttribute("OnPeak", if onPeak then true else nil)
	end
	return multiplier
end

function Peak.clear(player: Player)
	if player:GetAttribute("OnPeak") ~= nil then
		player:SetAttribute("OnPeak", nil)
	end
end

return Peak
