--!strict
-- Toko Robux (tombol P): produk percepat, penguat, paket Spirit Stone, dan game pass. Hanya tampilan; server memvalidasi
-- semuanya (bentuk, kebijakan, kepemilikan, masih bermakna) dan hanya server yang memberi efek lewat ProcessReceipt.
-- Produk acak berbayar menampilkan PELUANG (dari satu daftar yang sama dengan undian) dan disembunyikan bila
-- kebijakan membatasi pemain (atribut "PaidRandomRestricted").

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Data = Shared:WaitForChild("Data")
local Cosmetics = require(Data:WaitForChild("Cosmetics"))
local GardenMath = require(Shared:WaitForChild("GardenMath"))
local MonetizationData = require(Data:WaitForChild("Monetization"))
local NumberFormat = require(Shared:WaitForChild("Util"):WaitForChild("NumberFormat"))
local Phenomena = require(Data:WaitForChild("Phenomena"))
local ProductMath = require(Shared:WaitForChild("ProductMath"))
local Products = require(Data:WaitForChild("Products"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Sizes = require(Data:WaitForChild("Sizes"))
local GardenState = require(script.Parent.GardenState)
local UiKit = require(script.Parent.UiKit)

local button, label, row, sectionHeader = UiKit.button, UiKit.label, UiKit.row, UiKit.sectionHeader
local TEXT, MUTED = UiKit.TEXT, UiKit.MUTED

local StoreUi = {}

local localPlayer = Players.LocalPlayer

local SECTIONS: { { title: string, keys: { string } } } = {
	{
		title = "Speed up",
		keys = {
			"FinishTimer",
			"FinishAllTimers",
			"RestockShop",
			"RefillNest",
			"BreakthroughRetry",
		},
	},
	{
		title = "Boosts and talismans",
		keys = { "DoubleQi", "LuckPotion", "RunPotion", "ProtectTalisman", "AntiFailTalisman" },
	},
	{ title = "Spirit Stones", keys = { "StonePackSmall", "StonePackMedium", "StonePackLarge" } },
	{
		title = "Permanent passes",
		keys = {
			"ExtraSlots",
			"FasterTimers",
			"SeeNextStock",
			"CarryTwo",
			"RunBoost",
			"AutoMeditate",
			"LongOffline",
			"LuckBoost",
			"SeasonPremium",
		},
	},
}

local function remainingText(untilTime: number, now: number): string?
	if untilTime > now then
		return `active {NumberFormat.clock(math.ceil(untilTime - now))}`
	end
	return nil
end

function StoreUi.start()
	local gui = localPlayer:WaitForChild("PlayerGui"):WaitForChild("GardenUi") :: ScreenGui
	local frame, list, _, subtitle = UiKit.panelFrame(gui, "Store", Vector2.new(560, 520), "Store")
	local lastSignature = ""
	local boostLabels: { { label: TextLabel, field: string, base: string } } = {}
	local BOOST_FIELDS: { [string]: string } = {
		DoubleQi = "doubleQiUntil",
		LuckPotion = "luckUntil",
		RunPotion = "runUntil",
	}

	local storeButton = button(
		gui,
		"Store (P)",
		UDim2.fromOffset(130, 118),
		UDim2.fromOffset(106, 26),
		Color3.fromRGB(170, 110, 40),
		true,
		function() end
	)
	storeButton.ZIndex = 4

	local function describe(key: string, data: any): (string, boolean, string)
		-- Mengembalikan (keterangan status, tombol beli aktif, teks tombol)
		local product = Products.get(key)
		local mon = data.monetization
		local now = os.time()
		if MonetizationData.Deferred[key] then
			return MonetizationData.Deferred[key], false, "Soon"
		end
		if product.robloxId == 0 and not RunService:IsStudio() then
			return "Coming soon", false, "Soon"
		end
		if product.kind == "gamepass" then
			if mon.passes[key] == true then
				return "Owned", false, "Owned"
			end
			return product.description, true, "Buy"
		end
		local status = product.description
		if key == "DoubleQi" then
			status = remainingText(mon.boosts.doubleQiUntil, now) or status
		elseif key == "LuckPotion" then
			status = remainingText(mon.boosts.luckUntil, now) or status
		elseif key == "RunPotion" then
			status = remainingText(mon.boosts.runUntil, now) or status
		elseif key == "ProtectTalisman" then
			status = `{product.description} (you have {mon.talismans.protect})`
		elseif key == "AntiFailTalisman" then
			status = `{product.description} (you have {mon.talismans.antiFail})`
		elseif MonetizationData.StonePacks[key] then
			status = `+{NumberFormat.compact(MonetizationData.StonePacks[key])} Spirit Stones`
		end
		local ok =
			ProductMath.canGrant(data, key, if key == "CallPhenomenon" then "aurora" else nil, now)
		return status, ok, if ok then "Buy" else "Not now"
	end

	local function rebuild()
		local data = GardenState.data
		if data == nil or data.monetization == nil then
			return
		end
		local mon = data.monetization
		-- Sebelum atribut ada (belum diketahui) dianggap dibatasi, sama seperti server.
		local restricted = localPlayer:GetAttribute("PaidRandomRestricted") ~= false
		local now = os.time()

		local parts: { string } = { tostring(restricted), tostring(RunService:IsStudio()) }
		for key, owned in mon.passes do
			table.insert(parts, `p{key}{owned}`)
		end
		table.insert(
			parts,
			`b{mon.boosts.doubleQiUntil > now}:{mon.boosts.luckUntil > now}:{mon.boosts.runUntil > now}`
		)
		table.insert(
			parts,
			`cr{mon.credits.finish}:{mon.credits.finishAll}:{mon.credits.retry}:{mon.credits.call}`
		)
		table.insert(parts, `t{mon.talismans.protect}:{mon.talismans.antiFail}`)
		table.insert(parts, `s{data.spiritStones}`)
		for key in mon.cosmetics.owned do
			table.insert(parts, `co{key}`)
		end
		table.insert(parts, `ce{mon.cosmetics.aura}:{mon.cosmetics.title}`)
		for _, bucket in { data.plots, data.furnace, data.hatchery } do
			for key, entry in bucket do
				table.insert(parts, `{key}{entry.readyAt > now}`)
			end
		end
		table.insert(parts, `cd{data.breakthroughReadyAt > now}`)
		table.sort(parts)
		local signature = table.concat(parts, ";")
		if signature == lastSignature then
			return
		end
		lastSignature = signature
		UiKit.clearList(list)
		table.clear(boostLabels)
		subtitle.Text = "Robux buys time and style - never cultivation tiers."
		local order = 1

		for _, section in SECTIONS do
			sectionHeader(list, section.title, order)
			order += 1
			for _, key in section.keys do
				local product = Products.ByKey[key]
				if product == nil then
					continue
				end
				if ProductMath.isPaidRandom(key) and restricted then
					continue -- kebijakan: disembunyikan untuk pemain yang dibatasi
				end
				local status, enabled, buttonText = describe(key, data)
				local creditField = ProductMath.creditField(key)
				local creditCount = if creditField then (mon.credits :: any)[creditField] else 0
				if creditCount > 0 then
					status = `{status} - you have {creditCount} free credit(s)`
					enabled = true
					buttonText = "Use credit"
				end
				local r = row(
					list,
					order,
					if product.kind == "gamepass"
						then Color3.fromRGB(255, 190, 80)
						else Color3.fromRGB(130, 120, 190)
				)
				label(
					r,
					product.name,
					UDim2.fromOffset(16, 4),
					UDim2.new(1, -130, 0, 20),
					14,
					TEXT,
					true
				)
				local statusLabel = label(
					r,
					status,
					UDim2.fromOffset(16, 24),
					UDim2.new(1, -130, 0, 18),
					12,
					MUTED,
					false
				)
				local boostField = BOOST_FIELDS[key]
				if boostField then
					table.insert(boostLabels, {
						label = statusLabel,
						field = boostField,
						base = Products.get(key).description,
					})
				end
				button(
					r,
					buttonText,
					UDim2.new(1, -112, 0.5, -14),
					UDim2.fromOffset(100, 28),
					Color3.fromRGB(170, 110, 40),
					enabled,
					function()
						Remotes.event("PromptPurchase"):FireServer(key, nil)
					end
				)
				order += 1
				if key == "RefillNest" then
					-- "Panggil fenomena": satu tombol per fenomena bermutasi (berlaku se-server)
					local pr = row(list, order, Color3.fromRGB(130, 200, 255))
					label(
						pr,
						"Call Phenomenon (whole server)",
						UDim2.fromOffset(16, 2),
						UDim2.new(1, -16, 0, 18),
						13,
						TEXT,
						true
					)
					local x = 16
					for _, ph in Phenomena.List do
						if ph.mutationId ~= nil then
							button(
								pr,
								ph.name,
								UDim2.fromOffset(x, 22),
								UDim2.fromOffset(92, 20),
								Color3.fromRGB(70, 110, 170),
								true,
								function()
									Remotes.event("PromptPurchase")
										:FireServer("CallPhenomenon", ph.id)
								end
							)
							x += 96
						end
					end
					order += 1
				end
			end
		end

		-- Kosmetik: murni gaya (warna aura dan gelar di atas kepala)
		sectionHeader(list, "Cosmetics (style only)", order)
		order += 1
		local function cosmeticRow(
			kind: string,
			id: string,
			title: string,
			productKey: string?,
			accent: Color3
		)
			local product = if productKey then Products.ByKey[productKey] else nil
			local owned = mon.cosmetics.owned[`{kind}:{id}`] == true
			if product == nil and not owned then
				return -- hadiah realm yang belum dimiliki tidak dijual di sini
			end
			local equipped = (if kind == "aura" then mon.cosmetics.aura else mon.cosmetics.title)
				== id
			local r = row(list, order, accent)
			label(r, title, UDim2.fromOffset(16, 4), UDim2.new(1, -130, 0, 20), 14, TEXT, true)
			local status = if equipped
				then "Equipped"
				elseif owned then "Owned"
				elseif product then product.description
				else "Secret Realm reward"
			label(r, status, UDim2.fromOffset(16, 24), UDim2.new(1, -130, 0, 18), 12, MUTED, false)
			if owned then
				button(
					r,
					if equipped then "Unequip" else "Equip",
					UDim2.new(1, -112, 0.5, -14),
					UDim2.fromOffset(100, 28),
					Color3.fromRGB(70, 130, 90),
					true,
					function()
						Remotes.event("EquipCosmetic")
							:FireServer(kind, if equipped then nil else id)
					end
				)
			elseif product and productKey then
				local available = product.robloxId ~= 0 or RunService:IsStudio()
				button(
					r,
					if available then "Buy" else "Soon",
					UDim2.new(1, -112, 0.5, -14),
					UDim2.fromOffset(100, 28),
					Color3.fromRGB(170, 110, 40),
					available,
					function()
						Remotes.event("PromptPurchase"):FireServer(productKey, nil)
					end
				)
			end
			order += 1
		end
		for _, aura in Cosmetics.AuraColors do
			cosmeticRow("aura", aura.id, aura.name, aura.productKey, Color3.fromHex(aura.color))
		end
		for _, titleData in Cosmetics.Titles do
			cosmeticRow(
				"title",
				titleData.id,
				titleData.text,
				titleData.productKey,
				Color3.fromRGB(255, 220, 150)
			)
		end

		-- Peluang ukuran (produk acak berbayar harus menampilkan peluang)
		if not restricted then
			sectionHeader(
				list,
				"Seed size odds (shown because Stones and luck affect random sizes)",
				order
			)
			order += 1
			local luck = ProductMath.luckBoost(mon, now)
			local odds = GardenMath.sizeOddsPercent(luck)
			local texts = {}
			for _, entry in odds do
				table.insert(
					texts,
					`{Sizes.get(entry.sizeId).name} {string.format("%.1f", entry.percent)}%`
				)
			end
			local r = row(list, order, Color3.fromRGB(150, 150, 170))
			r.Size = UDim2.new(1, -8, 0, 46)
			label(
				r,
				table.concat(texts, "  "),
				UDim2.fromOffset(16, 0),
				UDim2.new(1, -24, 1, 0),
				12,
				MUTED,
				false
			).TextWrapped =
				true
			order += 1
		else
			label(
				list,
				"Random-outcome products are unavailable for your account.",
				UDim2.new(),
				UDim2.new(1, -8, 0, 22),
				12,
				MUTED,
				false
			).LayoutOrder =
				order
		end
	end

	-- Tiap detik: teks sisa waktu boost diperbarui di tempat; rebuild hanya bila status berubah (mis. boost/timer habis).
	task.spawn(function()
		while true do
			task.wait(1)
			if frame.Visible then
				local data = GardenState.data
				if data and data.monetization then
					local now = os.time()
					for _, entry in boostLabels do
						local untilTime = (data.monetization.boosts :: any)[entry.field]
						entry.label.Text = if untilTime > now
							then `active {NumberFormat.clock(math.ceil(untilTime - now))}`
							else entry.base
					end
				end
				rebuild()
			end
		end
	end)

	local function toggle()
		for _, name in
			{
				"Bag",
				"Shop",
				"Furnace",
				"Hatchery",
				"Quests",
				"Ranking",
				"Realm",
				"Season",
				"Elder",
			}
		do
			local other = gui:FindFirstChild(name)
			if other and other:IsA("Frame") then
				other.Visible = false
			end
		end
		frame.Visible = not frame.Visible
		if frame.Visible then
			lastSignature = ""
			rebuild()
		end
	end
	storeButton.Activated:Connect(toggle)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.P then
			toggle()
		end
	end)
	GardenState.onChanged(function()
		if frame.Visible then
			rebuild()
		end
	end)
	localPlayer:GetAttributeChangedSignal("PaidRandomRestricted"):Connect(function()
		lastSignature = ""
		if frame.Visible then
			rebuild()
		end
	end)
end

return StoreUi
