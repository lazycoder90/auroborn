--!strict
-- Kode tebus (M19): RedeemCode(kode) -> {ok, reason?, stones?}. Server menormalkan, memeriksa jendela waktu dan sekali-per-akun
-- (CodesMath.redeem), membatasi salah ketik beruntun, lalu memberi Spirit Stone (dijepit Config.MaxStones). Tanpa Qi/tingkat.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local CodesMath = require(Shared.CodesMath)
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local CodesList = require(script.Parent.CodesList)
local Limiter = require(script.Parent.Limiter)
local PlayerData = require(script.Parent.PlayerData)

local Codes = {}

local failures: { [Player]: CodesMath.Failures } = setmetatable({}, { __mode = "k" }) :: any

function Codes.start()
	Players.PlayerRemoving:Connect(function(player)
		failures[player] = nil
	end)
	Remotes.func("RedeemCode").OnServerInvoke = function(player: Player, input: unknown)
		if not Limiter.consume(player, 3) then
			return { ok = false, reason = "rate" }
		end
		local data = PlayerData.get(player)
		if data == nil then
			return { ok = false, reason = "no_data" }
		end
		if data.spiritStones >= Config.MaxStones then
			return { ok = false, reason = "full" } -- kode tidak dihabiskan
		end
		local f = failures[player] or { count = 0, windowStart = os.clock() }
		failures[player] = f
		local now = os.clock()
		if not CodesMath.allowAttempt(f, now) then
			return { ok = false, reason = "slow_down" }
		end
		local ok, reason, stones = CodesMath.redeem(data.codes, os.time(), input, CodesList)
		if not ok then
			if reason == "unknown" or reason == "bad_input" then
				CodesMath.noteFailure(f, now)
			end
			return { ok = false, reason = reason }
		end
		-- Hadiah dijepit batas Stone; yang dilaporkan adalah pertambahan nyata.
		local before = data.spiritStones
		data.spiritStones = math.min(before + (stones or 0), Config.MaxStones)
		PlayerData.replicate(player)
		return { ok = true, stones = data.spiritStones - before }
	end
end

return Codes
