--!strict
-- Pose meditasi duduk bersila untuk SEMUA pemain yang Meditating (atribut Player, direplikasi server).
-- Motor6D/AnimationConstraint.Transform tidak direplikasi, jadi tiap klien melipat sendi sendiri. Turun badan (HipHeight) dikerjakan server.
-- Ditulis di PreSimulation (= Stepped): sesudah Animator menulis Transform, jadi pose menimpa animasi idle bawaan.
-- Dipadukan dengan Lerp dari Transform animasi ke pose, sehingga masuk/keluar halus; setelah alpha 0 entri dibuang
-- dan animasi bawaan kembali utuh.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Pose = require(Shared:WaitForChild("Data"):WaitForChild("MeditationPose"))
local PoseMath = require(Shared:WaitForChild("MeditationPoseMath"))

local MeditationPose = {}

-- R15 baru (Avatar Joint Upgrade) memakai AnimationConstraint, bukan Motor6D; keduanya punya Transform.
type Joint = Motor6D | AnimationConstraint
type Target = { joint: Joint, cf: CFrame }
type Entry = {
	character: Model,
	humanoid: Humanoid,
	alpha: number,
	targets: { Target },
}

-- Batas waktu mencari sendi sebelum diberi peringatan (karakter dianggap sudah termuat penuh).
local JOINT_WARN_SECONDS = 2

local localPlayer = Players.LocalPlayer
local entries: { [Player]: Entry } = {}
local searchStartedAt: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local warned: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local poseCFrames: { [string]: CFrame } = {}
for name, joint in Pose.R15 do
	poseCFrames[name] =
		CFrame.fromEulerAnglesYXZ(math.rad(joint.x), math.rad(joint.y), math.rad(joint.z))
end

local function humanoidOf(character: Model?): Humanoid?
	return if character then character:FindFirstChildOfClass("Humanoid") else nil
end

-- Apakah pemain ini sebaiknya dipose sekarang. Pemain lokal: lepas pose begitu bergerak/lompat (prediksi, tanpa menunggu
-- tick server 1 detik) supaya tidak "meluncur sambil bersila".
local function wantsPose(player: Player, humanoid: Humanoid?): boolean
	if player:GetAttribute("Meditating") ~= true or humanoid == nil or humanoid.Health <= 0 then
		return false
	end
	if humanoid.RigType ~= Enum.HumanoidRigType.R15 then
		return false
	end
	if player == localPlayer then
		if humanoid.MoveDirection.Magnitude > Pose.LocalCancelMoveThreshold or humanoid.Jump then
			return false
		end
	end
	return true
end

local function makeEntry(character: Model, humanoid: Humanoid): Entry?
	local targets: { Target } = {}
	local seen: { string } = {}
	for _, descendant in character:GetDescendants() do
		-- Salinan avatar aura (AuraRig/AuraGhost) punya sendi bernama sama: bukan sendi tubuh pemain.
		if descendant:FindFirstAncestor("AuraRig") then
			continue
		end
		if descendant:IsA("Motor6D") or descendant:IsA("AnimationConstraint") then
			local cf = poseCFrames[descendant.Name]
			if cf then
				table.insert(targets, { joint = descendant, cf = cf })
			else
				table.insert(seen, `{descendant.ClassName}:{descendant.Name}`)
			end
		end
	end
	if #targets == 0 then
		-- Karakter belum termuat, atau sendinya tidak dikenal: jangan gagal diam-diam.
		local started = searchStartedAt[character]
		if started == nil then
			searchStartedAt[character] = os.clock()
		elseif os.clock() - started > JOINT_WARN_SECONDS and not warned[character] then
			warned[character] = true
			warn(
				`[MeditationPose] sendi pose tidak ditemukan di {character.Name}; ada: {table.concat(
					seen,
					", "
				)}`
			)
		end
		return nil
	end
	return { character = character, humanoid = humanoid, alpha = 0, targets = targets }
end

local function step(dt: number)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = humanoidOf(character)
		local want = wantsPose(player, humanoid)

		local entry: Entry? = entries[player]
		if entry and (entry.character ~= character or entry.humanoid ~= humanoid) then
			entries[player] = nil -- respawn: karakter lama tidak dipose lagi
			entry = nil
		end
		if want and entry == nil and character and humanoid then
			entry = makeEntry(character, humanoid)
			if entry then
				entries[player] = entry
			end
		end
		if entry == nil then
			continue
		end

		entry.alpha = PoseMath.stepAlpha(entry.alpha, if want then 1 else 0, dt, Pose.BlendSeconds)
		if entry.alpha <= 0 and not want then
			entries[player] = nil
			continue
		end
		local weight = PoseMath.ease(entry.alpha)
		for _, target in entry.targets do
			local joint = target.joint
			if joint.Parent ~= nil then
				-- Penulisan properti pada union (Motor6D | Bone) ditolak type checker: tulis lewat `any`.
				local anyJoint = joint :: any
				anyJoint.Transform = anyJoint.Transform:Lerp(target.cf, weight)
			end
		end
	end
end

function MeditationPose.start()
	Players.PlayerRemoving:Connect(function(player)
		entries[player] = nil
	end)
	RunService.PreSimulation:Connect(step)
end

return MeditationPose
