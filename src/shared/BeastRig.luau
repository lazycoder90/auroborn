--!strict
-- Rig binatang primitif (M16), dipakai server (penjaga sarang) dan klien (pendamping). Semua bagian
-- anchored + non-kolisi; hanya akar ("Body", bisa diberi nama lain) yang digerakkan pemilik rig,
-- bagian lain ditata `applyPose` dari pose BeastRigMath (klien, tiap frame). Server tidak pernah
-- memindahkan bagian selain akar.

local Beasts = require(script.Parent.Data.Beasts)
local BeastRigMath = require(script.Parent.BeastRigMath)

local BeastRig = {}

export type Options = {
	name: string, -- nama Model
	rootName: string?, -- nama bagian akar (default "Body")
	glow: boolean?, -- aksen Neon (kelangkaan tinggi)
	parent: Instance?,
}

local SHAPES: { [string]: Enum.PartType } = {
	Block = Enum.PartType.Block,
	Ball = Enum.PartType.Ball,
	Cylinder = Enum.PartType.Cylinder,
}

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

local function v3(v: { number }, scale: number): Vector3
	return Vector3.new(v[1] * scale, v[2] * scale, v[3] * scale)
end

local function angles(v: { number }): CFrame
	return CFrame.Angles(v[1], v[2], v[3])
end

function BeastRig.colorOf(visual: Beasts.Visual, key: string): Color3
	if key == "accent" then
		return rgb(visual.accent)
	elseif key == "dark" then
		return rgb(visual.body):Lerp(Color3.new(0, 0, 0), 0.45)
	elseif key == "eye" then
		return rgb(visual.eye)
	end
	return rgb(visual.body)
end

-- CFrame bagian relatif akar dari pose (sudah diskalakan).
function BeastRig.poseCFrame(pose: BeastRigMath.Pose, scale: number): CFrame
	return CFrame.new(v3(pose.pivot, scale))
		* angles(pose.anim)
		* CFrame.new(v3(pose.arm, scale))
		* angles(pose.rot)
end

-- Membangun Model: akar = bagian "Body" (PrimaryPart), bagian lain di pose diam. Mengembalikan model dan akar.
function BeastRig.build(visual: Beasts.Visual, scale: number, options: Options): (Model, BasePart)
	local model = Instance.new("Model")
	model.Name = options.name
	local root: BasePart? = nil
	local parts: { [string]: BasePart } = {}
	for _, spec in visual.parts do
		local part = Instance.new("Part")
		part.Name = if spec.name == "Body" then (options.rootName or "Body") else spec.name
		part.Shape = SHAPES[spec.shape] or Enum.PartType.Block
		part.Size = v3(spec.size, scale)
		part.Color = BeastRig.colorOf(visual, spec.color)
		part.Material = if spec.color == "eye"
				or (spec.color == "accent" and options.glow == true)
			then Enum.Material.Neon
			else Enum.Material.SmoothPlastic
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = spec.color ~= "eye"
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Parent = model
		parts[spec.name] = part
		if spec.name == "Body" then
			root = part
		end
	end
	local body = root or model:FindFirstChildWhichIsA("BasePart")
	assert(body, "BeastRig.build: visual tanpa bagian")
	model.PrimaryPart = body
	BeastRig.applyPose(model, visual, scale, 0, 0, 0, 0)
	model.Parent = options.parent
	return model, body
end

-- Menata semua bagian selain akar dari CFrame akar saat ini (dipanggil klien tiap frame, atau sekali saat bangun).
function BeastRig.applyPose(
	model: Model,
	visual: Beasts.Visual,
	scale: number,
	phase: number,
	amp: number,
	doze: number,
	t: number
)
	local root = model.PrimaryPart
	if root == nil then
		return
	end
	local base = root.CFrame
	for _, spec in visual.parts do
		if spec.name == "Body" then
			continue
		end
		local part = model:FindFirstChild(spec.name)
		if part and part:IsA("BasePart") then
			part.CFrame = base
				* BeastRig.poseCFrame(BeastRigMath.pose(spec, phase, amp, doze, t), scale)
		end
	end
end

return BeastRig
