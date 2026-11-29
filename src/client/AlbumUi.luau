--!strict
-- Panel Album (tombol J): tiga halaman (Herb, Beast, Cosmetics) dan tonggak hadiah. Hanya tampilan: penemuan dicatat dan hadiah
-- diberikan server (GetAlbum / ClaimAlbum).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local NumberFormat = require(Shared:WaitForChild("Util"):WaitForChild("NumberFormat"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local UiKit = require(script.Parent.UiKit)

local button, label, row, sectionHeader = UiKit.button, UiKit.label, UiKit.row, UiKit.sectionHeader
local TEXT, MUTED = UiKit.TEXT, UiKit.MUTED

local AlbumUi = {}

local localPlayer = Players.LocalPlayer

local PAGE_NAMES: { [string]: string } =
	{ herbs = "Herbs", beasts = "Beasts", cosmetics = "Cosmetics" }
local REASONS: { [string]: string } = {
	already = "Already claimed.",
	not_reached = "Milestone not reached yet.",
	rate = "Slow down.",
}

function AlbumUi.start()
	local gui = localPlayer:WaitForChild("PlayerGui"):WaitForChild("GardenUi") :: ScreenGui
	local frame, list, _, subtitle =
		UiKit.panelFrame(gui, "Album", Vector2.new(560, 460), "Collection Album")
	local snapshot: any = nil
	local page = "herbs"
	local busy = false

	local albumButton = button(
		gui,
		"Album (J)",
		UDim2.fromOffset(788, 118),
		UDim2.fromOffset(100, 26),
		Color3.fromRGB(150, 110, 60),
		true,
		function() end
	)
	albumButton.ZIndex = 4

	local render: () -> ()

	local function claim(id: string)
		task.spawn(function()
			local ok, result = pcall(function()
				return Remotes.func("ClaimAlbum"):InvokeServer(id)
			end)
			if ok and type(result) == "table" then
				if result.ok and result.summary then
					snapshot = result.summary
				elseif not result.ok then
					subtitle.Text = REASONS[result.reason] or "Could not claim."
				end
				if frame.Visible then
					render()
				end
			end
		end)
	end

	render = function()
		local s = snapshot
		if s == nil then
			return
		end
		UiKit.clearList(list)
		local order = 1
		local totalFound, total = 0, 0
		for _, p in s.pages do
			totalFound += p.found
			total += p.total
		end
		subtitle.Text =
			`{totalFound}/{total} collected. Rewards: Spirit Stones once, plus the Collector title. No Qi.`

		local b = s.blessing
		if b then
			local merit = localPlayer:GetAttribute("Merit")
			local head = row(list, order, Color3.fromRGB(255, 225, 150))
			head.Size = UDim2.new(1, -8, 0, 78)
			label(
				head,
				`Senior Blessing - Merit {NumberFormat.compact(
					if type(merit) == "number" then merit else b.merit
				)} (today {b.dayMerit}/{b.dayCap})`,
				UDim2.fromOffset(16, 4),
				UDim2.new(1, -24, 0, 20),
				14,
				TEXT,
				true
			)
			label(
				head,
				`Tier {b.seniorTier}+: meditate within {b.radius} studs of a tier {b.noviceTier} or lower novice. They get +{math.floor(
					b.bonus * 100
				)}% Qi, you earn Merit.`,
				UDim2.fromOffset(16, 26),
				UDim2.new(1, -24, 0, 18),
				12,
				MUTED,
				false
			)
			local parts = {}
			for _, r in b.rewards do
				table.insert(
					parts,
					`{r.merit} Merit: {r.label}{if r.given then " (earned)" else ""}`
				)
			end
			label(
				head,
				table.concat(parts, "   |   "),
				UDim2.fromOffset(16, 50),
				UDim2.new(1, -24, 0, 20),
				12,
				MUTED,
				false
			)
			order += 1
		end

		local tabs = row(list, order, Color3.fromRGB(150, 110, 60))
		tabs.Size = UDim2.new(1, -8, 0, 38)
		local x = 12
		for _, p in s.pages do
			local selected = p.id == page
			button(
				tabs,
				`{PAGE_NAMES[p.id]} {p.found}/{p.total}`,
				UDim2.fromOffset(x, 6),
				UDim2.fromOffset(160, 26),
				if selected then Color3.fromRGB(150, 110, 60) else Color3.fromRGB(70, 70, 90),
				true,
				function()
					page = p.id
					render()
				end
			)
			x += 168
		end
		order += 1

		sectionHeader(list, "Milestones", order)
		order += 1
		for _, m in s.milestones do
			if m.page == page or m.page == "all" then
				local r = row(
					list,
					order,
					if m.claimed
						then Color3.fromRGB(120, 200, 140)
						else Color3.fromRGB(150, 110, 60)
				)
				r.Size = UDim2.new(1, -8, 0, 34)
				local what = if m.page == "all" then "every page" else PAGE_NAMES[m.page]
				label(
					r,
					`{m.percent}% of {what}: +{NumberFormat.compact(m.stones)} Stones{if m.title
						then ` + title "{m.title}"`
						else ""}`,
					UDim2.fromOffset(16, 7),
					UDim2.new(1, -130, 0, 20),
					13,
					if m.reached then TEXT else MUTED,
					false
				)
				if m.claimed then
					label(
						r,
						"Claimed",
						UDim2.new(1, -100, 0, 7),
						UDim2.fromOffset(84, 20),
						13,
						TEXT,
						true
					)
				else
					button(
						r,
						"Claim",
						UDim2.new(1, -100, 0, 4),
						UDim2.fromOffset(84, 26),
						Color3.fromRGB(60, 150, 100),
						m.reached,
						function()
							claim(m.id)
						end
					)
				end
				order += 1
			end
		end

		sectionHeader(list, PAGE_NAMES[page], order)
		order += 1
		for _, p in s.pages do
			if p.id == page then
				for _, e in p.entries do
					local r = row(
						list,
						order,
						if e.found
							then Color3.fromRGB(120, 200, 140)
							else Color3.fromRGB(90, 90, 110)
					)
					r.Size = UDim2.new(1, -8, 0, 26)
					label(
						r,
						if e.found then `[x] {e.label}` else `[ ] {e.label}`,
						UDim2.fromOffset(16, 3),
						UDim2.new(1, -24, 0, 20),
						13,
						if e.found then TEXT else MUTED,
						false
					)
					order += 1
				end
			end
		end
	end

	local function refresh()
		if busy then
			return
		end
		busy = true
		task.spawn(function()
			local ok, result = pcall(function()
				return Remotes.func("GetAlbum"):InvokeServer()
			end)
			busy = false
			if ok and result then
				snapshot = result
				if frame.Visible then
					render()
				end
			end
		end)
	end

	local function toggle()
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
				"Elder",
				"Training",
			}
		do
			local other = gui:FindFirstChild(name)
			if other and other:IsA("Frame") then
				other.Visible = false
			end
		end
		frame.Visible = not frame.Visible
		if frame.Visible then
			render()
			refresh()
		end
	end
	albumButton.Activated:Connect(toggle)
	localPlayer:GetAttributeChangedSignal("Merit"):Connect(function()
		if frame.Visible then
			render()
		end
	end)
	Remotes.event("ActionResult").OnClientEvent:Connect(function(result: any)
		if type(result) == "table" and result.action == "blessing_reward" then
			subtitle.Text = "New Merit reward earned! Check your cosmetics in the Store (P)."
			refresh()
		end
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.J then
			toggle()
		end
	end)
end

return AlbumUi
