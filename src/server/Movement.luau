--!strict
-- Kecepatan lari pemain: dasar x pengali (ramuan lari + game pass Swift Feet). Server yang menetapkan WalkSpeed.
-- Tidak menimpa kecepatan 0 (terobosan/pingsan membekukan karakter dan memulihkan kecepatan lamanya sendiri); loop
-- 2 detik menyamakan kecepatan setelah pemulihan atau saat boost berakhir.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local ProductMath = require(Shared.ProductMath)
local TrainingMath = require(Shared.TrainingMath)
local PlayerData = require(script.Parent.PlayerData)

local Movement = {}

local BASE_SPEED = 16

function Movement.targetSpeed(player: Player): number
	local data = PlayerData.get(player)
	local mult = if data then ProductMath.runMultiplier(data.monetization, os.time()) else 1
	local agility = if data then TrainingMath.agilityMultiplier(data.training.rank) else 1 -- peringkat Agility (M15)
	return BASE_SPEED * mult * agility
end

function Movement.refresh(player: Player)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil or humanoid.Health <= 0 then
		return
	end
	local target = Movement.targetSpeed(player)
	-- 0 = dibekukan oleh sistem lain; jangan ditimpa.
	if humanoid.WalkSpeed > 0 and math.abs(humanoid.WalkSpeed - target) > 0.01 then
		humanoid.WalkSpeed = target
	end
end

function Movement.start()
	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function()
			task.wait(0.2)
			Movement.refresh(player)
		end)
	end)
	task.spawn(function()
		while true do
			task.wait(2)
			for _, player in Players:GetPlayers() do
				Movement.refresh(player)
			end
		end
	end)
end

return Movement
