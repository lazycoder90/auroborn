--!strict
-- Panel Season Pass (tombol H): poin, tingkat, jalur gratis dan premium. Hanya tampilan: poin, klaim, dan hadiah diputuskan server.
-- Premium butuh game pass "SeasonPremium" (dibeli di Store, P).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Cosmetics = require(Shared:WaitForChild("Data"):WaitForChild("Cosmetics"))
local NumberFormat = require(Shared:WaitForChild("Util"):WaitForChild("NumberFormat"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local SeasonData = require(Shared:WaitForChild("Data"):WaitForChild("Season"))
local UiKit = require(script.Parent.UiKit)

local button, label, row, sectionHeader = UiKit.button, UiKit.label, UiKit.row, UiKit.sectionHeader
local TEXT, MUTED = UiKit.TEXT, UiKit.MUTED

local SeasonUi = {}

local localPlayer = Players.LocalPlayer

local REASONS: { [string]: string } = {
	no_season = "No season to claim from.",
	expired = "The claim period for that season has ended.",
	locked = "Reach that tier first.",
	premium_required = "That reward needs the Season Premium pass (Store, P).",
	already_claimed = "Already claimed.",
	bad_request = "That did not work.",
}

local function rewardText(reward: SeasonData.Reward): string
	local parts = {}
	if reward.stones then
		table.insert(parts, `{NumberFormat.compact(reward.stones)} Stones`)
	end
	if reward.seeds then
		for id, n in reward.seeds do
			table.insert(parts, `{n} {id} seeds`)
		end
	end
	if reward.cosmetic then
		local list: any = if reward.cosmetic.kind == "aura"
			then Cosmetics.AuraById
			else Cosmetics.TitleById
		local item = list[reward.cosmetic.id]
		table.insert(parts, if item then (item.name or item.text) else reward.cosmetic.id)
	end
	return table.concat(parts, " + ")
end

function SeasonUi.start()
	local gui = localPlayer:WaitForChild("PlayerGui"):WaitForChild("GardenUi") :: ScreenGui
	local frame, list, _, subtitle =
		UiKit.panelFrame(gui, "Season", Vector2.new(560, 440), "Season Pass")
	local snapshot: any = nil
	local busy = false

	local seasonButton = button(
		gui,
		"Season (H)",
		UDim2.fromOffset(576, 118),
		UDim2.fromOffset(100, 26),
		Color3.fromRGB(150, 90, 60),
		true,
		function() end
	)
	seasonButton.ZIndex = 4

	local toast = UiKit.create("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 148),
		Size = UDim2.fromOffset(520, 26),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		TextSize = 17,
		TextColor3 = Color3.fromRGB(255, 214, 160),
		TextStrokeTransparency = 0.4,
		Text = "",
		ZIndex = 20,
	}, gui)
	local toastToken = 0
	local function say(message: string, good: boolean?)
		toastToken += 1
		local token = toastToken
		toast.TextColor3 = if good == false
			then Color3.fromRGB(255, 140, 150)
			else Color3.fromRGB(255, 214, 160)
		toast.Text = message
		task.delay(3.2, function()
			if toastToken == token then
				toast.Text = ""
			end
		end)
	end

	local refresh: () -> ()
	local lastSignature = ""

	local function render()
		local s = snapshot
		if s == nil then
			return
		end
		local signature = `{s.points}|{s.premium}|{s.active}|{s.claimName}`
		for tier = 1, SeasonData.TierCount do
			signature ..= (if s.free[tostring(tier)] then "f" else "-") .. (if s.premiumClaimed[tostring(
					tier
				)]
				then "p"
				else "-")
		end
		if signature == lastSignature then
			return
		end
		lastSignature = signature
		UiKit.clearList(list)
		local order = 1
		local left = if s.active then math.max(0, s.endsAt - os.time()) else 0
		subtitle.Text = if s.active
			then `{s.name} - closes in {NumberFormat.clock(left)}`
			else "No season is running right now"

		local head = row(list, order, Color3.fromRGB(255, 190, 120))
		head.Size = UDim2.new(1, -8, 0, 54)
		label(
			head,
			`Tier {s.tier}/{SeasonData.TierCount}  -  {s.points} points ({s.pointsPerTier} per tier)`,
			UDim2.fromOffset(16, 4),
			UDim2.new(1, -24, 0, 22),
			15,
			TEXT,
			true
		)
		label(
			head,
			if s.premium
				then "Season Premium: active. Points come from missions, daily login and breakthroughs."
				else "Free track only. Get Season Premium in the Store (P) for the premium track.",
			UDim2.fromOffset(16, 28),
			UDim2.new(1, -24, 0, 20),
			12,
			MUTED,
			false
		)
		order += 1

		if s.claimName and not s.active then
			sectionHeader(list, `Claim rewards from {s.claimName}`, order)
			order += 1
		end
		for tier = 1, SeasonData.TierCount do
			local reached = s.tier >= tier
			local r = row(
				list,
				order,
				if reached then Color3.fromRGB(120, 200, 140) else Color3.fromRGB(90, 90, 110)
			)
			r.Size = UDim2.new(1, -8, 0, 64)
			label(
				r,
				`Tier {tier}`,
				UDim2.fromOffset(16, 2),
				UDim2.fromOffset(80, 18),
				13,
				if reached then TEXT else MUTED,
				true
			)
			local function track(
				name: string,
				reward: SeasonData.Reward,
				claimed: boolean,
				y: number,
				locked: boolean
			)
				label(
					r,
					`{if name == "free" then "Free" else "Premium"}: {rewardText(reward)}`,
					UDim2.fromOffset(16, y),
					UDim2.new(1, -130, 0, 18),
					12,
					if locked then MUTED else TEXT,
					false
				)
				button(
					r,
					if claimed then "Claimed" elseif locked then "Locked" else "Claim",
					UDim2.new(1, -108, 0, y - 2),
					UDim2.fromOffset(96, 20),
					Color3.fromRGB(70, 130, 90),
					not claimed and not locked,
					function()
						Remotes.event("SeasonClaim"):FireServer(name, tier)
					end
				)
			end
			local def = SeasonData.ById[s.claimSeasonId or s.seasonId]
			track(
				"free",
				SeasonData.rewardFor(def, "free", tier),
				s.free[tostring(tier)] == true,
				20,
				not reached
			)
			track(
				"premium",
				SeasonData.rewardFor(def, "premium", tier),
				s.premiumClaimed[tostring(tier)] == true,
				40,
				not reached or not s.premium
			)
			order += 1
		end
	end

	refresh = function()
		if busy then
			return
		end
		busy = true
		task.spawn(function()
			local ok, result = pcall(function()
				return Remotes.func("GetSeason"):InvokeServer()
			end)
			busy = false
			if not ok then
				return
			end
			if result then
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
				"Training",
				"Album",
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
			render()
			refresh()
		end
	end
	seasonButton.Activated:Connect(toggle)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.H then
			toggle()
		end
	end)

	Remotes.event("ActionResult").OnClientEvent:Connect(function(result: any)
		if type(result) ~= "table" then
			return
		end
		if result.action == "season_points" then
			say(
				if result.tierUp
					then `+{result.points} season points - tier {result.tier}!`
					else `+{result.points} season points`
			)
			refresh()
		elseif result.action == "season_claim" then
			if result.ok then
				say(
					if result.cosmetic
						then "Reward claimed! Equip it in the Store (P)."
						else "Reward claimed!"
				)
			else
				say(REASONS[result.reason] or "That did not work.", false)
			end
			refresh()
		end
	end)

	-- Petunjuk sekali per sesi: ada musim berjalan.
	task.delay(16, function()
		local ok, result = false, nil
		for _ = 1, 4 do -- data pemain bisa belum dimuat: coba lagi beberapa kali
			ok, result = pcall(function()
				return Remotes.func("GetSeason"):InvokeServer()
			end)
			if ok and result then
				break
			end
			task.wait(5)
		end
		if ok and result and result.active then
			say(`{result.name}: earn points from quests and logins. Press H.`)
		end
	end)

	task.spawn(function()
		while true do
			task.wait(1)
			if frame.Visible and snapshot and snapshot.active then
				subtitle.Text = `{snapshot.name} - closes in {NumberFormat.clock(
					math.max(0, snapshot.endsAt - os.time())
				)}`
			end
		end
	end)
end

return SeasonUi
