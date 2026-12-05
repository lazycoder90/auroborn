--!strict
-- Altar tetas di pulau sendiri: label + prompt (E) di dunia, dan panel: slot (hitung mundur/ambil), telur di tas
-- (taruh ke altar), dan binatang yang dimiliki. Hanya tampilan: server memvalidasi semuanya.
-- Daftar dibangun ulang hanya saat ringkasannya berubah; hitung mundur diperbarui di tempat.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Data = Shared:WaitForChild("Data")
local Beasts = require(Data:WaitForChild("Beasts"))
local EggMath = require(Shared:WaitForChild("EggMath"))
local ProductMath = require(Shared:WaitForChild("ProductMath"))
local UpgradeMath = require(Shared:WaitForChild("UpgradeMath"))
local NestData = require(Data:WaitForChild("Nest"))
local NumberFormat = require(Shared:WaitForChild("Util"):WaitForChild("NumberFormat"))
local Rarities = require(Data:WaitForChild("Rarities"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Sizes = require(Data:WaitForChild("Sizes"))
local GardenState = require(script.Parent.GardenState)
local UpgradeRows = require(script.Parent.UpgradeRows)
local UiKit = require(script.Parent.UiKit)
local Theme = UiKit.Theme

local button, label, row, sectionHeader = UiKit.button, UiKit.label, UiKit.row, UiKit.sectionHeader
local TEXT, MUTED = UiKit.TEXT, UiKit.MUTED

local HatchUi = {}

local localPlayer = Players.LocalPlayer

local function describe(egg: { beastId: string, rarity: number, sizeId: number }): string
	return `{Sizes.get(egg.sizeId).name} {Rarities.get(egg.rarity).name} {Beasts.get(egg.beastId).name}`
end

local function rarityColor(rarity: number): Color3
	return Color3.fromHex(Rarities.get(rarity).color)
end

function HatchUi.start()
	local gui = localPlayer:WaitForChild("PlayerGui"):WaitForChild("GardenUi") :: ScreenGui
	local frame, list, _, subtitle =
		UiKit.panelFrame(gui, "Hatchery", Vector2.new(540, 480), "Hatching Altar")
	local lastSignature = ""
	local ownAltar: BasePart? = nil -- diisi loop altar di bawah; menutup panel saat pemain menjauh
	local countdowns: { { label: TextLabel, readyAt: number } } = {}

	local function rebuild()
		local data = GardenState.data
		if data == nil then
			return
		end
		local capacity = EggMath.hatchSlots(
			UpgradeMath.level(data, "altar"),
			ProductMath.hasPass(data.monetization, "ExtraSlots")
		)
		local hatchery = data.hatchery or {}
		local now = workspace:GetServerTimeNow()

		local parts: { string } =
			{ `t{capacity}`, `u{UpgradeMath.level(data, "altar")}`, `tier{data.tier}` }
		for key, inc in hatchery do
			table.insert(parts, `s{key}@{inc.readyAt}:{now >= inc.readyAt}`)
		end
		for i, egg in data.eggs or {} do
			table.insert(parts, `e{i}={egg.beastId}{egg.rarity}{egg.sizeId}`)
		end
		for i, beast in data.beasts or {} do
			table.insert(parts, `b{i}={beast.beastId}{beast.rarity}{beast.sizeId}`)
		end
		table.insert(parts, `c{data.companion or 0}`)
		table.sort(parts)
		local signature = table.concat(parts, ";")
		if signature == lastSignature then
			return
		end
		lastSignature = signature
		UiKit.clearList(list)
		table.clear(countdowns)

		local qps = 0
		for _, beast in data.beasts or {} do
			qps += EggMath.qiPerSecond(beast)
		end
		qps = EggMath.capQiPerSecond(qps, data.tier) -- sama dengan yang dibayar server
		subtitle.Text =
			`{capacity} slot(s) - your beasts give {string.format("%.2f", qps)} Qi/s while you play`
		local order = 1

		sectionHeader(list, "Altar slots", order)
		order += 1
		local freeSlot: number? = nil
		for slot = 1, math.max(capacity, NestData.HatchSlotsMax) do
			local inc = hatchery[tostring(slot)]
			if slot > capacity and inc == nil then
				continue
			end
			local r = row(list, order, Theme.infoText)
			if inc == nil then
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
				label(
					r,
					`Slot {slot}: {describe(inc.egg)} egg`,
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
				table.insert(countdowns, { label = status, readyAt = inc.readyAt })
				if now >= inc.readyAt and #(data.beasts or {}) < NestData.MaxBeasts then
					button(
						r,
						"Hatch",
						UDim2.new(1, -112, 0.5, -14),
						UDim2.fromOffset(100, 28),
						Theme.success,
						true,
						function()
							Remotes.event("HatchCollect"):FireServer(slot)
						end
					)
				elseif now < inc.readyAt then
					button(
						r,
						"Finish (R$)",
						UDim2.new(1, -112, 0.5, -14),
						UDim2.fromOffset(100, 28),
						Theme.warn,
						true,
						function()
							Remotes.event("PromptPurchase")
								:FireServer("FinishTimer", { kind = "hatch", slot = slot })
						end
					)
				end
			end
			order += 1
		end

		sectionHeader(list, `Eggs in bag ({#(data.eggs or {})}/{NestData.MaxEggs})`, order)
		order += 1
		for index, egg in data.eggs or {} do
			local r = row(list, order, rarityColor(egg.rarity))
			label(
				r,
				describe(egg),
				UDim2.fromOffset(16, 4),
				UDim2.new(1, -130, 0, 20),
				14,
				TEXT,
				true
			)
			label(
				r,
				`Hatches in {NumberFormat.clock(EggMath.hatchSeconds(egg))}, {string.format(
					"%.3f",
					EggMath.qiPerSecond(egg)
				)} Qi/s`,
				UDim2.fromOffset(16, 24),
				UDim2.new(1, -130, 0, 18),
				12,
				MUTED,
				false
			)
			if freeSlot then
				button(
					r,
					"Place",
					UDim2.new(1, -112, 0.5, -14),
					UDim2.fromOffset(100, 28),
					Theme.primary,
					true,
					function()
						Remotes.event("EggPlace"):FireServer(index, freeSlot)
					end
				)
			end
			order += 1
		end
		if #(data.eggs or {}) == 0 then
			label(
				list,
				"No eggs. Steal one from a nest in the hub area - run home before the guardian catches you!",
				UDim2.new(),
				UDim2.new(1, -8, 0, 36),
				13,
				MUTED,
				false
			).LayoutOrder =
				order
			order += 1
		end

		sectionHeader(list, `Beasts ({#(data.beasts or {})}/{NestData.MaxBeasts})`, order)
		order += 1
		local companion = data.companion or 0
		for index, beast in data.beasts or {} do
			local r = row(list, order, rarityColor(beast.rarity))
			label(
				r,
				describe(beast),
				UDim2.fromOffset(16, 4),
				UDim2.new(1, -130, 0, 20),
				14,
				TEXT,
				true
			)
			label(
				r,
				`{string.format("%.3f", EggMath.qiPerSecond(beast))} Qi/s`,
				UDim2.fromOffset(16, 24),
				UDim2.new(1, -130, 0, 18),
				12,
				MUTED,
				false
			)
			-- M15: pendamping yang mengikuti pemain (gaya saja, tanpa Qi tambahan).
			local active = companion == index
			button(
				r,
				if active then "Active" else "Companion",
				UDim2.new(1, -112, 0.5, -14),
				UDim2.fromOffset(100, 28),
				if active then Theme.success else Theme.accent,
				true,
				function()
					Remotes.event("SetCompanion"):FireServer(index)
				end
			)
			order += 1
		end

		-- Upgrade altar lewat ritual di kuil jalan peziarah (tombol ada di prompt kuil, bukan di sini).
		UpgradeRows.add(list, data, "altar", order, UpgradeRows.shrineName)
	end

	task.spawn(function()
		while true do
			task.wait(0.5)
			if frame.Visible then
				local root = localPlayer.Character
					and localPlayer.Character:FindFirstChild("HumanoidRootPart")
				local altarPart = ownAltar
				if
					root
					and root:IsA("BasePart")
					and altarPart
					and (root.Position - altarPart.Position).Magnitude > 40
				then
					frame.Visible = false -- menjauh dari altar: tutup (server menolak aksi dari jauh)
				end
				local now = workspace:GetServerTimeNow()
				local flip = false
				for _, entry in countdowns do
					local left = entry.readyAt - now
					if left <= 0 then
						entry.label.Text = "Ready!"
						flip = true
					else
						entry.label.Text = `Hatches in {NumberFormat.clock(math.ceil(left))}`
					end
				end
				if flip then
					rebuild()
				end
			end
		end
	end)

	GardenState.onChanged(function()
		if frame.Visible then
			rebuild()
		end
	end)

	local function open()
		UiKit.show(frame)
		lastSignature = ""
		rebuild()
	end

	-- Altar di dunia: label status + prompt hanya di pulau sendiri.
	type View = { part: BasePart, label: TextLabel, prompt: ProximityPrompt?, lastText: string }
	local views: { [BasePart]: View } = {}
	local function tryAdd(instance: Instance)
		if instance.Name ~= "Altar" or not instance:IsA("BasePart") or views[instance] ~= nil then
			return
		end
		local board = Instance.new("BillboardGui")
		board.Name = "AltarLabel"
		board.Size = UDim2.fromOffset(200, 56)
		board.StudsOffset = Vector3.new(0, 5.5, 0)
		board.MaxDistance = 70
		board.ResetOnSpawn = false
		board.Adornee = instance
		board.Parent = instance
		local text = Instance.new("TextLabel")
		text.Size = UDim2.fromScale(1, 1)
		text.BackgroundTransparency = 1
		text.Font = Enum.Font.GothamBold
		text.TextSize = 15
		text.TextColor3 = Theme.infoText
		text.TextStrokeTransparency = 0.4
		text.TextWrapped = true
		text.Parent = board
		views[instance] = { part = instance, label = text, prompt = nil, lastText = "" }
	end
	local world = workspace:WaitForChild("World")
	for _, descendant in world:GetDescendants() do
		tryAdd(descendant)
	end
	world.DescendantAdded:Connect(tryAdd)

	local accumulator = 0
	RunService.Heartbeat:Connect(function(dt)
		accumulator += dt
		if accumulator < 0.5 then
			return
		end
		accumulator = 0
		local now = workspace:GetServerTimeNow()
		for part, view in views do
			if part.Parent == nil then
				views[part] = nil
				continue
			end
			local own = part.Parent:GetAttribute("OwnerUserId") == localPlayer.UserId
			if own then
				ownAltar = part
			end
			local ready, busy, soonest = 0, 0, math.huge
			for slot = 1, NestData.HatchSlotsMax do
				local readyAt = part:GetAttribute(`S{slot}ReadyAt`)
				if type(readyAt) == "number" then
					if now >= readyAt then
						ready += 1
					else
						busy += 1
						soonest = math.min(soonest, readyAt - now)
					end
				end
			end
			local text = if ready > 0
				then `Hatching Altar\n{ready} ready - press E`
				elseif busy > 0 then `Hatching Altar\nIncubating... {NumberFormat.clock(
					math.ceil(soonest)
				)}`
				else "Hatching Altar\nPlace an egg - press E"
			if text ~= view.lastText then
				view.lastText = text
				view.label.Text = text
			end
			local existing = view.prompt
			if own and not existing then
				local prompt = Instance.new("ProximityPrompt")
				prompt.ActionText = "Use altar"
				prompt.ObjectText = "Hatching Altar"
				prompt.HoldDuration = 0
				prompt.MaxActivationDistance = 14
				prompt.RequiresLineOfSight = false
				prompt.KeyboardKeyCode = Enum.KeyCode.E
				prompt:SetAttribute("Kind", "Altar")
				prompt.Parent = part
				view.prompt = prompt
			elseif not own and existing then
				existing:Destroy()
				view.prompt = nil
			end
		end
	end)

	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, player: Player)
		if player == localPlayer and prompt:GetAttribute("Kind") == "Altar" then
			open()
		end
	end)
end

return HatchUi
