--!nocheck
-- Harness klien uji 2 pemain (M20): LocalScript SEMENTARA di StarterPlayerScripts. Perintah dari atribut Player `HCmd`
-- ("nama@nomor"), argumen `HArg`/`HArg2`; lapor ke ReplicatedStorage.M20Report ("done", {id, data}).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local lp = Players.LocalPlayer
local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))
local report = ReplicatedStorage:WaitForChild("M20Report")

local H = {}
function H.equip()
	local arg = lp:GetAttribute("HArg")
	local kind, id = string.match(arg, "^(.-):(.*)$")
	Remotes.event("EquipCosmetic"):FireServer(kind, if id == "" then nil else id)
	return true
end
function H.fly()
	Remotes.event("SetFlying"):FireServer(lp:GetAttribute("HArg") == "1")
	return true
end
function H.seasonClaim()
	Remotes.event("SeasonClaim"):FireServer("premium", tonumber(lp:GetAttribute("HArg")))
	return true
end
function H.seeSword()
	-- Lihat pedang pemain lain (nama di HArg) dari klien ini
	local other = Players:FindFirstChild(lp:GetAttribute("HArg"))
	local rig = other and other.Character and other.Character:FindFirstChild("SwordRig")
	local blade = rig and rig:FindFirstChild("Blade")
	return blade
			and {
				z = blade.Size.Z,
				color = blade.Color:ToHex(),
				shape = other:GetAttribute("SwordShape"),
			}
		or { none = true }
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
