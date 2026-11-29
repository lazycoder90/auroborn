--!strict
-- Panel Elder (tombol K): hanya tampil bila server menandai pemain sebagai admin (atribut "IsElder"). Server TETAP memeriksa
-- admin dan memvalidasi setiap aksi; panel ini hanya mengirim niat.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Phenomena = require(Shared:WaitForChild("Data"):WaitForChild("Phenomena"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local UiKit = require(script.Parent.UiKit)

local button, label, row, sectionHeader = UiKit.button, UiKit.label, UiKit.row, UiKit.sectionHeader
local TEXT, MUTED = UiKit.TEXT, UiKit.MUTED

local ElderUi = {}

local localPlayer = Players.LocalPlayer

local function textBox(
	parent: Instance,
	position: UDim2,
	size: UDim2,
	placeholder: string,
	default: string
): TextBox
	local box = UiKit.create("TextBox", {
		Position = position,
		Size = size,
		BackgroundColor3 = Color3.fromRGB(24, 22, 40),
		Font = Enum.Font.Gotham,
		TextSize = 13,
		TextColor3 = TEXT,
		PlaceholderText = placeholder,
		PlaceholderColor3 = MUTED,
		Text = default,
		ClearTextOnFocus = false,
		ZIndex = 9,
	}, parent)
	UiKit.create("UICorner", { CornerRadius = UDim.new(0, 6) }, box)
	return box
end

function ElderUi.start()
	local gui = localPlayer:WaitForChild("PlayerGui"):WaitForChild("GardenUi") :: ScreenGui
	local frame, list, _, subtitle =
		UiKit.panelFrame(gui, "Elder", Vector2.new(560, 560), "Elder Panel")
	subtitle.Text = "Admin tools. Every action is checked and logged by the server."

	local selectedUserId: number? = nil
	local selectedLabel: TextLabel? = nil
	local playerRows: { Instance } = {}
	local playerStrip: Frame? = nil

	local toggleButton = button(
		gui,
		"Elder (K)",
		UDim2.fromOffset(244, 118),
		UDim2.fromOffset(106, 26),
		Color3.fromRGB(150, 50, 70),
		true,
		function() end
	)
	toggleButton.ZIndex = 4
	toggleButton.Visible = false

	local function send(action: string, args: { [string]: any }?)
		Remotes.event("ElderAction"):FireServer(action, args)
	end

	local amountBox: TextBox, seedBox: TextBox, announceBox: TextBox, reasonBox: TextBox

	local function target(): number?
		return selectedUserId
	end

	local function refreshPlayers()
		local strip = playerStrip
		if strip == nil then
			return
		end
		for _, instance in playerRows do
			instance:Destroy()
		end
		table.clear(playerRows)
		local x = 0
		for _, player in Players:GetPlayers() do
			local b = button(
				strip,
				player.DisplayName,
				UDim2.fromOffset(x, 0),
				UDim2.fromOffset(120, 24),
				if selectedUserId == player.UserId
					then Color3.fromRGB(80, 150, 90)
					else Color3.fromRGB(70, 70, 110),
				true,
				function()
					selectedUserId = player.UserId
					if selectedLabel then
						selectedLabel.Text = `Target: {player.DisplayName}`
					end
					refreshPlayers()
				end
			)
			table.insert(playerRows, b)
			x += 124
		end
	end

	local function build()
		UiKit.clearList(list)
		local order = 1

		sectionHeader(list, "Target player", order)
		order += 1
		local strip = UiKit.create("Frame", {
			Name = "PlayerStrip",
			Size = UDim2.new(1, -8, 0, 28),
			BackgroundTransparency = 1,
			LayoutOrder = order,
			ZIndex = 7,
		}, list)
		playerStrip = strip
		order += 1
		local targetLabel =
			label(list, "Target: (none)", UDim2.new(), UDim2.new(1, -8, 0, 20), 13, MUTED, false)
		targetLabel.LayoutOrder = order
		selectedLabel = targetLabel
		order += 1

		sectionHeader(list, "Help a player", order)
		order += 1
		local r = row(list, order, Color3.fromRGB(190, 120, 120))
		r.Size = UDim2.new(1, -8, 0, 118)
		amountBox = textBox(r, UDim2.fromOffset(16, 8), UDim2.fromOffset(110, 26), "amount", "1000")
		seedBox =
			textBox(r, UDim2.fromOffset(136, 8), UDim2.fromOffset(150, 26), "herb id", "moonleaf")
		local function giveButton(text: string, x: number, y: number, w: number, fn: () -> ())
			button(
				r,
				text,
				UDim2.fromOffset(x, y),
				UDim2.fromOffset(w, 26),
				Color3.fromRGB(110, 90, 160),
				true,
				fn
			)
		end
		giveButton("Give Qi", 16, 42, 80, function()
			local id = target()
			if id then
				send("giveQi", { userId = id, amount = tonumber(amountBox.Text) })
			end
		end)
		giveButton("Give Stones", 102, 42, 100, function()
			local id = target()
			if id then
				send("giveStones", { userId = id, amount = tonumber(amountBox.Text) })
			end
		end)
		giveButton("Give Seeds", 208, 42, 100, function()
			local id = target()
			if id then
				send(
					"giveSeed",
					{ userId = id, id = seedBox.Text, amount = tonumber(amountBox.Text) }
				)
			end
		end)
		giveButton("Chicken Egg", 314, 42, 100, function()
			local id = target()
			if id then
				send("giveEgg", { userId = id, beastId = "spirit_chicken", rarity = 1, sizeId = 3 })
			end
		end)
		giveButton("Wolf Egg", 420, 42, 90, function()
			local id = target()
			if id then
				send("giveEgg", { userId = id, beastId = "spirit_wolf", rarity = 1, sizeId = 3 })
			end
		end)
		reasonBox = textBox(
			r,
			UDim2.fromOffset(16, 80),
			UDim2.fromOffset(300, 26),
			"kick reason (optional)",
			""
		)
		button(
			r,
			"Kick",
			UDim2.fromOffset(326, 80),
			UDim2.fromOffset(90, 26),
			Color3.fromRGB(170, 60, 70),
			true,
			function()
				local id = target()
				if id then
					send(
						"kick",
						{ userId = id, text = if reasonBox.Text ~= "" then reasonBox.Text else nil }
					)
				end
			end
		)
		order += 1

		sectionHeader(list, "World", order)
		order += 1
		local w = row(list, order, Color3.fromRGB(130, 200, 255))
		w.Size = UDim2.new(1, -8, 0, 96)
		label(
			w,
			"Summon a phenomenon (whole server)",
			UDim2.fromOffset(16, 2),
			UDim2.new(1, -16, 0, 18),
			13,
			TEXT,
			true
		)
		local x = 16
		for _, ph in Phenomena.List do
			button(
				w,
				ph.name,
				UDim2.fromOffset(x, 22),
				UDim2.fromOffset(86, 22),
				Color3.fromRGB(70, 110, 170),
				true,
				function()
					send("phenomenon", { id = ph.id })
				end
			)
			x += 90
			if x > 440 then
				x = 16
			end
		end
		button(
			w,
			"Refill nests",
			UDim2.fromOffset(16, 62),
			UDim2.fromOffset(110, 26),
			Color3.fromRGB(80, 130, 90),
			true,
			function()
				send("refillNests", nil)
			end
		)
		button(
			w,
			"Restock shop",
			UDim2.fromOffset(132, 62),
			UDim2.fromOffset(110, 26),
			Color3.fromRGB(80, 130, 90),
			true,
			function()
				send("restockShop", nil)
			end
		)
		order += 1

		sectionHeader(list, "Announcement", order)
		order += 1
		local a = row(list, order, Color3.fromRGB(255, 200, 120))
		announceBox = textBox(
			a,
			UDim2.fromOffset(16, 10),
			UDim2.new(1, -130, 0, 26),
			"message to all players (max 120)",
			""
		)
		button(
			a,
			"Send",
			UDim2.new(1, -104, 0, 10),
			UDim2.fromOffset(90, 26),
			Color3.fromRGB(170, 110, 40),
			true,
			function()
				send("announce", { text = announceBox.Text })
				announceBox.Text = ""
			end
		)
		order += 1

		sectionHeader(list, "Cultivation King", order)
		order += 1
		local kingRow = row(list, order, Color3.fromRGB(255, 200, 70))
		kingRow.Size = UDim2.new(1, -8, 0, 44)
		label(
			kingRow,
			"Confirm the pending monthly winner (auto-confirms after 48h).",
			UDim2.fromOffset(16, 2),
			UDim2.new(1, -150, 0, 18),
			12,
			MUTED,
			false
		)
		button(
			kingRow,
			"Confirm winner",
			UDim2.fromOffset(16, 18),
			UDim2.fromOffset(130, 22),
			Color3.fromRGB(170, 130, 40),
			true,
			function()
				send("kingConfirm", nil)
			end
		)
		order += 1
		-- Pemenang yang masih menunggu: diskualifikasi bila dicurigai curang.
		task.spawn(function()
			local info = Remotes.func("GetKingBoard"):InvokeServer()
			if info == nil or info.pending == nil or not frame.Visible then
				return
			end
			local y = 0
			label(
				kingRow,
				`Pending: {info.pending.label}`,
				UDim2.fromOffset(160, 18),
				UDim2.fromOffset(200, 22),
				12,
				TEXT,
				true
			)
			for i, entry in info.pending.standing do
				if i > 3 then
					break
				end
				local pr = row(list, 1000 + i, Color3.fromRGB(190, 120, 120))
				pr.Size = UDim2.new(1, -8, 0, 32)
				label(
					pr,
					`#{i} {entry.name} - {entry.qi} Qi`,
					UDim2.fromOffset(16, 0),
					UDim2.new(1, -140, 1, 0),
					13,
					TEXT,
					false
				)
				button(
					pr,
					"Disqualify",
					UDim2.new(1, -110, 0.5, -12),
					UDim2.fromOffset(96, 24),
					Color3.fromRGB(170, 60, 70),
					true,
					function()
						send("kingDisqualify", { userId = entry.userId })
					end
				)
				y += 1
			end
		end)
		refreshPlayers()
	end

	local function toggle()
		if localPlayer:GetAttribute("IsElder") ~= true then
			return
		end
		for _, name in
			{
				"Bag",
				"Shop",
				"Furnace",
				"Hatchery",
				"Quests",
				"Store",
				"Ranking",
				"Realm",
				"Season",
				"Training",
				"Album",
			}
		do
			local other = gui:FindFirstChild(name)
			if other and other:IsA("Frame") then
				other.Visible = false
			end
		end
		frame.Visible = not frame.Visible
		if frame.Visible then
			build()
		end
	end

	toggleButton.Activated:Connect(toggle)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.K then
			toggle()
		end
	end)
	local function updateVisibility()
		toggleButton.Visible = localPlayer:GetAttribute("IsElder") == true
		if not toggleButton.Visible then
			frame.Visible = false
		end
	end
	localPlayer:GetAttributeChangedSignal("IsElder"):Connect(updateVisibility)
	updateVisibility()
	Players.PlayerAdded:Connect(function()
		if frame.Visible then
			refreshPlayers()
		end
	end)
	Players.PlayerRemoving:Connect(function()
		task.defer(function()
			if frame.Visible then
				refreshPlayers()
			end
		end)
	end)
end

return ElderUi
