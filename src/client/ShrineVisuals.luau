--!strict
-- Kuil jalan peziarah (M22): prompt ritual untuk upgrade altar tetas. Hanya tampilan: server memeriksa jarak ke kuil,
-- tier, Stone, dan bahwa kuil ini memang yang dibutuhkan level berikutnya (StationUpgrade("altar")).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UpgradeMath = require(Shared:WaitForChild("UpgradeMath"))
local GardenState = require(script.Parent.GardenState)
local UpgradeRows = require(script.Parent.UpgradeRows)

local ShrineVisuals = {}

local localPlayer = Players.LocalPlayer

function ShrineVisuals.start()
	local world = workspace:WaitForChild("World")
	local road = world:WaitForChild("PilgrimRoad")
	local prompts: { [ProximityPrompt]: number } = {}

	local function tryAdd(instance: Instance)
		if not instance:IsA("BasePart") or instance:GetAttribute("Kind") ~= "Shrine" then
			return
		end
		local id = instance:GetAttribute("ShrineId")
		if type(id) ~= "number" then
			return
		end
		for existing, existingId in prompts do
			if existing.Parent == instance and existingId == id then
				return
			end
		end
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Perform ritual"
		prompt.ObjectText = UpgradeRows.shrineName(id)
		prompt.HoldDuration = 0.6
		prompt.MaxActivationDistance = 14
		prompt.RequiresLineOfSight = false
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.Parent = instance
		prompts[prompt] = id
		prompt.Triggered:Connect(function(player: Player)
			if player == localPlayer then
				UpgradeRows.request("altar", nil)
			end
		end)
	end
	for _, descendant in road:GetDescendants() do
		tryAdd(descendant)
	end
	road.DescendantAdded:Connect(tryAdd)

	-- Teks prompt mengikuti level altar: hanya kuil yang dibutuhkan level berikutnya yang aktif.
	task.spawn(function()
		while true do
			task.wait(0.5)
			local data = GardenState.data
			if data ~= nil then
				local nextIndex, nextLevel = UpgradeMath.nextLevel(data, "altar")
				for prompt, id in prompts do
					if nextIndex == nil or nextLevel == nil then
						prompt.ActionText = "Altar fully upgraded"
						prompt.Enabled = false
					elseif nextLevel.shrine == id then
						prompt.ActionText =
							`Altar: {UpgradeMath.effectText("altar", nextIndex)} ({nextLevel.cost} Stones)`
						prompt.Enabled = true
					else
						prompt.ActionText =
							`Altar level {nextIndex - 1}: ritual at the {UpgradeRows.shrineName(
								nextLevel.shrine or 0
							)}`
						prompt.Enabled = false
					end
				end
			end
		end
	end)
end

return ShrineVisuals
