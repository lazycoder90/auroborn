--!strict
-- Produk Robux: ProcessReceipt yang aman dari pembelian ganda, game pass, kebijakan "paid random items", dan mode
-- simulasi Studio. Tingkat kultivasi TIDAK dijual; Robux hanya membeli waktu dan gaya.
--
-- Alur produk: klien -> PromptPurchase(key, param) -> server memvalidasi (bentuk, produk, kebijakan, masih bermakna) ->
-- MarketplaceService:PromptProductPurchase -> ProcessReceipt: duplikat? sudah diberikan (PurchaseGranted) | baru:
-- beri efek, catat tanda terima, SIMPAN, lalu PurchaseGranted. Gagal memberi / menyimpan -> NotProcessedYet (Roblox mengulang).
-- Pemberian dan pencatatan tanda terima terjadi tanpa yield, jadi dua panggilan untuk PurchaseId yang sama tidak bisa
-- memberi dua kali. Di Studio, produk berid 0 diproses sebagai pembelian SIMULASI (tidak ada Robux sungguhan).
--
-- Kontrak remote:  PromptPurchase(key: string, param: unknown?)   hasil lewat ActionResult { action = "purchase", ... }

local MarketplaceService = game:GetService("MarketplaceService")
local PolicyService = game:GetService("PolicyService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Cosmetics = require(Shared.Data.Cosmetics)
local MonetizationData = require(Shared.Data.Monetization)
local Phenomena = require(Shared.Data.Phenomena)
local ProductMath = require(Shared.ProductMath)
local Products = require(Shared.Data.Products)
local Remotes = require(Shared.Remotes)
local Furnace = require(script.Parent.Furnace)
local Config = require(Shared.Config)
local Garden = require(script.Parent.Garden)
local Hatch = require(script.Parent.Hatch)
local Limiter = require(script.Parent.Limiter)
local Nest = require(script.Parent.Nest)
local Policy = require(script.Parent.Policy)
local Phenomenon = require(script.Parent.Phenomenon)
local PlayerData = require(script.Parent.PlayerData)
local Shop = require(script.Parent.Shop)

local Monetization = {}
Monetization.prompt = function(_player: Player, _key: unknown, _param: unknown) end :: (Player, unknown, unknown) -> ()

-- Diisi Main: dipanggil setelah efek yang mengubah kecepatan lari/pass berubah (Movement.refresh).
Monetization.onChanged = function(_player: Player) end :: (Player) -> ()

type Pending = { key: string, param: unknown, expiresAt: number }
local pending: { [Player]: { [string]: Pending } } = {}
local lastCallAt = 0
local simCounter = 0
local lastSimId: { [Player]: string } = {}

local keyByProductId: { [number]: string } = {}
local keyByPassId: { [number]: string } = {}
for _, product in Products.List do
	if product.robloxId ~= 0 then
		if product.kind == "product" then
			keyByProductId[product.robloxId] = product.key
		else
			keyByPassId[product.robloxId] = product.key
		end
	end
end

local function notify(player: Player, payload: { [string]: any })
	if player.Parent ~= nil then
		Remotes.event("ActionResult"):FireClient(player, payload)
	end
end

local function announce(text: string)
	Remotes.event("ActionResult"):FireAllClients({ action = "announce", ok = true, text = text })
end

-- Menyalin kosmetik terpilih ke atribut Player (dilihat semua klien): warna aura dan gelar.
local function applyCosmetics(player: Player)
	local data = PlayerData.get(player)
	if data == nil then
		return
	end
	local cosmetics = data.monetization.cosmetics
	local aura = if cosmetics.aura then Cosmetics.AuraById[cosmetics.aura] else nil
	local title = if cosmetics.title then Cosmetics.TitleById[cosmetics.title] else nil
	player:SetAttribute("AuraTint", if aura then aura.color else nil)
	player:SetAttribute("Title", if title then title.text else nil)
	player:SetAttribute("SwordShape", cosmetics.sword)
end

-- Menyalin efek ke dunia dan klien setelah data berubah.
local function refreshAll(player: Player)
	applyCosmetics(player)
	Garden.refresh(player)
	Furnace.refresh(player)
	Hatch.refresh(player)
	Monetization.onChanged(player)
	PlayerData.replicate(player)
end

function Monetization.isRestricted(player: Player): boolean
	return Policy.isRestricted(player)
end

-- Izin "panggil fenomena": parameter sah, jeda se-server, dan bukan fenomena yang sedang aktif.
local function callAllowed(id: unknown): (boolean, string?)
	if type(id) ~= "string" or Phenomena.ById[id] == nil or id == "clear" then
		return false, "bad_param"
	end
	if os.time() - lastCallAt < MonetizationData.CallPhenomenonCooldownSeconds then
		return false, "cooldown"
	end
	if Phenomenon.current().id == id then
		return false, "already_active"
	end
	return true, nil
end

local function doCall(player: Player, id: string)
	Phenomenon.force(id)
	lastCallAt = os.time()
	announce(`{player.DisplayName} summoned {Phenomena.get(id).name}!`)
end

-- Memberi efek produk (belum mencatat tanda terima). `paid` = tanda terima yang SUDAH DIBAYAR: bila efeknya tak lagi
-- bermakna, dijadikan KREDIT (tidak macet, tidak hilang). Mengembalikan (berhasil, alasan, dikreditkan).
local function applyProduct(
	player: Player,
	data: PlayerData.Data,
	key: string,
	param: unknown,
	paid: boolean
): (boolean, string?, boolean)
	local now = os.time()
	if key == "RestockShop" then
		Shop.forceRestock()
		announce(`{player.DisplayName} refreshed the seed shop!`)
		return true, nil, false
	elseif key == "RefillNest" then
		Nest.forceRefill()
		announce(`{player.DisplayName} rang the bell: all nests are full again!`)
		return true, nil, false
	elseif key == "CallPhenomenon" then
		local allowed, why = callAllowed(param)
		if allowed then
			doCall(player, param :: string)
			return true, nil, false
		end
		if paid then
			data.monetization.credits.call =
				math.min(Config.MaxItemCount, data.monetization.credits.call + 1)
			return true, why, true
		end
		return false, why, false
	end
	if paid then
		local status, why = ProductMath.grantOrCredit(data :: any, key, param, now)
		if status == "applied" then
			return true, nil, false
		elseif status == "credited" then
			return true, why, true
		end
		return false, why, false
	end
	local ok, why = ProductMath.grant(data :: any, key, param, now)
	return ok, why, false
end

-- Inti pemrosesan tanda terima (dipakai ProcessReceipt dan simulasi). Mengembalikan
-- "granted" | "credited" | "duplicate" | "failed", alasan.
function Monetization.process(
	player: Player,
	key: string,
	purchaseId: string,
	param: unknown
): (string, string?)
	local data = PlayerData.get(player)
	if data == nil then
		return "failed", "no_data"
	end
	if data.monetization.receipts[purchaseId] ~= nil then
		return "duplicate", nil
	end
	local ok, reason, credited = applyProduct(player, data, key, param, true)
	if not ok then
		return "failed", reason
	end
	ProductMath.recordReceipt(data.monetization, purchaseId, os.time())
	refreshAll(player)
	return if credited then "credited" else "granted", reason
end

-- Pilihan target tiap produk disimpan terpisah per kunci (membeli produk lain tidak menimpanya).
local function takePending(player: Player, key: string): unknown
	local entries = pending[player]
	local entry = entries and entries[key]
	if entries then
		entries[key] = nil
	end
	if entry and entry.expiresAt > os.time() then
		return entry.param
	end
	return nil
end

local WAIT_FOR_DATA_SECONDS = 30

local function onReceipt(info: { [string]: any }): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(info.PlayerId)
	if player == nil then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	-- Roblox bisa memanggil receipt tertunda sebelum data selesai dimuat: tunggu sebentar, bukan menyerah.
	local deadline = os.clock() + WAIT_FOR_DATA_SECONDS
	while PlayerData.get(player) == nil and player.Parent ~= nil and os.clock() < deadline do
		task.wait(0.25)
	end
	if player.Parent == nil or PlayerData.get(player) == nil then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local key = keyByProductId[info.ProductId]
	if key == nil then
		warn(`[Monetization] ProductId tidak dikenal: {tostring(info.ProductId)}`)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local purchaseId = tostring(info.PurchaseId)
	local result, reason = Monetization.process(player, key, purchaseId, takePending(player, key))
	if result == "duplicate" then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	elseif result == "failed" then
		warn(`[Monetization] {key} belum bisa diberikan ({reason}); Roblox akan mengulang`)
		notify(player, { action = "purchase", ok = false, key = key, reason = reason })
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	notify(player, { action = "purchase", ok = true, key = key, credited = result == "credited" })
	if not PlayerData.saveNow(player) then
		return Enum.ProductPurchaseDecision.NotProcessedYet -- tanda terima sudah tercatat: ulang = duplikat = granted
	end
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

-- Game pass --------------------------------------------------------------------------------------

local function setPass(player: Player, key: string, owned: boolean)
	local data = PlayerData.get(player)
	if data == nil then
		return
	end
	if (data.monetization.passes[key] == true) == owned then
		return
	end
	if owned then
		data.monetization.passes[key] = true
	else
		data.monetization.passes[key] = nil
	end
	refreshAll(player)
end

local function verifyPasses(player: Player)
	for _, product in Products.List do
		if product.kind == "gamepass" and product.robloxId ~= 0 then
			local ok, owned = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, product.robloxId)
			end)
			if player.Parent == nil then
				return
			end
			if ok then
				setPass(player, product.key, owned == true)
			end
		elseif
			product.kind == "gamepass"
			and product.robloxId == 0
			and not RunService:IsStudio()
			and player.Parent ~= nil
		then
			-- Pass simulasi (/pass di Studio) yang bocor ke profil nyata tidak boleh bertahan di server sungguhan (audit M12).
			setPass(player, product.key, false)
		end
	end
end

-- Kebijakan -------------------------------------------------------------------------------------

local function loadPolicy(player: Player)
	local ok, info = pcall(function()
		return PolicyService:GetPolicyInfoForPlayerAsync(player)
	end)
	if player.Parent == nil then
		return
	end
	local isRestricted
	if ok and type(info) == "table" then
		isRestricted = (info :: any).ArePaidRandomItemsRestricted == true
	else
		isRestricted = not RunService:IsStudio() -- tak diketahui: aman = dibatasi (kecuali Studio)
	end
	Policy.set(player, isRestricted)
	PlayerData.replicate(player) -- kirim status kebijakan ke pemain itu (tidak melakukan apa pun bila data belum dimuat)
end

-- Permintaan beli -------------------------------------------------------------------------------

local function onPrompt(player: Player, key: unknown, param: unknown)
	if not Limiter.consume(player, 2) then
		return
	end
	local function fail(reason: string)
		notify(player, { action = "purchase", ok = false, key = key, reason = reason })
	end
	if type(key) ~= "string" then
		return fail("bad_request")
	end
	local product = Products.ByKey[key]
	if product == nil then
		return fail("bad_request")
	end
	if MonetizationData.Deferred[key] then
		return fail("deferred")
	end
	local data = PlayerData.get(player)
	if data == nil then
		return fail("no_data")
	end
	if ProductMath.ownsCosmetic(data.monetization, key) then
		return fail("already_owned")
	end
	if ProductMath.isPaidRandom(key) and Monetization.isRestricted(player) then
		return fail("restricted")
	end
	if not ProductMath.validParam(key, param) then
		return fail("bad_request")
	end
	-- Kredit (pembelian berbayar sebelumnya yang efeknya tak bermakna saat itu): dipakai GRATIS, tanpa Robux.
	local creditField = ProductMath.creditField(key)
	if product.kind == "product" and creditField then
		local credits = data.monetization.credits :: any
		if credits[creditField] > 0 then
			if key == "CallPhenomenon" then
				local allowed, why = callAllowed(param)
				if not allowed then
					return fail(why or "denied")
				end
				credits[creditField] -= 1
				doCall(player, param :: string)
			else
				local ok, why = ProductMath.useCredit(data :: any, key, param, os.time())
				if not ok then
					return fail(why or "denied")
				end
			end
			refreshAll(player)
			notify(player, { action = "purchase", ok = true, key = key, credit = true })
			return
		end
	end
	if product.kind == "product" then
		local ok, reason = ProductMath.canGrant(data :: any, key, param, os.time())
		if not ok then
			return fail(reason or "denied")
		end
		if key == "CallPhenomenon" then
			local allowed, why = callAllowed(param)
			if not allowed then
				return fail(why or "denied") -- jangan sampai pemain membayar untuk sesuatu yang pasti ditolak
			end
		end
	elseif data.monetization.passes[key] == true then
		return fail("already_owned")
	end

	local simulated = product.robloxId == 0
	if simulated and not RunService:IsStudio() then
		return fail("not_available")
	end

	if simulated then
		-- Studio: pembelian SIMULASI lewat jalur yang sama (tanpa Robux). Tidak untuk produksi.
		if product.kind == "gamepass" then
			setPass(player, key, true)
			notify(player, { action = "purchase", ok = true, key = key, simulated = true })
			return
		end
		simCounter += 1
		local id = `sim-{player.UserId}-{os.time()}-{simCounter}`
		lastSimId[player] = id
		local result, reason = Monetization.process(player, key, id, param)
		notify(player, {
			action = "purchase",
			ok = result ~= "failed",
			key = key,
			reason = reason,
			credited = result == "credited",
			simulated = true,
		})
		return
	end

	local entries = pending[player] or {}
	pending[player] = entries
	entries[key] =
		{ key = key, param = param, expiresAt = os.time() + MonetizationData.PendingSeconds }
	if product.kind == "product" then
		MarketplaceService:PromptProductPurchase(player, product.robloxId)
	else
		MarketplaceService:PromptGamePassPurchase(player, product.robloxId)
	end
end

-- Dipakai DebugCommands (Studio): proses tanda terima BARU langsung (melewati pemeriksaan prompt), untuk menguji kredit.
function Monetization.debugReceipt(player: Player, key: string, param: unknown): (string, string?)
	simCounter += 1
	local id = `dbg-{player.UserId}-{os.time()}-{simCounter}`
	lastSimId[player] = id
	return Monetization.process(player, key, id, param)
end

-- Jalur yang sama dengan remote PromptPurchase (dipakai DebugCommands).
Monetization.prompt = onPrompt

-- Dipakai DebugCommands (Studio): ulangi tanda terima simulasi terakhir (uji anti pembelian ganda).
function Monetization.replayLast(player: Player, key: string, param: unknown): (string, string?)
	local id = lastSimId[player]
	if id == nil then
		return "failed", "no_previous"
	end
	return Monetization.process(player, key, id, param)
end

function Monetization.setPassDebug(player: Player, key: string, owned: boolean)
	setPass(player, key, owned)
end

function Monetization.start()
	Remotes.event("PromptPurchase").OnServerEvent:Connect(onPrompt)
	Remotes.event("EquipCosmetic").OnServerEvent
		:Connect(function(player: Player, kind: unknown, id: unknown)
			if not Limiter.consume(player, 1) then
				return
			end
			local function fail(reason: string)
				notify(player, { action = "equip", ok = false, reason = reason })
			end
			if
				type(kind) ~= "string"
				or (id ~= nil and (type(id) ~= "string" or #(id :: string) > 32))
			then
				return fail("bad_request")
			end
			local data = PlayerData.get(player)
			if data == nil then
				return fail("no_data")
			end
			local ok, reason = ProductMath.equip(data.monetization, kind, id :: string?)
			if not ok then
				return fail(reason or "denied")
			end
			applyCosmetics(player)
			PlayerData.replicate(player)
			notify(player, { action = "equip", ok = true })
		end)
	MarketplaceService.ProcessReceipt = onReceipt
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(
		function(player: Player, passId: number, wasPurchased: boolean)
			local key = keyByPassId[passId]
			if key and wasPurchased then
				-- Diverifikasi ulang ke Roblox (bukan hanya percaya event); gagal baca -> percaya event pembelian.
				local ok, owned = pcall(function()
					return MarketplaceService:UserOwnsGamePassAsync(player.UserId, passId)
				end)
				if not ok or owned == true then
					setPass(player, key, true)
				end
			end
		end
	)
	local function onLoaded(player: Player)
		applyCosmetics(player)
		task.spawn(loadPolicy, player)
		task.spawn(verifyPasses, player)
	end
	PlayerData.Loaded:Connect(onLoaded)
	for _, player in Players:GetPlayers() do
		if PlayerData.get(player) then
			onLoaded(player)
		end
	end
	Players.PlayerRemoving:Connect(function(player)
		pending[player] = nil
		lastSimId[player] = nil
	end)
end

return Monetization
