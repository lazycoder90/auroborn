--!strict
-- Panel Secret Realm (tombol G): realm aktif, Realm Token, hadiah yang bisa ditukar. Juga pemberitahuan memanen/masuk/tertangkap.
-- Hanya tampilan: pemasukan token, tukar hadiah, dan teleport diputuskan server.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Herbs = require(Shared:WaitForChild("Data"):WaitForChild("Herbs"))
local NumberFormat = require(Shared:WaitForChild("Util"):WaitForChild("NumberFormat"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local UiKit = require(script.Parent.UiKit)

local button, label, row, sectionHeader = UiKit.button, UiKit.label, UiKit.row, UiKit.sectionHeader
local TEXT, MUTED = UiKit.TEXT, UiKit.MUTED

local RealmUi = {}

local localPlayer = Players.LocalPlayer

local REASONS: { [string]: string } = {
	no_realm = "No realm to claim from.",
	expired = "The claim period for that realm has ended.",
	unknown_reward = "Unknown reward.",
	already_owned = "You already have that reward.",
	not_enough = "Not enough Realm Tokens.",
	tier_too_low = "Your cultivation tier is too low for this realm.",
	cooling_down = "That is still regrowing.",
}

function RealmUi.start()
	local gui = localPlayer:WaitForChild("PlayerGui"):WaitForChild("GardenUi") :: ScreenGui
	local frame, list, _, subtitle =
		UiKit.panelFrame(gui, "Realm", Vector2.new(520, 460), "Secret Realm")
	local snapshot: any = nil
	local busy = false

	local realmButton = button(
		gui,
		"Realm (G)",
		UDim2.fromOffset(470, 118),
		UDim2.fromOffset(100, 26),
		Color3.fromRGB(60, 140, 170),
		true,
		function() end
	)
	realmButton.ZIndex = 4

	local toast = UiKit.create("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 118),
		Size = UDim2.fromOffset(520, 26),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		TextSize = 17,
		TextColor3 = Color3.fromRGB(190, 240, 255),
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
			else Color3.fromRGB(190, 240, 255)
		toast.Text = message
		task.delay(3.2, function()
			if toastToken == token then
				toast.Text = ""
			end
		end)
	end

	local refresh: () -> ()

	local function render()
		local s = snapshot
		if s == nil then
			return
		end
		UiKit.clearList(list)
		local order = 1
		if s.active then
			local left = math.max(0, s.endsAt - os.time())
			subtitle.Text = `{s.name} - closes in {NumberFormat.clock(left)}`
			local r = row(list, order, Color3.fromRGB(150, 225, 255))
			r.Size = UDim2.new(1, -8, 0, 64)
			label(
				r,
				s.description,
				UDim2.fromOffset(16, 4),
				UDim2.new(1, -24, 0, 36),
				13,
				TEXT,
				false
			)
			label(
				r,
				`Needs tier {s.minTier}+. Today: {s.dayTokens}/{s.dailyTokenCap} tokens. Enter at the gate in the hub (north).`,
				UDim2.fromOffset(16, 38),
				UDim2.new(1, -24, 0, 22),
				12,
				MUTED,
				false
			)
			order += 1
		else
			subtitle.Text = "No realm is open right now"
		end

		sectionHeader(list, `Realm Tokens: {s.tokens}`, order)
		order += 1
		if #s.rewards == 0 then
			local r = row(list, order, Color3.fromRGB(120, 120, 140))
			r.Size = UDim2.new(1, -8, 0, 40)
			label(
				r,
				"Gather tokens in a realm to unlock its rewards.",
				UDim2.fromOffset(16, 8),
				UDim2.new(1, -24, 0, 24),
				13,
				MUTED,
				false
			)
			order += 1
		else
			for _, reward in s.rewards do
				local r = row(list, order, Color3.fromRGB(255, 220, 150))
				r.Size = UDim2.new(1, -8, 0, 48)
				label(
					r,
					`{reward.name} ({reward.kind})`,
					UDim2.fromOffset(16, 4),
					UDim2.new(1, -140, 0, 20),
					14,
					TEXT,
					true
				)
				label(
					r,
					if reward.owned
						then "Owned - equip it in the Store (P)"
						else `{reward.cost} tokens`,
					UDim2.fromOffset(16, 26),
					UDim2.new(1, -140, 0, 18),
					12,
					MUTED,
					false
				)
				if not reward.owned then
					button(
						r,
						"Exchange",
						UDim2.new(1, -112, 0.5, -14),
						UDim2.fromOffset(100, 28),
						Color3.fromRGB(70, 130, 90),
						s.tokens >= reward.cost,
						function()
							Remotes.event("RealmAction"):FireServer("exchange", reward.id)
						end
					)
				end
				order += 1
			end
			if s.claimName and s.claimEndsAt then
				local note = row(list, order, Color3.fromRGB(120, 120, 140))
				note.Size = UDim2.new(1, -8, 0, 30)
				label(
					note,
					`Rewards from {s.claimName} can be claimed for {NumberFormat.clock(
						math.max(0, s.claimEndsAt - os.time())
					)}.`,
					UDim2.fromOffset(16, 4),
					UDim2.new(1, -24, 0, 22),
					12,
					MUTED,
					false
				)
			end
		end
	end

	refresh = function()
		if busy then
			return
		end
		busy = true
		task.spawn(function()
			local ok, result = pcall(function()
				return Remotes.func("GetRealm"):InvokeServer()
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
				"Season",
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
			render()
			refresh()
		end
	end
	realmButton.Activated:Connect(toggle)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.G then
			toggle()
		end
	end)

	Remotes.event("ActionResult").OnClientEvent:Connect(function(result: any)
		if type(result) ~= "table" then
			return
		end
		local action = result.action
		if action == "realm_gather" then
			if result.ok then
				local parts = {}
				if result.tokens > 0 then
					table.insert(parts, `+{result.tokens} Realm Token`)
				elseif result.capped then
					table.insert(parts, "Daily token limit reached")
				end
				if result.herb then
					local name = Herbs.get(result.herb).name
					table.insert(
						parts,
						if result.mutation then `{name} ({result.mutation})` else name
					)
				end
				say(`{result.node}: {table.concat(parts, ", ")}`)
			else
				say(REASONS[result.reason] or "Cannot gather that.", false)
			end
			refresh()
		elseif action == "realm_enter" then
			if result.ok then
				say(`Welcome to {result.name}!`)
			else
				say(REASONS[result.reason] or "You cannot enter.", false)
			end
		elseif action == "realm_caught" then
			say(`The {result.warden or "Warden"} caught you!`, false)
		elseif action == "realm_exchange" then
			if result.ok then
				say("Reward unlocked! Equip it in the Store (P).")
			else
				say(REASONS[result.reason] or "That did not work.", false)
			end
			refresh()
		end
	end)

	-- Petunjuk sekali per sesi: ada realm terbuka yang bisa dimasuki pemain ini.
	task.delay(10, function()
		local ok, result = false, nil
		for _ = 1, 4 do -- data pemain bisa belum dimuat: coba lagi beberapa kali
			ok, result = pcall(function()
				return Remotes.func("GetRealm"):InvokeServer()
			end)
			if ok and result then
				break
			end
			task.wait(5)
		end
		if ok and result and result.active then
			local tier = localPlayer:GetAttribute("Tier")
			if type(tier) == "number" and tier >= result.minTier then
				say(`Secret Realm open: {result.name}! Press G (gate is in the hub, north).`)
			end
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

return RealmUi
