--!nocheck
-- Harness klien uji 2 pemain (M19): LocalScript SEMENTARA di StarterPlayerScripts. Perintah dari atribut Player `HCmd`
-- ("nama@nomor"), argumen `HArg`; lapor ke ReplicatedStorage.M19Report ("done", {id, data}).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local lp = Players.LocalPlayer
local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))
local report = ReplicatedStorage:WaitForChild("M19Report")

local H = {}
function H.redeem()
	local ok, res = pcall(function()
		return Remotes.func("RedeemCode"):InvokeServer(lp:GetAttribute("HArg"))
	end)
	return ok and { ok = res.ok, reason = res.reason, stones = res.stones }
		or { err = tostring(res) }
end
function H.set()
	-- HArg: "kunci=nilai" (angka, true/false, atau teks mentah untuk uji tipe salah)
	local key, raw = string.match(lp:GetAttribute("HArg"), "^(.-)=(.*)$")
	local value = tonumber(raw)
	if raw == "true" then
		value = true
	elseif raw == "false" then
		value = false
	elseif value == nil then
		value = raw
	end
	Remotes.event("SetSetting"):FireServer(key, value)
	return true
end

lp:GetAttributeChangedSignal("HCmd"):Connect(function()
	local raw = lp:GetAttribute("HCmd")
	if type(raw) ~= "string" then
		return
	end
	local name, id = string.match(raw, "^(.-)@(.*)$")
	local fn = H[name]
	local ok, data = pcall(fn or function()
		return { err = "perintah tak dikenal" }
	end)
	report:FireServer("done", { id = id, data = ok and data or { err = tostring(data) } })
end)
report:FireServer("ready")
