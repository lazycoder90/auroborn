--!strict
-- Animasi rig binatang (M16), LOKAL: kaki berayun, sayap mengepak, ekor bergoyang, kepala mengangguk,
-- dihitung dari perpindahan akar tiap frame (BeastRigMath). Dua sumber rig:
--  * penjaga sarang: akar `Guardian_<id>` (Kind=Guardian) digerakkan server; State "chase" = amplitudo penuh,
--    atribut Dozing di gundukan sarang = kepala menunduk dan kaki diam; dilewati bila > MaxDistance dari kamera;
--  * pendamping: didaftarkan CompanionController dengan LOD aura (tidak digambar saat "none").
-- Server tidak pernah memindahkan bagian selain akar, jadi penataan di sini tidak dilawan replikasi.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Beasts = require(Shared:WaitForChild("Data"):WaitForChild("Beasts"))
local BeastRig = require(Shared:WaitForChild("BeastRig"))
local BeastRigMath = require(Shared:WaitForChild("BeastRigMath"))

local BeastAnimator = {}

BeastAnimator.MaxDistance = 120 -- stud dari kamera: lebih jauh tidak dianimasikan
BeastAnimator.FarPoseInterval = 0.5 -- detik antara pose statis untuk rig di luar MaxDistance

type Entry = {
	model: Model,
	root: BasePart,
	visual: Beasts.Visual,
	scale: number,
	phase: number,
	amp: number,
	doze: number,
	lastPosition: Vector3,
	visible: (() -> boolean)?,
	mound: BasePart?,
	farPoseAt: number, -- waktu pose statis berikutnya saat di luar MaxDistance
}
local entries: { [Model]: Entry } = {}

function BeastAnimator.register(
	model: Model,
	root: BasePart,
	visual: Beasts.Visual,
	scale: number,
	visible: (() -> boolean)?,
	mound: BasePart?
)
	entries[model] = {
		model = model,
		root = root,
		visual = visual,
		scale = scale,
		phase = math.random(),
		amp = 0,
		doze = 0,
		lastPosition = root.Position,
		visible = visible,
		mound = mound,
		farPoseAt = 0,
	}
end

function BeastAnimator.unregister(model: Model)
	entries[model] = nil
end

local function tryAddGuardian(instance: Instance)
	if not instance:IsA("BasePart") or instance:GetAttribute("Kind") ~= "Guardian" then
		return
	end
	local beastId = instance:GetAttribute("BeastId")
	local model = instance.Parent
	if
		type(beastId) ~= "string"
		or model == nil
		or not model:IsA("Model")
		or Beasts.ById[beastId] == nil
	then
		return
	end
	local nest = model.Parent
	local mound = nest and nest:FindFirstChild(`NestMound_{beastId}`)
	BeastAnimator.register(
		model,
		instance,
		Beasts.get(beastId).visual,
		Beasts.GuardianScale,
		nil,
		if mound and mound:IsA("BasePart") then mound else nil
	)
end

local function step(dt: number, t: number)
	local camera = Workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else Vector3.zero
	for model, e in entries do
		if model.Parent == nil or e.root.Parent == nil then
			entries[model] = nil
			continue
		end
		local position = e.root.Position
		local moved = (position - e.lastPosition).Magnitude
		e.lastPosition = position
		if e.visible then
			if not e.visible() then
				continue
			end
		elseif (position - eye).Magnitude > BeastAnimator.MaxDistance then
			-- Jauh: tanpa animasi, tetapi bagian tetap mengikuti akar yang digerakkan server (pose statis,
			-- 2x/detik). Tanpa ini penjaga yang berpatroli terlihat "lepas badan" dari kejauhan (uji Studio M16).
			if t >= e.farPoseAt then
				e.farPoseAt = t + BeastAnimator.FarPoseInterval
				BeastRig.applyPose(model, e.visual, e.scale, e.phase, 0, e.doze, t)
			end
			continue
		end
		if moved > 40 then
			moved = 0 -- teleport / muncul ulang: jangan ayun kaki satu putaran penuh
		end
		local speed = if dt > 0 then moved / dt else 0
		local chase = e.root:GetAttribute("State") == "chase"
		local dozing = e.mound ~= nil and e.mound:GetAttribute("Dozing") == true and not chase
		local targetDoze = if dozing then 1 else 0
		e.doze += (targetDoze - e.doze) * math.clamp(dt * 2, 0, 1)
		local targetAmp = if chase then 1 else BeastRigMath.amplitude(speed, e.scale)
		e.amp += (targetAmp - e.amp) * math.clamp(dt * 6, 0, 1)
		e.phase =
			BeastRigMath.advance(e.phase, moved + (if chase then dt * 6 * e.scale else 0), e.scale)
		BeastRig.applyPose(model, e.visual, e.scale, e.phase, e.amp, e.doze, t)
	end
end

function BeastAnimator.start()
	RunService.Heartbeat:Connect(function(dt)
		step(dt, os.clock())
	end)
	-- Jangan memblokir Main.client: dunia bisa terlambat (atau gagal) dibangun; pendamping tetap jalan.
	task.spawn(function()
		local world = Workspace:WaitForChild("World")
		for _, descendant in world:GetDescendants() do
			tryAddGuardian(descendant)
		end
		world.DescendantAdded:Connect(tryAddGuardian)
	end)
end

return BeastAnimator
