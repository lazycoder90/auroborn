--!strict
-- Panel lintasan latihan (tombol T): terbaik, peringkat Agility, batas waktu; juga pemberitahuan checkpoint dan hasil lari.
-- Hanya tampilan: waktu, validasi, dan hadiah diputuskan server.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local NumberFormat = require(Shared:WaitForChild("Util"):WaitForChild("NumberFormat"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local UiKit = require(script.Parent.UiKit)

local button, label, row, sectionHeader = UiKit.button, UiKit.label, UiKit.row, UiKit.sectionHeader
local TEXT, MUTED = UiKit.TEXT, UiKit.MUTED

local TrainingUi = {}

local localPlayer = Players.LocalPlayer

local REASONS: { [string]: string } = {
	died = "Run cancelled: you died.",
	stunned = "Run cancelled: you were stunned.",
	timeout = "Run cancelled: too slow (40 s limit).",
	too_fast = "Run cancelled: moved faster than allowed.",
	bad_time = "That run time was not accepted.",
}

function TrainingUi.start()
	local gui = localPlayer:WaitForChild("PlayerGui"):WaitForChild("GardenUi") :: ScreenGui
	local frame, list, _, subtitle =
		UiKit.panelFrame(gui, "Training", Vector2.new(520, 400), "Agility Trial")
	local snapshot: any = nil
	local busy = false

	local trainButton = button(
		gui,
		"Train (T)",
		UDim2.fromOffset(682, 118),
		UDim2.fromOffset(100, 26),
		Color3.fromRGB(60, 150, 100),
		true,
		function() end
	)
	trainButton.ZIndex = 4

	local toast = UiKit.create("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 178),
		Size = UDim2.fromOffset(520, 26),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		TextSize = 17,
		TextColor3 = Color3.fromRGB(180, 255, 200),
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
			else Color3.fromRGB(180, 255, 200)
		toast.Text = message
		task.delay(3, function()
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
		subtitle.Text = if s.best > 0
			then `Best {string.format("%.2f", s.best)} s - rank {s.rank}/5 - speed x{string.format(
				"%.2f",
				s.agility
			)}`
			else "No run yet. Stand on the green pad in the hub and press E."
		local head = row(list, order, Color3.fromRGB(120, 255, 160))
		head.Size = UDim2.new(1, -8, 0, 54)
		label(
			head,
			"Run the ring: green pad, checkpoints 1-5 in order, back to the green pad.",
			UDim2.fromOffset(16, 4),
			UDim2.new(1, -24, 0, 20),
			13,
			TEXT,
			false
		)
		label(
			head,
			"Each new rank: one-time Spirit Stones and +2% running speed (max +10%). No Qi.",
			UDim2.fromOffset(16, 28),
			UDim2.new(1, -24, 0, 20),
			12,
			MUTED,
			false
		)
		order += 1
		sectionHeader(list, "Ranks", order)
		order += 1
		for i, limit in s.rankSeconds do
			local reached = s.rank >= i
			local r = row(
				list,
				order,
				if reached then Color3.fromRGB(120, 200, 140) else Color3.fromRGB(90, 90, 110)
			)
			r.Size = UDim2.new(1, -8, 0, 34)
			label(
				r,
				`Rank {i}: under {limit} s`,
				UDim2.fromOffset(16, 7),
				UDim2.new(0.5, -16, 0, 20),
				14,
				if reached then TEXT else MUTED,
				true
			)
			label(
				r,
				`+{NumberFormat.compact(s.rankStones[i])} Stones{if reached
					then " (claimed)"
					else ""}`,
				UDim2.new(0.5, 0, 0, 7),
				UDim2.new(0.5, -16, 0, 20),
				13,
				if reached then TEXT else MUTED,
				false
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
				return Remotes.func("GetTraining"):InvokeServer()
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
			render()
			refresh()
		end
	end
	trainButton.Activated:Connect(toggle)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.T then
			toggle()
		end
	end)

	Remotes.event("ActionResult").OnClientEvent:Connect(function(result: any)
		if type(result) ~= "table" then
			return
		end
		if result.action == "training_start" then
			say("Go! Reach checkpoints 1-5 in order, then back to the green pad.")
		elseif result.action == "training_checkpoint" then
			say(`Checkpoint {result.index}/{result.total}`)
		elseif result.action == "training_done" then
			say(
				if result.newRank
					then `{string.format("%.2f", result.seconds)} s - NEW RANK {result.rank}! +{result.stones} Stones`
					else `{string.format("%.2f", result.seconds)} s (best {string.format(
						"%.2f",
						result.best
					)} s)`
			)
			refresh()
		elseif result.action == "training_fail" then
			say(REASONS[result.reason] or "Run cancelled.", false)
		end
	end)
end

return TrainingUi
