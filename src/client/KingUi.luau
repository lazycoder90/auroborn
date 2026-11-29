--!strict
-- Panel Ranking (tombol L): 10 besar bulan ini (lintas server), Qi dan peringkat sendiri, hitung mundur penutupan bulan,
-- King sekarang, dan Hall of Kings. Hanya tampilan; angka dan keputusan dari server.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local NumberFormat = require(Shared:WaitForChild("Util"):WaitForChild("NumberFormat"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local UiKit = require(script.Parent.UiKit)

local button, label, row, sectionHeader = UiKit.button, UiKit.label, UiKit.row, UiKit.sectionHeader
local TEXT, MUTED = UiKit.TEXT, UiKit.MUTED

local KingUi = {}

local localPlayer = Players.LocalPlayer

function KingUi.start()
	local gui = localPlayer:WaitForChild("PlayerGui"):WaitForChild("GardenUi") :: ScreenGui
	local frame, list, _, subtitle =
		UiKit.panelFrame(gui, "Ranking", Vector2.new(540, 540), "Cultivation King")
	local snapshot: any = nil
	local busy = false

	local rankButton = button(
		gui,
		"Ranking (L)",
		UDim2.fromOffset(358, 118),
		UDim2.fromOffset(106, 26),
		Color3.fromRGB(150, 120, 40),
		true,
		function() end
	)
	rankButton.ZIndex = 4

	local function render()
		local s = snapshot
		if s == nil then
			return
		end
		UiKit.clearList(list)
		local order = 1
		local left = math.max(0, s.endsAt - os.time())
		subtitle.Text = `{s.label} - the month closes in {NumberFormat.clock(left)}`

		if s.king then
			local r = row(list, order, Color3.fromRGB(255, 200, 70))
			r.Size = UDim2.new(1, -8, 0, 50)
			label(
				r,
				`Current King: {s.king.name}`,
				UDim2.fromOffset(16, 4),
				UDim2.new(1, -24, 0, 22),
				16,
				Color3.fromRGB(255, 226, 150),
				true
			)
			label(
				r,
				`{s.king.label} - {NumberFormat.compact(s.king.qi)} Qi`,
				UDim2.fromOffset(16, 26),
				UDim2.new(1, -24, 0, 18),
				12,
				MUTED,
				false
			)
			order += 1
		else
			label(
				list,
				"No King has been crowned yet.",
				UDim2.new(),
				UDim2.new(1, -8, 0, 22),
				13,
				MUTED,
				false
			).LayoutOrder =
				order
			order += 1
		end

		sectionHeader(list, "Your standing", order)
		order += 1
		local mine = if s.excluded
			then "Elders do not compete in the ranking."
			elseif
				s.mineRank
			then `You are #{s.mineRank} with {NumberFormat.compact(s.mineQi)} Qi this month.`
			else `You have {NumberFormat.compact(s.mineQi)} Qi this month (not in the top 10 yet).`
		label(list, mine, UDim2.new(), UDim2.new(1, -8, 0, 22), 13, TEXT, false).LayoutOrder = order
		order += 1

		sectionHeader(list, "Top 10 this month", order)
		order += 1
		if #s.top == 0 then
			label(
				list,
				"No scores yet. Cultivate to claim the crown!",
				UDim2.new(),
				UDim2.new(1, -8, 0, 22),
				13,
				MUTED,
				false
			).LayoutOrder =
				order
			order += 1
		end
		for i, entry in s.top do
			local own = entry.userId == localPlayer.UserId
			local r = row(
				list,
				order,
				if i == 1
					then Color3.fromRGB(255, 200, 70)
					elseif own then Color3.fromRGB(90, 160, 100)
					else Color3.fromRGB(130, 120, 190)
			)
			r.Size = UDim2.new(1, -8, 0, 32)
			label(
				r,
				`#{i}  {entry.name}`,
				UDim2.fromOffset(16, 0),
				UDim2.new(1, -140, 1, 0),
				14,
				TEXT,
				own
			)
			label(
				r,
				`{NumberFormat.compact(entry.qi)} Qi`,
				UDim2.new(1, -120, 0, 0),
				UDim2.fromOffset(104, 32),
				13,
				MUTED,
				false
			)
			order += 1
		end

		sectionHeader(list, "Hall of Kings", order)
		order += 1
		if #s.hall == 0 then
			label(
				list,
				"The hall is empty.",
				UDim2.new(),
				UDim2.new(1, -8, 0, 22),
				13,
				MUTED,
				false
			).LayoutOrder =
				order
			order += 1
		end
		for _, entry in s.hall do
			local r = row(list, order, Color3.fromRGB(255, 220, 150))
			r.Size = UDim2.new(1, -8, 0, 30)
			label(
				r,
				`{entry.label}: {entry.name}`,
				UDim2.fromOffset(16, 0),
				UDim2.new(1, -140, 1, 0),
				13,
				TEXT,
				false
			)
			label(
				r,
				`{NumberFormat.compact(entry.qi)} Qi`,
				UDim2.new(1, -120, 0, 0),
				UDim2.fromOffset(104, 30),
				12,
				MUTED,
				false
			)
			order += 1
		end
		if not s.persistent then
			label(
				list,
				"Test mode: scores are not saved between sessions.",
				UDim2.new(),
				UDim2.new(1, -8, 0, 20),
				11,
				MUTED,
				false
			).LayoutOrder =
				order
		end
	end

	local function refresh()
		if busy then
			return
		end
		busy = true
		task.spawn(function()
			local result = Remotes.func("GetKingBoard"):InvokeServer()
			busy = false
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
				"Realm",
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
	rankButton.Activated:Connect(toggle)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.L then
			toggle()
		end
	end)
	-- Muat ulang tiap 10 detik saat terbuka; hitung mundur diperbarui lokal tiap detik.
	task.spawn(function()
		local tick = 0
		while true do
			task.wait(1)
			if frame.Visible then
				tick += 1
				if tick % 10 == 0 then
					refresh()
				elseif snapshot then
					subtitle.Text = `{snapshot.label} - the month closes in {NumberFormat.clock(
						math.max(0, snapshot.endsAt - os.time())
					)}`
				end
			end
		end
	end)
end

return KingUi
