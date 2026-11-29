--!strict
-- Panel Elder (admin): aksi dunia dan bantuan pemain. SEMUA divalidasi server: pemanggil harus admin (Admin.isAdmin), masukan
-- lewat ElderMath.validate (murni, teruji), laju dibatasi, dan setiap aksi dicatat di log server.
-- Tidak ada aksi yang mengubah tingkat pemain atau memblokir permanen. Qi hadiah Elder tidak dihitung di peringkat King.
--
-- Kontrak remote:  ElderAction(action: string, args: table?)  -> hasil lewat ActionResult { action = "elder", ok, text/reason }

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local EggActions = require(Shared.EggActions)
local ElderMath = require(Shared.ElderMath)
local Phenomena = require(Shared.Data.Phenomena)
local Remotes = require(Shared.Remotes)
local Admin = require(script.Parent.Admin)
local Cultivation = require(script.Parent.Cultivation)
local King = require(script.Parent.King)
local Limiter = require(script.Parent.Limiter)
local Nest = require(script.Parent.Nest)
local Phenomenon = require(script.Parent.Phenomenon)
local PlayerData = require(script.Parent.PlayerData)
local Shop = require(script.Parent.Shop)

local Elder = {}

-- Aksi yang tampil ke semua pemain dibatasi kooldown per admin (mencegah spam walau admin dipercaya).
local WORLD_ACTIONS: { [string]: boolean } =
	{ announce = true, phenomenon = true, refillNests = true, restockShop = true }
local WORLD_COOLDOWN_SECONDS = 5
local lastWorldAt: { [Player]: number } = {}

local function reply(player: Player, ok: boolean, text: string)
	Remotes.event("ActionResult")
		:FireClient(player, { action = "elder", ok = ok, text = text, reason = text })
end

local function log(actor: Player, message: string)
	print(`[Elder] {actor.Name} ({actor.UserId}): {message}`)
end

-- Teks yang tampil ke semua pemain wajib disaring (aturan Roblox). nil bila gagal disaring.
local function filterBroadcast(text: string, actor: Player): string?
	local ok, result = pcall(function()
		local filtered = TextService:FilterStringAsync(text, actor.UserId)
		return filtered:GetNonChatStringForBroadcastAsync()
	end)
	if ok and type(result) == "string" and result ~= "" then
		return result
	end
	return nil
end

local function targetOf(userId: number): Player?
	return Players:GetPlayerByUserId(userId)
end

local function onAction(actor: Player, action: unknown, args: unknown)
	if not Limiter.consume(actor, 2) then
		return
	end
	if not Admin.isAdmin(actor) then
		warn(`[Elder] ditolak: {actor.Name} ({actor.UserId}) bukan admin`)
		return
	end
	local cmd, reason = ElderMath.validate(action, args)
	if cmd == nil then
		return reply(actor, false, reason or "bad_request")
	end
	local name = cmd.action
	if WORLD_ACTIONS[name] then
		local now = os.clock()
		if now - (lastWorldAt[actor] or -math.huge) < WORLD_COOLDOWN_SECONDS then
			return reply(actor, false, "cooldown")
		end
		lastWorldAt[actor] = now
	end

	if name == "refillNests" then
		Nest.forceRefill()
		log(actor, "refill nests")
		return reply(actor, true, "Nests refilled")
	elseif name == "restockShop" then
		Shop.forceRestock()
		log(actor, "restock shop")
		return reply(actor, true, "Shop restocked")
	elseif name == "phenomenon" then
		local id = cmd.id :: string
		Phenomenon.force(id)
		log(actor, `phenomenon {id}`)
		Remotes.event("ActionResult"):FireAllClients({
			action = "announce",
			ok = true,
			text = `An Elder summoned {Phenomena.get(id).name}!`,
		})
		return reply(actor, true, `Phenomenon: {Phenomena.get(id).name}`)
	elseif name == "announce" then
		local filtered = filterBroadcast(cmd.text :: string, actor)
		if filtered == nil then
			return reply(actor, false, "filter_failed")
		end
		log(actor, `announce "{filtered}"`)
		Remotes.event("ActionResult")
			:FireAllClients({ action = "announce", ok = true, text = `[Elder] {filtered}` })
		return reply(actor, true, "Announcement sent")
	end

	if name == "kingConfirm" then
		local ok, text = King.confirmPending()
		log(actor, `king confirm -> {text}`)
		return reply(actor, ok, text)
	elseif name == "kingDisqualify" then
		-- Pemain boleh sedang offline (peringkat dari semua server); hanya admin terdaftar yang tidak bisa didiskualifikasi.
		local ok, text = King.disqualify(cmd.userId :: number)
		log(actor, `king disqualify {cmd.userId} -> {text}`)
		return reply(actor, ok, text)
	end

	-- Aksi yang menarget satu pemain
	local target = targetOf(cmd.userId :: number)
	if target == nil then
		return reply(actor, false, "no_target")
	end
	local data = PlayerData.get(target)

	if name == "kick" then
		if Admin.isListed(target.UserId) or target == actor then
			return reply(actor, false, "protected")
		end
		log(actor, `kick {target.Name} ({target.UserId}): {cmd.text}`)
		target:Kick(cmd.text :: string)
		return reply(actor, true, `Kicked {target.DisplayName}`)
	end
	if data == nil then
		return reply(actor, false, "no_data")
	end

	if name == "giveQi" then
		-- Sumber "elder": tidak digandakan pengali dan tidak dihitung di statistik peringkat.
		Cultivation.grantQi(target, cmd.amount :: number, "elder")
		log(actor, `giveQi {cmd.amount} -> {target.Name}`)
	elseif name == "giveStones" then
		data.spiritStones = math.min(Config.MaxStones, data.spiritStones + (cmd.amount :: number))
		log(actor, `giveStones {cmd.amount} -> {target.Name}`)
	elseif name == "giveSeed" then
		local id = cmd.id :: string
		data.seeds[id] =
			math.min(Config.MaxItemCount, (data.seeds[id] or 0) + (cmd.amount :: number))
		log(actor, `giveSeed {id} x{cmd.amount} -> {target.Name}`)
	elseif name == "giveEgg" then
		local ok, why = EggActions.addEgg(data, cmd.egg :: EggActions.Egg)
		if not ok then
			return reply(actor, false, why or "denied")
		end
		log(actor, `giveEgg {(cmd.egg :: any).beastId} -> {target.Name}`)
	else
		return reply(actor, false, "unknown_action")
	end
	PlayerData.replicate(target)
	return reply(actor, true, `{name} -> {target.DisplayName}`)
end

function Elder.start()
	Remotes.event("ElderAction").OnServerEvent:Connect(onAction)
	Players.PlayerRemoving:Connect(function(player)
		lastWorldAt[player] = nil
	end)
	local function mark(player: Player)
		player:SetAttribute("IsElder", Admin.isAdmin(player))
	end
	Players.PlayerAdded:Connect(mark)
	for _, player in Players:GetPlayers() do
		mark(player)
	end
end

return Elder
