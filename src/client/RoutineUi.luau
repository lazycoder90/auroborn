--!strict
-- Panel Quests (tombol Q): login beruntun, misi harian dan mingguan (kemajuan + Klaim), serta pelacak tujuan tutorial
-- untuk pemain baru. Hanya tampilan: klaim, kemajuan, dan hadiah diputuskan server.
-- Daftar dibangun ulang hanya bila status berubah (selesai/diklaim); angka kemajuan diperbarui di tempat.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Missions = require(Shared:WaitForChild("Data"):WaitForChild("Missions"))
local NumberFormat = require(Shared:WaitForChild("Util"):WaitForChild("NumberFormat"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local ProductMath = require(Shared:WaitForChild("ProductMath"))
local RoutineMath = require(Shared:WaitForChild("RoutineMath"))
local TutorialMath = require(Shared:WaitForChild("TutorialMath"))
local GardenState = require(script.Parent.GardenState)
local UiKit = require(script.Parent.UiKit)
local UiScaleMath =
	require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("UiScaleMath"))
local Theme = UiKit.Theme

local button, label, row, sectionHeader = UiKit.button, UiKit.label, UiKit.row, UiKit.sectionHeader
local TEXT, MUTED = UiKit.TEXT, UiKit.MUTED

local RoutineUi = {}

local localPlayer = Players.LocalPlayer

function RoutineUi.start()
	local gui = localPlayer:WaitForChild("PlayerGui"):WaitForChild("GardenUi") :: ScreenGui
	local frame, list, _, subtitle =
		UiKit.panelFrame(gui, "Quests", Vector2.new(540, 480), "Quests")
	local lastSignature = ""
	local progressLabels: { { label: TextLabel, mission: Missions.Mission, set: string } } = {}

	-- Pelacak tujuan tutorial (kolom kiri, di bawah chip mata uang).
	local trackerCard = UiKit.card(gui, {
		Name = "TutorialTracker",
		Position = UDim2.new(
			0,
			UiScaleMath.Hud.margin,
			UiScaleMath.Hud.leftTopScale,
			UiScaleMath.leftY("tracker")
		),
		Size = UDim2.fromOffset(UiScaleMath.Hud.cardWidth, UiScaleMath.Hud.trackerHeight),
		BackgroundColor3 = UiKit.Theme.accent,
		BackgroundTransparency = 0.6,
		Visible = false,
		ZIndex = 4,
	})
	local tracker = UiKit.create("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Font = UiKit.Font.body,
		TextSize = 13,
		TextWrapped = true,
		TextColor3 = UiKit.Theme.gold,
		Text = "",
		ZIndex = 5,
	}, trackerCard)
	UiKit.create(
		"UIPadding",
		{ PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) },
		tracker
	)

	local questButton = UiKit.menuButton(gui, "Quests", "Q", 2, UiKit.Theme.accent)

	local function progressOf(setName: string, data: any, id: string): number
		local set = if setName == "daily" then data.routine.daily else data.routine.weekly
		return set.progress[id] or 0
	end

	local function formatProgress(mission: Missions.Mission, value: number): string
		return `{NumberFormat.compact(math.floor(value))}/{NumberFormat.compact(mission.target)}`
	end

	local function rebuild()
		local data = GardenState.data
		if data == nil or data.routine == nil then
			return
		end
		local routine = data.routine
		local parts: { string } = { `s{routine.streak}` }
		for _, setName in { "daily", "weekly" } do
			local set = if setName == "daily" then routine.daily else routine.weekly
			for _, id in set.ids do
				local mission = Missions.ById[id]
				local done = mission ~= nil and (set.progress[id] or 0) >= mission.target
				table.insert(parts, `{setName}:{id}:{set.claimed[id] == true}:{done}`)
			end
		end
		local bank = RoutineMath.offlineBank(
			routine.offlineCredit,
			routine.offlineCreditAt,
			os.time(),
			ProductMath.offlineCapSeconds(data.monetization)
		)
		table.insert(parts, `b{math.floor(bank / 360)}`) -- bank berubah per 0,1 jam: daftar ikut diperbarui
		local signature = table.concat(parts, ";")
		if signature ~= lastSignature then
			lastSignature = signature
			UiKit.clearList(list)
			table.clear(progressLabels)
			local order = 1
			local nextReward = RoutineMath.loginReward(routine.streak + 1)
			subtitle.Text =
				`Streak {routine.streak}d. Tomorrow: {nextReward.stones} stones{if nextReward.egg
					then " + a rare egg"
					else ""}. Offline bank: {string.format("%.1f", bank / 3600)}h`

			for _, setName in { "daily", "weekly" } do
				local set = if setName == "daily" then routine.daily else routine.weekly
				sectionHeader(
					list,
					if setName == "daily"
						then "Daily missions (reset 00:00 UTC)"
						else "Weekly missions (reset Monday 00:00 UTC)",
					order
				)
				order += 1
				if #set.ids == 0 then
					label(
						list,
						"No missions yet.",
						UDim2.new(),
						UDim2.new(1, -8, 0, 22),
						13,
						MUTED,
						false
					).LayoutOrder =
						order
					order += 1
				end
				for _, id in set.ids do
					local mission = Missions.ById[id]
					if mission == nil then
						continue
					end
					local claimed = set.claimed[id] == true
					local done = (set.progress[id] or 0) >= mission.target
					local r = row(
						list,
						order,
						if claimed then Theme.success elseif done then Theme.gold else Theme.accent
					)
					label(
						r,
						mission.text,
						UDim2.fromOffset(16, 4),
						UDim2.new(1, -130, 0, 20),
						14,
						TEXT,
						true
					)
					local reward = mission.reward
					local rewardText = `{reward.stones} stones{if reward.qiFraction > 0
						then " + Qi"
						else ""}{if reward.seeds then " + seeds" else ""}`
					local detail = label(
						r,
						"",
						UDim2.fromOffset(16, 24),
						UDim2.new(1, -130, 0, 18),
						12,
						MUTED,
						false
					)
					table.insert(
						progressLabels,
						{ label = detail, mission = mission, set = setName }
					)
					detail.Text =
						`{formatProgress(mission, set.progress[id] or 0)} - reward: {rewardText}`
					if claimed then
						label(
							r,
							"Claimed",
							UDim2.new(1, -100, 0, 0),
							UDim2.new(0, 90, 1, 0),
							13,
							Theme.successText,
							true
						)
					elseif done then
						button(
							r,
							"Claim",
							UDim2.new(1, -112, 0.5, -14),
							UDim2.fromOffset(100, 28),
							Theme.success,
							true,
							function()
								Remotes.event("ClaimMission"):FireServer(setName, id)
							end
						)
					end
					order += 1
				end
			end
		else
			for _, entry in progressLabels do
				local reward = entry.mission.reward
				local rewardText = `{reward.stones} stones{if reward.qiFraction > 0
					then " + Qi"
					else ""}{if reward.seeds then " + seeds" else ""}`
				entry.label.Text = `{formatProgress(
					entry.mission,
					progressOf(entry.set, data, entry.mission.id)
				)} - reward: {rewardText}`
			end
		end
	end

	local function updateTracker()
		local data = GardenState.data
		if data == nil or data.tutorial == nil then
			trackerCard.Visible = false
			return
		end
		local step = data.tutorial.step
		local info = TutorialMath.Steps[step]
		trackerCard.Visible = info ~= nil
		if info then
			tracker.Text = `Goal {step}/5: {info.text}`
		end
	end

	local function toggle()
		if UiKit.toggle(frame) then
			lastSignature = ""
			rebuild()
		end
	end

	questButton.Activated:Connect(toggle)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.Q then
			toggle()
		end
	end)
	GardenState.onChanged(function()
		updateTracker()
		if frame.Visible then
			rebuild()
		end
	end)
	updateTracker()
	-- Bank offline terisi pelan: segarkan panel yang sedang terbuka tiap 30 detik (daftar hanya dibangun ulang bila berubah).
	task.spawn(function()
		while true do
			task.wait(30)
			if frame.Visible then
				rebuild()
			end
		end
	end)
end

return RoutineUi
