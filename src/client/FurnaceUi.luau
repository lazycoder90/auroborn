--!strict
-- Panel Tungku Pil: slot (status/ambil), seduh Pil Qi dari herbal di tas, seduh Pil Terobosan.
-- Hanya tampilan: server memvalidasi semuanya. Daftar dibangun ulang hanya bila ringkasannya berubah;
-- hitung mundur diperbarui di tempat supaya klik tidak hilang karena panel dibangun ulang.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FurnaceActions = require(Shared:WaitForChild("FurnaceActions"))
local FurnaceData = require(Shared:WaitForChild("Data"):WaitForChild("Furnace"))
local FurnaceMath = require(Shared:WaitForChild("FurnaceMath"))
local ProductMath = require(Shared:WaitForChild("ProductMath"))
local UpgradeMath = require(Shared:WaitForChild("UpgradeMath"))
local ItemKey = require(Shared:WaitForChild("ItemKey"))
local NumberFormat = require(Shared:WaitForChild("Util"):WaitForChild("NumberFormat"))
local Rarities = require(Shared:WaitForChild("Data"):WaitForChild("Rarities"))
local Realms = require(Shared:WaitForChild("Data"):WaitForChild("Realms"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Sizes = require(Shared:WaitForChild("Data"):WaitForChild("Sizes"))
local Herbs = require(Shared:WaitForChild("Data"):WaitForChild("Herbs"))
local Mutations = require(Shared:WaitForChild("Data"):WaitForChild("Mutations"))
local FurnaceVisuals = require(script.Parent.FurnaceVisuals)
local GardenState = require(script.Parent.GardenState)
local UiKit = require(script.Parent.UiKit)
local UpgradeRows = require(script.Parent.UpgradeRows)
local Theme = UiKit.Theme

local button, label, row, sectionHeader = UiKit.button, UiKit.label, UiKit.row, UiKit.sectionHeader
local TEXT, MUTED = UiKit.TEXT, UiKit.MUTED

local FurnaceUi = {}

local function describeHerb(key: string): (string, number)
	local parsed = ItemKey.parse(key)
	if parsed == nil then
		return key, 0
	end
	local herb = Herbs.get(parsed.herbId)
	local name = `{Sizes.get(parsed.sizeId).name} {herb.name}`
	if parsed.mutationId then
		name = `{Mutations.get(parsed.mutationId).name} {name}`
	end
	return name, FurnaceMath.qiPillValue(parsed.herbId, parsed.sizeId, parsed.mutationId)
end

function FurnaceUi.start()
	local gui = Players.LocalPlayer:WaitForChild("PlayerGui"):WaitForChild("GardenUi") :: ScreenGui
	local frame, list, _, subtitle =
		UiKit.panelFrame(gui, "Furnace", Vector2.new(540, 470), "Alchemy Furnace")
	local lastSignature = ""
	local countdowns: { { label: TextLabel, readyAt: number } } = {}

	local function brewButton(
		parent: Instance,
		text: string,
		slot: number,
		kind: string,
		itemKey: string?,
		count: number?
	)
		button(
			parent,
			text,
			UDim2.new(1, -112, 0.5, -14),
			UDim2.fromOffset(100, 28),
			Theme.warn,
			true,
			function()
				Remotes.event("FurnaceBrew"):FireServer(slot, kind, itemKey, count)
			end
		)
	end

	local function rebuild()
		local data = GardenState.data
		if data == nil then
			return
		end
		local capacity = FurnaceMath.slotCapacity(
			data.tier,
			UpgradeMath.level(data, "furnace"),
			ProductMath.hasPass(data.monetization, "ExtraSlots")
		)
		local brews: { [string]: FurnaceActions.Brew } = data.furnace or {}
		local now = workspace:GetServerTimeNow()

		-- Ringkasan: hanya status (kosong/menyeduh/siap), bukan detik, supaya tidak dibangun tiap detik.
		local parts: { string } = { `t{data.tier}`, `c{capacity}` }
		for slot = 1, FurnaceData.MaxSlots do
			local brew = brews[tostring(slot)]
			if brew then
				table.insert(parts, `s{slot}={brew.output}@{brew.readyAt}:{now >= brew.readyAt}`)
			end
		end
		for key, n in data.herbs do
			table.insert(parts, `h{key}={n}`)
		end
		table.insert(parts, `bt={data.pills[FurnaceMath.BREAKTHROUGH_KEY] or 0}`)
		local _, nextLevel = UpgradeMath.nextLevel(data, "furnace")
		table.insert(
			parts,
			`u={UpgradeMath.level(data, "furnace")}:{nextLevel ~= nil and data.tier >= nextLevel.minTier and data.spiritStones >= nextLevel.cost}`
		)
		table.sort(parts)
		local signature = table.concat(parts, ";")
		if signature == lastSignature then
			return
		end
		lastSignature = signature
		UiKit.clearList(list)
		table.clear(countdowns)

		subtitle.Text = if capacity == 0
			then "Unlocks at Qi Gathering (tier 2)."
			else `{capacity} slot(s). Brewing continues while you are away.`
		local order = 1

		if capacity == 0 then
			label(
				list,
				"Break through to Qi Gathering to unlock your furnace.",
				UDim2.new(),
				UDim2.new(1, -8, 0, 24),
				14,
				MUTED,
				false
			).LayoutOrder =
				order
			return
		end

		sectionHeader(list, "Slots", order)
		order += 1
		local freeSlot: number? = nil
		local brewingBt = false
		for _, brew in brews do
			if brew.kind == "breakthrough" then
				brewingBt = true
			end
		end
		-- Slot di atas kapasitas tetap tampil bila masih berisi seduhan (mis. setelah tingkat turun lewat debug).
		for slot = 1, FurnaceData.MaxSlots do
			local brew = brews[tostring(slot)]
			if slot > capacity and brew == nil then
				continue
			end
			local r = row(list, order, Theme.warnText)
			if brew == nil then
				freeSlot = freeSlot or slot
				label(
					r,
					`Slot {slot}: empty`,
					UDim2.fromOffset(16, 0),
					UDim2.new(1, -24, 1, 0),
					14,
					MUTED,
					false
				)
			else
				local info = FurnaceMath.parsePillKey(brew.output)
				local qi = if info and info.qi then info.qi else 0
				local title = if brew.kind == "breakthrough"
					then "Breakthrough Pill"
					else `Qi Pill (+{NumberFormat.compact(qi)}){if brew.count
						then ` x{brew.count}`
						else ""}`
				label(
					r,
					`Slot {slot}: {title}`,
					UDim2.fromOffset(16, 4),
					UDim2.new(1, -130, 0, 20),
					14,
					TEXT,
					true
				)
				local status = label(
					r,
					"",
					UDim2.fromOffset(16, 24),
					UDim2.new(1, -130, 0, 18),
					12,
					MUTED,
					false
				)
				table.insert(countdowns, { label = status, readyAt = brew.readyAt })
				if now >= brew.readyAt then
					button(
						r,
						"Collect",
						UDim2.new(1, -112, 0.5, -14),
						UDim2.fromOffset(100, 28),
						Theme.success,
						true,
						function()
							Remotes.event("FurnaceCollect"):FireServer(slot)
						end
					)
				elseif (brew.count or 1) <= 1 then
					button(
						r,
						"Finish (R$)",
						UDim2.new(1, -112, 0.5, -14),
						UDim2.fromOffset(100, 28),
						Theme.warn,
						true,
						function()
							Remotes.event("PromptPurchase")
								:FireServer("FinishTimer", { kind = "furnace", slot = slot })
						end
					)
				end
			end
			order += 1
		end

		local tierInfo = Realms.getTier(data.tier)
		sectionHeader(list, "Breakthrough Pill", order)
		order += 1
		local recipe = FurnaceMath.breakthroughRecipe(data.tier)
		local r = row(list, order, Theme.gold)
		if recipe then
			local rarityName = Rarities.get(recipe.rarity).name
			label(
				r,
				`{recipe.count} x {rarityName} herbs -> pill ({NumberFormat.clock(
					recipe.brewSeconds
				)})`,
				UDim2.fromOffset(16, 4),
				UDim2.new(1, -130, 0, 20),
				14,
				TEXT,
				true
			)
			label(
				r,
				`For leaving {tierInfo.name}. Holding: {data.pills[FurnaceMath.BREAKTHROUGH_KEY] or 0}/1, you have {FurnaceActions.countHerbsOfRarity(
					data,
					recipe.rarity
				)}`,
				UDim2.fromOffset(16, 24),
				UDim2.new(1, -130, 0, 18),
				12,
				MUTED,
				false
			)
			local holding = (data.pills[FurnaceMath.BREAKTHROUGH_KEY] or 0) > 0
			local enough = FurnaceActions.countHerbsOfRarity(data, recipe.rarity) >= recipe.count
			if freeSlot and not holding and not brewingBt and enough then
				brewButton(r, "Brew", freeSlot, "breakthrough", nil, nil)
			end
		else
			label(
				r,
				"No recipe at this tier.",
				UDim2.fromOffset(16, 0),
				UDim2.new(1, -24, 1, 0),
				14,
				MUTED,
				false
			)
		end
		order += 1

		sectionHeader(list, "Brew a Qi Pill (from your herbs)", order)
		order += 1
		local keys: { string } = {}
		for key, n in data.herbs do
			if n > 0 and ItemKey.parse(key) then
				table.insert(keys, key)
			end
		end
		table.sort(keys)
		for _, key in keys do
			local parsed = ItemKey.parse(key)
			if parsed then
				local name, qi = describeHerb(key)
				local hr = row(list, order, UiKit.rarityColor(parsed.herbId))
				-- Borongan (upgrade tungku): satu slot memproses beberapa herbal sejenis sekaligus.
				local batch = UpgradeMath.furnaceBatch(data)
				local speed = ProductMath.timerSpeed(data.monetization)
					* UpgradeMath.speed(data, "furnace")
				local canBatch = freeSlot ~= nil and batch > 1 and (data.herbs[key] or 0) >= batch
				local labelWidth = if canBatch then -236 else -130
				label(
					hr,
					`{name}  x{data.herbs[key]}`,
					UDim2.fromOffset(16, 4),
					UDim2.new(1, labelWidth, 0, 20),
					14,
					TEXT,
					true
				)
				label(
					hr,
					`-> +{NumberFormat.compact(qi)} Qi, {NumberFormat.clock(
						FurnaceMath.brewSeconds(parsed.herbId, parsed.sizeId, speed)
					)}{if canBatch
						then ` (x{batch}: {NumberFormat.clock(
							FurnaceMath.brewSeconds(parsed.herbId, parsed.sizeId, speed, batch)
						)})`
						else ""}`,
					UDim2.fromOffset(16, 24),
					UDim2.new(1, labelWidth, 0, 18),
					12,
					MUTED,
					false
				)
				if freeSlot then
					brewButton(hr, "Brew", freeSlot, "qi", key, nil)
				end
				if canBatch and freeSlot then
					local target = freeSlot
					button(
						hr,
						`Brew x{batch}`,
						UDim2.new(1, -218, 0.5, -14),
						UDim2.fromOffset(100, 28),
						Theme.warn,
						true,
						function()
							Remotes.event("FurnaceBrew"):FireServer(target, "qi", key, batch)
						end
					)
				end
				order += 1
			end
		end
		if #keys == 0 then
			label(
				list,
				"No herbs. Harvest some from your garden.",
				UDim2.new(),
				UDim2.new(1, -8, 0, 22),
				13,
				MUTED,
				false
			).LayoutOrder =
				order
			order += 1
		end

		UpgradeRows.add(list, data, "furnace", order, nil)
	end

	-- Hitung mundur di tempat (tanpa membangun ulang daftar).
	task.spawn(function()
		while true do
			task.wait(0.5)
			if frame.Visible then
				local now = workspace:GetServerTimeNow()
				local flip = false
				for _, entry in countdowns do
					local left = entry.readyAt - now
					if left <= 0 then
						entry.label.Text = "Ready!"
						flip = true
					else
						entry.label.Text = `Ready in {NumberFormat.clock(math.ceil(left))}`
					end
				end
				if flip then
					rebuild() -- status berubah menjadi siap: tampilkan tombol Collect
				end
			end
		end
	end)

	GardenState.onChanged(function()
		if frame.Visible then
			rebuild()
		end
	end)
	FurnaceVisuals.handlers.Open = function()
		UiKit.show(frame)
		lastSignature = ""
		rebuild()
	end
end

return FurnaceUi
