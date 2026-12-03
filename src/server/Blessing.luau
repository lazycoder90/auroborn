--!strict
-- Berkah senior (M15): tiap detik Cultivation memberi daftar pemain yang sedang bermeditasi (diam, hidup, bukan terobosan).
-- Pemain tingkat >= 5 yang berada dalam radius pemula (tingkat <= 3, Qi belum penuh) memberkahi mereka: pemula mendapat bonus
-- Qi meditasi (tidak menumpuk), pemberi mendapat Merit (batas harian, tidak dikali jumlah pemula). Pemberi tidak kehilangan apa pun.
-- Merit hanya membuka kosmetik. Posisi dibaca dari karakter (milik klien): eksploiter bisa memalsukan kedekatan, tetapi manfaatnya
-- hanya +25% Qi meditasi tingkat awal dan kosmetik.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local BlessingData = require(Shared.Data.Blessing)
local BlessingMath = require(Shared.BlessingMath)
local CultivationMath = require(Shared.CultivationMath)
local RoutineMath = require(Shared.RoutineMath)
local Remotes = require(Shared.Remotes)
local PlayerData = require(script.Parent.PlayerData)

local Blessing = {}

local blessed: { [Player]: boolean } = setmetatable({}, { __mode = "k" }) :: any

-- Bonus Qi meditasi pecahan (0 atau BlessingData.NoviceBonus) untuk pemain ini pada detik ini.
function Blessing.noviceBonus(player: Player): number
	return if blessed[player] then BlessingData.NoviceBonus else 0
end

local function rootOf(player: Player): BasePart?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function setFlag(player: Player, name: string, value: boolean)
	if player:GetAttribute(name) ~= value then
		player:SetAttribute(name, value)
	end
end

-- `meditators`: pemain yang sedang bermeditasi sah pada detik ini.
function Blessing.update(meditators: { Player })
	local seniors: { { player: Player, pos: Vector3 } } = {}
	local novices: { { player: Player, pos: Vector3 } } = {}
	for _, player in meditators do
		local data = PlayerData.get(player)
		local root = rootOf(player)
		if data and root then
			if BlessingMath.isSenior(data.tier) then
				table.insert(seniors, { player = player, pos = root.Position })
			elseif BlessingMath.isNovice(data.tier) and not CultivationMath.isReady(data) then
				table.insert(novices, { player = player, pos = root.Position })
			end
		end
	end

	local newBlessed: { [Player]: boolean } = {}
	local giving: { [Player]: boolean } = {}
	for _, senior in seniors do
		for _, novice in novices do
			if BlessingMath.inRange(senior.pos.X, senior.pos.Z, novice.pos.X, novice.pos.Z) then
				newBlessed[novice.player] = true
				giving[senior.player] = true
			end
		end
	end

	for player in blessed do
		if not newBlessed[player] then
			blessed[player] = nil
			setFlag(player, "Blessed", false)
		end
	end
	for player in newBlessed do
		blessed[player] = true
		setFlag(player, "Blessed", true)
	end

	local today = RoutineMath.dayOf(os.time())
	for _, senior in seniors do
		local player = senior.player
		local data = PlayerData.get(player)
		if data and giving[player] then
			local gained = BlessingMath.award(data.blessing, today, 1)
			setFlag(player, "Blessing", true)
			if gained > 0 then
				player:SetAttribute("Merit", data.blessing.merit)
				local rewards = BlessingMath.grantRewards(data.blessing, data.monetization)
				if #rewards > 0 then
					PlayerData.replicate(player)
					Remotes.event("ActionResult"):FireClient(player, {
						action = "blessing_reward",
						ok = true,
						rewards = rewards,
						merit = data.blessing.merit,
					})
				end
			end
		end
	end
	-- Atribut Blessing harus padam untuk semua pemain yang tidak memberkahi detik ini (termasuk yang berhenti meditasi/mati; audit M15).
	for _, player in Players:GetPlayers() do
		if not giving[player] then
			setFlag(player, "Blessing", false)
		end
	end
end

function Blessing.start()
	Players.PlayerRemoving:Connect(function(player)
		blessed[player] = nil
	end)
	Players.PlayerAdded:Connect(function(player)
		task.spawn(function()
			local data = PlayerData.waitFor(player)
			if data and player.Parent then
				player:SetAttribute("Merit", data.blessing.merit)
			end
		end)
	end)
	for _, player in Players:GetPlayers() do
		local data = PlayerData.get(player)
		if data then
			player:SetAttribute("Merit", data.blessing.merit)
		end
	end
end

return Blessing
