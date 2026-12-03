--!strict
-- Lintasan latihan lari di hub (M15): garis start (prompt) -> checkpoint berurutan -> finish di garis start. Server memegang waktu dan
-- validasi (urutan, kecepatan per ruas, batas waktu); klien hanya menampilkan. Hadiah: Stone sekali per peringkat baru dan Agility
-- (+2% lari per peringkat, lewat Movement). Tidak memberi Qi.
--
-- Kontrak: GetTraining() -> ringkasan. Hasil lewat ActionResult: training_start / training_checkpoint / training_done / training_fail.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local TrainingData = require(Shared.Data.Training)
local TrainingMath = require(Shared.TrainingMath)
local Limiter = require(script.Parent.Limiter)
local Movement = require(script.Parent.Movement)
local PlayerData = require(script.Parent.PlayerData)

local Training = {}

type Run = { t0: number, nextIndex: number, lastT: number, lastCp: number }

local runs: { [Player]: Run } = setmetatable({}, { __mode = "k" }) :: any
local order = TrainingMath.order()

local function notify(player: Player, payload: { [string]: any })
	Remotes.event("ActionResult"):FireClient(player, payload)
end

local function make(className: string, props: { [string]: any }, parent: Instance?): any
	local instance = Instance.new(className)
	for key, value in props do
		(instance :: any)[key] = value
	end
	instance.Parent = parent
	return instance
end

local function livingRoot(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid == nil or humanoid.Health <= 0 or root == nil or not root:IsA("BasePart") then
		return nil
	end
	return root
end

local function flatDistance(a: Vector3, x: number, z: number): number
	return (Vector3.new(a.X, 0, a.Z) - Vector3.new(x, 0, z)).Magnitude
end

local function cancel(player: Player, reason: string)
	if runs[player] == nil then
		return
	end
	runs[player] = nil
	player:SetAttribute("TrainingRun", nil)
	notify(player, { action = "training_fail", ok = false, reason = reason })
end

local function finish(player: Player, run: Run)
	runs[player] = nil
	player:SetAttribute("TrainingRun", nil)
	local data = PlayerData.get(player)
	if data == nil then
		return
	end
	local seconds = os.clock() - run.t0
	local result = TrainingMath.complete(data.training, seconds)
	if not result.accepted then
		notify(player, { action = "training_fail", ok = false, reason = result.reason })
		return
	end
	if result.stones > 0 then
		data.spiritStones = math.min(data.spiritStones + result.stones, Config.MaxStones)
	end
	PlayerData.replicate(player)
	Movement.refresh(player)
	notify(player, {
		action = "training_done",
		ok = true,
		seconds = seconds,
		best = result.best,
		rank = result.rank,
		newRank = result.newRank,
		stones = result.stones,
	})
end

local function startRun(player: Player)
	if not Limiter.consume(player, 2) then
		return
	end
	local root = livingRoot(player)
	if root == nil or PlayerData.get(player) == nil or player:GetAttribute("Stunned") == true then
		return
	end
	local sx, sz = TrainingMath.position(1)
	if flatDistance(root.Position, sx, sz) > TrainingData.StartDistance then
		return
	end
	local now = os.clock()
	runs[player] = { t0 = now, nextIndex = 1, lastT = now, lastCp = 1 }
	player:SetAttribute("TrainingRun", true)
	notify(player, { action = "training_start", ok = true, checkpoints = TrainingData.Checkpoints })
end

local function step()
	for player, run in runs do
		local root = livingRoot(player)
		local now = os.clock()
		if root == nil then
			cancel(player, "died")
		elseif player:GetAttribute("Stunned") == true then
			cancel(player, "stunned")
		elseif now - run.t0 > TrainingData.MaxRunSeconds then
			cancel(player, "timeout")
		else
			local target = order[run.nextIndex]
			local tx, tz = TrainingMath.position(target)
			if
				flatDistance(root.Position, tx, tz) <= TrainingData.PassRadius
				and math.abs(root.Position.Y - 3) < 10
			then
				-- Validasi per ruas: lebih cepat dari kecepatan maksimum wajar = teleport/eksploit.
				local humanoid = player.Character
					and player.Character:FindFirstChildOfClass("Humanoid")
				local speedCap = math.max(
					if humanoid then humanoid.WalkSpeed else 16,
					Movement.targetSpeed(player),
					16
				) * TrainingData.SpeedCapFactor
				if now - run.lastT < TrainingMath.minLegSeconds(speedCap) then
					cancel(player, "too_fast")
				else
					run.lastT, run.lastCp, run.nextIndex = now, target, run.nextIndex + 1
					notify(player, {
						action = "training_checkpoint",
						ok = true,
						index = run.nextIndex - 1,
						total = #order,
					})
					if run.nextIndex > #order then
						finish(player, run)
					end
				end
			end
		end
	end
end

local function summary(player: Player): { [string]: any }?
	local data = PlayerData.get(player)
	if data == nil then
		return nil
	end
	return {
		best = data.training.best,
		rank = data.training.rank,
		runs = data.training.runs,
		rankSeconds = TrainingData.RankSeconds,
		rankStones = TrainingData.RankStones,
		agility = TrainingMath.agilityMultiplier(data.training.rank),
		running = runs[player] ~= nil,
	}
end

local function build()
	local world = Workspace:WaitForChild("World")
	local folder = make("Folder", { Name = "TrainingTrack" }, world)
	for i = 1, TrainingData.Checkpoints do
		local x, z = TrainingMath.position(i)
		local isStart = i == 1
		local pad = make("Part", {
			Name = if isStart then "TrainingStart" else `TrainingCheckpoint{i}`,
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.4, TrainingData.PassRadius * 2, TrainingData.PassRadius * 2),
			CFrame = CFrame.new(x, 0.35, z) * CFrame.Angles(0, 0, math.rad(90)),
			Anchored = true,
			CanCollide = false,
			Color = if isStart then Color3.fromRGB(120, 255, 160) else Color3.fromRGB(255, 220, 90),
			Material = Enum.Material.Neon,
			Transparency = 0.45,
		}, folder)
		local gui = make("BillboardGui", {
			Size = UDim2.fromOffset(180, 40),
			StudsOffset = Vector3.new(0, 4, 0),
			MaxDistance = 70,
			AlwaysOnTop = false,
		}, pad)
		make("TextLabel", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamBold,
			TextSize = 14,
			TextColor3 = Color3.fromRGB(235, 255, 235),
			TextStrokeTransparency = 0.4,
			Text = if isStart then "Agility trial: start / finish" else tostring(i - 1),
		}, gui)
		if isStart then
			local prompt = make("ProximityPrompt", {
				ActionText = "Start run",
				ObjectText = "Agility trial",
				HoldDuration = 0,
				MaxActivationDistance = TrainingData.StartDistance,
				RequiresLineOfSight = false,
			}, pad)
			prompt.Triggered:Connect(startRun)
		end
	end
end

function Training.start()
	build()
	Remotes.func("GetTraining").OnServerInvoke = function(player: Player)
		if not Limiter.consume(player, 1) then
			return nil
		end
		return summary(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		runs[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(0.1)
			step()
		end
	end)
end

return Training
