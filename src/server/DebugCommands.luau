--!strict
-- Perintah uji. Hanya admin (ServerConfig.AdminUserIds) yang boleh memakainya di game sungguhan;
-- di Studio semua pemain boleh agar mudah menguji.
--
-- Perintah (diketik di chat):
--   /qi <jumlah>           beri Qi
--   /tier <tingkat> [lv]   atur tingkat dan level (Qi diisi 0)
--   /ready                 isi Qi penuh di level 10 (siap terobosan)
--   /pill [jumlah]         beri Pil Terobosan
--   /cooldown              hapus jeda terobosan
--   /resetme               kembalikan kultivasi ke awal

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local ServerConfig = require(script.Parent.ServerConfig)
local CultivationMath = require(Shared.CultivationMath)
local Realms = require(Shared.Data.Realms)
local Remotes = require(Shared.Remotes)
local Cultivation = require(script.Parent.Cultivation)
local PlayerData = require(script.Parent.PlayerData)

local DebugCommands = {}

local function isAllowed(player: Player): boolean
	return RunService:IsStudio() or table.find(ServerConfig.AdminUserIds, player.UserId) ~= nil
end

local function toNumber(value: unknown): number?
	local n = if type(value) == "string"
		then tonumber(value)
		elseif type(value) == "number" then value
		else nil
	if n == nil or n ~= n or n == math.huge or n == -math.huge then
		return nil
	end
	return n
end

local handlers: { [string]: (Player, PlayerData.Data, { unknown }) -> string } = {
	qi = function(player, _data, args)
		local amount = toNumber(args[1])
		if amount == nil or amount <= 0 then
			return "usage: /qi <amount>"
		end
		local levels = Cultivation.grantQi(player, amount, "debug")
		return `+{amount} Qi (levels gained: {levels})`
	end,

	tier = function(player, data, args)
		local tier = toNumber(args[1])
		local level = toNumber(args[2]) or 1
		if tier == nil or tier < 1 or tier > Realms.TierCount or tier ~= math.floor(tier) then
			return `usage: /tier <1-{Realms.TierCount}> [level 1-{Realms.LevelsPerTier}]`
		end
		if level < 1 or level > Realms.LevelsPerTier or level ~= math.floor(level) then
			return `level must be 1-{Realms.LevelsPerTier}`
		end
		data.tier = tier
		data.level = level
		data.qi = 0
		Cultivation.refresh(player)
		return `tier {tier} ({Realms.getTier(tier).name}) level {level}`
	end,

	ready = function(player, data, _args)
		data.level = Realms.LevelsPerTier
		data.qi = CultivationMath.cost(data)
		Cultivation.refresh(player)
		return "Qi filled: ready to break through"
	end,

	pill = function(player, data, args)
		local count = toNumber(args[1]) or 1
		if count < 1 or count > 100 or count ~= math.floor(count) then
			return "usage: /pill [1-100]"
		end
		local key = CultivationMath.BREAKTHROUGH_PILL
		data.pills[key] = (data.pills[key] or 0) + count
		Cultivation.refresh(player)
		return `+{count} Breakthrough Pill(s)`
	end,

	cooldown = function(player, data, _args)
		data.breakthroughReadyAt = 0
		data.lastBreakthroughAt = 0
		Cultivation.refresh(player)
		return "breakthrough cooldowns cleared"
	end,

	resetme = function(player, data, _args)
		data.tier = 1
		data.level = 1
		data.qi = 0
		data.breakthroughReadyAt = 0
		data.lastBreakthroughAt = 0
		data.firstBreakthroughDone = false
		Cultivation.refresh(player)
		return "cultivation reset"
	end,
}

function DebugCommands.start()
	Remotes.event("DebugCommand").OnServerEvent
		:Connect(function(player: Player, name: unknown, ...: unknown)
			if not isAllowed(player) or type(name) ~= "string" then
				return
			end
			local handler = handlers[name]
			local data = PlayerData.get(player)
			if handler == nil or data == nil then
				return
			end
			local message = handler(player, data, { ... })
			print(`[Debug] {player.Name}: /{name} -> {message}`)
		end)
end

return DebugCommands
