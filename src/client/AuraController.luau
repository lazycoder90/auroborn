--!strict
-- Menggambar aura semua pemain (termasuk diri sendiri) berdasarkan atribut Player "Tier" dan "Level".
-- Efek dibuat lokal di tiap klien dari data di Auras.luau; tidak ada yang direplikasi dari server.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AuraLod = require(Shared:WaitForChild("AuraLod"))
local BeastAnimator = require(script.Parent.BeastAnimator)
local BeastRig = require(Shared:WaitForChild("BeastRig"))
local BeastRigMath = require(Shared:WaitForChild("BeastRigMath"))
local Beasts = require(Shared:WaitForChild("Data"):WaitForChild("Beasts"))
local EggMath = require(Shared:WaitForChild("EggMath"))
local Prefs = require(script.Parent.Prefs)
local Assets = require(Shared:WaitForChild("Data"):WaitForChild("Assets"))
local Auras = require(Shared:WaitForChild("Data"):WaitForChild("Auras"))
local UserInputService = game:GetService("UserInputService")

type Orbit = {
	weld: Weld,
	baseAngle: number, -- derajat
	radius: number,
	y: number,
	speed: number, -- derajat/detik
	bobAmp: number,
	bobSpeed: number,
}

type Statue = {
	weld: Weld,
	base: CFrame,
	bobAmp: number,
	bobSpeed: number,
	flapDeg: number,
	flapSpeed: number,
	flapSign: number,
}

type Bolt = {
	a1: Attachment,
	beam: Beam,
	reach: number,
	interval: { number },
	nextAt: number,
	offAt: number,
}

-- Pembawa yang berputar terus (cakram, pita, roda pedang).
type Spinner = { weld: Weld, base: CFrame, speed: number, axis: string }

-- Sendi salinan avatar yang meniru sendi pemilik.
-- Avatar lama memakai Motor6D, avatar baru AnimationConstraint; keduanya punya `Transform`.
type Joint = Motor6D | AnimationConstraint
type Mimic = { src: Joint, dst: Joint }

-- Roh binatang (bagian anchored): akarnya ditaruh relatif akar pemilik tiap frame.
type Follower = { body: BasePart, offset: CFrame, bobAmp: number, bobSpeed: number }

type Footstep = {
	texture: string,
	color: Color3,
	from: number,
	to: number,
	life: number,
	stride: number,
	last: Vector3?,
}

type Step = { part: Part, images: { ImageLabel }, born: number, step: Footstep }

type Rig = {
	folder: Folder,
	root: BasePart,
	humanoid: Humanoid?,
	groundY: number, -- tanah relatif akar avatar (negatif), diukur dari tinggi pinggul avatar ini
	spinners: { Spinner },
	mimics: { Mimic },
	followers: { Follower },
	footstep: Footstep?,
	hipConn: RBXScriptConnection?, -- tinggi pinggul berubah (duduk meditasi): tanah relatif akar ikut berubah
	statues: { Statue },
	bolts: { Bolt },
	extras: { Instance }, -- benda yang menempel di karakter (attachment, lampu); dihapus bersama rig
	orbits: { Orbit },
	gather: ParticleEmitter, -- efek meditasi
}

local AuraController = {}

local rigs: { [Player]: Rig } = {}
local lodOf: { [Player]: string } = {} -- "full" | "lite" | "none" (default full)
local rebuildQueued: { [Player]: boolean } = {}

-- Cakram jejak langkah yang sedang mekar (semua pemain); dibatasi supaya kerumunan tidak menumpuk instance.
local steps: { Step } = {}
local MAX_STEPS = 24
local stepFolder: Folder? = nil

-- Warna kosmetik pemain yang sedang dibangun (nil = warna asli tingkat). Diisi buildRig dari atribut "AuraTint".
local tintColor: Color3? = nil

local function rgb(c: { number }): Color3
	local base = Color3.fromRGB(c[1], c[2], c[3])
	if tintColor then
		return base:Lerp(tintColor, 0.7)
	end
	return base
end

-- Warna asli tanpa tint (benda gelap seperti awan petir tidak diwarnai ulang supaya tetap terbaca).
local function rgbRaw(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

local function vec(t: { number }): Vector3
	return Vector3.new(t[1], t[2], t[3])
end

local function destroyRig(player: Player)
	local rig = rigs[player]
	if rig then
		rigs[player] = nil
		if rig.hipConn then
			rig.hipConn:Disconnect()
		end
		rig.folder:Destroy()
		for _, instance in rig.extras do
			instance:Destroy()
		end
	end
end

local function num(value: any, level: number): number
	return if type(value) == "table" then Auras.grow(value, level) else value
end

-- Bagian efek: tidak bertabrakan, tanpa massa, tanpa bayangan.
local function fxPart(): Part
	local part = Instance.new("Part")
	part.Anchored = false
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	return part
end

local function weldTo(root: BasePart, part: BasePart, c0: CFrame): Weld
	local weld = Instance.new("Weld")
	weld.Part0 = root
	weld.Part1 = part
	weld.C0 = c0
	weld.Parent = part
	return weld
end

-- Gambar berpendar di kedua sisi cakram (SurfaceGui tanpa pengaruh cahaya dunia).
local function discImages(
	part: BasePart,
	texture: string,
	color: Color3,
	transparency: number,
	brightness: number
): { ImageLabel }
	local images = {}
	for _, face in { Enum.NormalId.Top, Enum.NormalId.Bottom } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.LightInfluence = 0
		gui.Brightness = brightness
		gui.CanvasSize = Vector2.new(256, 256)
		gui.Parent = part
		local image = Instance.new("ImageLabel")
		image.Size = UDim2.fromScale(1, 1)
		image.BackgroundTransparency = 1
		image.Image = texture
		image.ImageColor3 = color
		image.ImageTransparency = transparency
		image.Parent = gui
		table.insert(images, image)
	end
	return images
end

-- Titik di belakang kepala salinan avatar tingkat ini (untuk halo raksasa).
local function ghostHeadOffset(rig: Rig, spec: Auras.Tier, level: number): Vector3
	for _, layer in spec.layers do
		if layer.kind == "ghost" then
			local scale = Auras.scaleOf(layer, level)
			return Vector3.new(
				0,
				Auras.ghostHeight(scale, layer.lift, -rig.groundY) + 1.6 * scale,
				num(layer.back, level) + 0.7 * scale
			)
		end
	end
	return Vector3.new(0, 4, 2)
end

-- Cakram bergambar yang berputar: datar di tanah, atau tegak (angles) sebagai matahari/halo.
local function makeRing(
	rig: Rig,
	layer: any,
	root: BasePart,
	spec: Auras.Tier,
	level: number,
	intensity: number
)
	local texture = Assets.texture(layer.texture)
	if texture == "" then
		return
	end
	local diameter = num(layer.diameter, level)
	local part = fxPart()
	part.Transparency = 1
	part.Size = Vector3.new(diameter, 0.05, diameter)
	local offset = if layer.headOfGhost
		then ghostHeadOffset(rig, spec, level)
		elseif layer.ground then Vector3.new(0, rig.groundY + layer.ground, 0)
		else vec(layer.offset)
	local angles = layer.angles or { 0, 0, 0 }
	local base = CFrame.new(offset)
		* CFrame.Angles(math.rad(angles[1]), math.rad(angles[2]), math.rad(angles[3]))
	local weld = weldTo(root, part, base)
	discImages(
		part,
		texture,
		if layer.raw then rgbRaw(layer.color) else rgb(layer.color),
		math.clamp(layer.transparency + (1 - intensity) * 0.25, 0, 1),
		if layer.dark then 1 else 1.3 + intensity
	)
	part.Parent = rig.folder
	if layer.spin ~= 0 then
		table.insert(rig.spinners, { weld = weld, base = base, speed = layer.spin, axis = "y" })
	end
end

-- Pita Qi: berkas melengkung dari lingkaran di tanah menuju tubuh, seluruhnya berputar.
local function makeRibbon(rig: Rig, layer: any, root: BasePart, level: number, intensity: number)
	local carrier = fxPart()
	carrier.Transparency = 1
	carrier.Size = Vector3.new(0.2, 0.2, 0.2)
	local weld = weldTo(root, carrier, CFrame.identity)
	carrier.Parent = rig.folder
	table.insert(
		rig.spinners,
		{ weld = weld, base = CFrame.identity, speed = layer.speed, axis = "y" }
	)

	local target = Instance.new("Attachment")
	target.CFrame = CFrame.fromMatrix(Vector3.new(0, layer.y1, 0), Vector3.yAxis, -Vector3.xAxis)
	target.Parent = carrier
	local count = Auras.orbitCount(layer, level)
	local radius = num(layer.radius, level)
	local texture = Assets.texture("beam")
	for i = 1, count do
		local a = (i - 1) / count * math.pi * 2
		local position = Vector3.new(math.cos(a) * radius, layer.y0, math.sin(a) * radius)
		local tangent = Vector3.new(-math.sin(a), 0, math.cos(a))
		local source = Instance.new("Attachment")
		source.CFrame = CFrame.fromMatrix(position, tangent, Vector3.yAxis)
		source.Parent = carrier
		local beam = Instance.new("Beam")
		beam.Attachment0 = source
		beam.Attachment1 = target
		beam.CurveSize0 = layer.curve
		beam.CurveSize1 = layer.curve * 0.5
		beam.Width0 = layer.width
		beam.Width1 = 0.15
		beam.Color = ColorSequence.new(rgb(layer.color))
		beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.25, 0.5 - 0.3 * intensity),
			NumberSequenceKeypoint.new(1, 0.1),
		})
		beam.LightEmission = 0.8
		beam.LightInfluence = 0
		beam.FaceCamera = true
		beam.Segments = 24
		if texture ~= "" then
			beam.Texture = texture
			beam.TextureMode = Enum.TextureMode.Stretch
			beam.TextureLength = 1
			beam.TextureSpeed = 1.2
		end
		beam.Parent = carrier
	end
end

-- Roda benda (pedang) tegak di punggung, berputar pada sumbu depan-belakang.
local function makeFan(rig: Rig, layer: any, root: BasePart, level: number, intensity: number)
	local carrier = fxPart()
	carrier.Transparency = 1
	carrier.Size = Vector3.new(0.2, 0.2, 0.2)
	local base = CFrame.new(vec(layer.offset))
	local weld = weldTo(root, carrier, base)
	carrier.Parent = rig.folder
	table.insert(rig.spinners, { weld = weld, base = base, speed = layer.speed, axis = "z" })
	local count = Auras.orbitCount(layer, level)
	for i = 1, count do
		local blade = fxPart()
		blade.Material = Enum.Material.Neon
		blade.Color = rgb(layer.color)
		blade.Transparency = layer.transparency
		blade.Size = vec(layer.size) * (0.85 + 0.3 * intensity)
		weldTo(
			carrier,
			blade,
			CFrame.Angles(0, 0, (i - 1) / count * math.pi * 2) * CFrame.new(0, layer.radius, 0)
		)
		blade.Parent = rig.folder
	end
end

-- Salinan tembus pandang avatar pemain (Jiwa Kembar / raksasa Dharma). Hanya bagian tubuh dan sendinya
-- yang disalin; sendi salinan meniru sendi pemilik tiap frame.
local function makeGhost(rig: Rig, layer: any, character: Model, root: BasePart, level: number)
	local wasArchivable = character.Archivable
	character.Archivable = true
	local clone = character:Clone()
	character.Archivable = wasArchivable
	clone.Name = "AuraGhost"
	for _, child in clone:GetChildren() do
		if not child:IsA("BasePart") then
			child:Destroy()
		end
	end
	local sources: { [string]: Joint } = {}
	for _, part in character:GetChildren() do
		if part:IsA("BasePart") then
			for _, joint in part:GetChildren() do
				if joint:IsA("Motor6D") or joint:IsA("AnimationConstraint") then
					sources[`{part.Name}/{joint.Name}`] = joint
				end
			end
		end
	end
	local color = rgb(layer.color)
	local transparency = num(layer.transparency, level)
	local pairsFound: { Mimic } = {}
	local newJoints: { { motor: Motor6D, parent: BasePart } } = {}
	local doomed: { Instance } = {}
	for _, part in clone:GetChildren() do
		if not part:IsA("BasePart") then
			continue
		end
		for _, child in part:GetChildren() do
			if child:IsA("Motor6D") then
				local src = sources[`{part.Name}/{child.Name}`]
				if src then
					table.insert(pairsFound, { src = src, dst = child })
				end
			elseif child:IsA("AnimationConstraint") then
				-- Avatar baru: sendi diganti Motor6D dari dua titik sendinya, supaya salinan utuh tanpa
				-- Humanoid dan puluhan Attachment tubuh (dan efek yang menempel padanya) tidak ikut tersalin.
				local a0, a1 = child.Attachment0, child.Attachment1
				local p0 = if a0 then a0.Parent else nil
				local p1 = if a1 then a1.Parent else nil
				if a0 and a1 and p0 and p1 and p0:IsA("BasePart") and p1:IsA("BasePart") then
					local motor = Instance.new("Motor6D")
					motor.Name = child.Name
					motor.Part0 = p0
					motor.Part1 = p1
					motor.C0 = a0.CFrame
					motor.C1 = a1.CFrame
					table.insert(newJoints, { motor = motor, parent = part })
					local src = sources[`{part.Name}/{child.Name}`]
					if src then
						table.insert(pairsFound, { src = src, dst = motor })
					end
				end
				table.insert(doomed, child)
			elseif child:IsA("Attachment") then
				table.insert(doomed, child) -- dihapus setelah semua sendi dibaca
			elseif child:IsA("SpecialMesh") then
				child.TextureId = ""
			else
				child:Destroy()
			end
		end
		part.Anchored = false
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
		part.CastShadow = false
		part.Material = Enum.Material.Neon -- ForceField nyaris tak terlihat di senja (uji Studio)
		part.Color = color
		part.Transparency = if part.Name == "HumanoidRootPart" then 1 else transparency
		if part:IsA("MeshPart") then
			part.TextureID = ""
		end
	end
	for _, joint in newJoints do
		joint.motor.Parent = joint.parent
	end
	for _, instance in doomed do
		instance:Destroy()
	end
	local cloneRoot = clone:FindFirstChild("HumanoidRootPart")
	if cloneRoot == nil or not cloneRoot:IsA("BasePart") then
		clone:Destroy()
		return
	end
	local scale = Auras.scaleOf(layer, level)
	clone.Parent = rig.folder
	-- Avatar pemain lain bisa belum selesai dimuat: bagian tanpa sendi akan jatuh menembus dunia.
	local connected: { [Instance]: boolean } = { [cloneRoot] = true }
	for _, part in cloneRoot:GetConnectedParts(true) do
		connected[part] = true
	end
	for _, part in clone:GetChildren() do
		if not connected[part] then
			part:Destroy()
		end
	end
	clone:ScaleTo(scale)
	local base =
		CFrame.new(0, Auras.ghostHeight(scale, layer.lift, -rig.groundY), num(layer.back, level))
	local weld = weldTo(root, cloneRoot, base)
	for _, pair in pairsFound do
		table.insert(rig.mimics, pair)
	end
	local bob = layer.bob or { 0, 0 }
	if bob[1] ~= 0 then
		table.insert(rig.statues, {
			weld = weld,
			base = base,
			bobAmp = bob[1],
			bobSpeed = bob[2],
			flapDeg = 0,
			flapSpeed = 0,
			flapSign = 1,
		})
	end
end

-- Roh binatang raksasa dari spesies pendamping pemain (atau `fallback`), dianimasikan BeastAnimator.
local function makeBeast(rig: Rig, layer: any, player: Player, root: BasePart, level: number)
	local egg = EggMath.parseCompanionKey(player:GetAttribute("Companion"))
	local beast = (if egg then Beasts.ById[egg.beastId] else nil) or Beasts.ById[layer.fallback]
	if beast == nil then
		return
	end
	local scale = Auras.scaleOf(layer, level)
	local model, body = BeastRig.build(beast.visual, scale, { name = "AuraBeast" })
	local color = rgb(layer.color)
	local transparency = num(layer.transparency, level)
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			-- Warna asli bagian (badan/aksen/mata) dicampur warna roh, supaya bentuk binatang tetap
			-- terbaca; satu warna rata membuatnya jadi gumpalan putih (uji Studio).
			part.Material = Enum.Material.Neon
			part.Color = part.Color:Lerp(color, 0.55)
			part.Transparency = transparency
			part.CastShadow = false
		end
	end
	local offset = CFrame.new(
		0,
		rig.groundY + BeastRigMath.groundOffset(beast.visual, scale) + layer.lift,
		num(layer.back, level)
	)
	body.CFrame = root.CFrame * offset
	BeastRig.applyPose(model, beast.visual, scale, 0, 0, 0, 0) -- jangan sempat tergambar di titik asal dunia
	model.Parent = rig.folder
	BeastAnimator.register(model, body, beast.visual, scale, function()
		return true
	end)
	local bob = layer.bob or { 0, 0 }
	table.insert(
		rig.followers,
		{ body = body, offset = offset, bobAmp = bob[1], bobSpeed = bob[2] }
	)
end

local function spawnStep(step: Footstep, position: Vector3, now: number)
	if #steps >= MAX_STEPS then
		return
	end
	local folder = stepFolder
	if folder == nil or folder.Parent == nil then
		local created = Instance.new("Folder")
		created.Name = "AuraSteps"
		created.Parent = workspace
		stepFolder = created
		folder = created
	end
	local part = fxPart()
	part.Anchored = true
	part.Transparency = 1
	part.Size = Vector3.new(step.from, 0.05, step.from)
	part.CFrame = CFrame.new(position) * CFrame.Angles(0, math.random() * math.pi * 2, 0)
	local images = discImages(part, step.texture, step.color, 0.1, 2)
	part.Parent = folder
	table.insert(steps, { part = part, images = images, born = now, step = step })
end

local function makeEmitter(rig: Rig, parent: BasePart, layer: any, intensity: number)
	local attachment = Instance.new("Attachment")
	attachment.Position = vec(layer.offset)
	attachment.Parent = parent
	table.insert(rig.extras, attachment)

	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = layer.texture
	emitter.Color = ColorSequence.new(rgb(layer.color), rgb(layer.color2 or layer.color))
	emitter.Rate = layer.rate * intensity
	emitter.Lifetime = NumberRange.new(layer.lifetime[1], layer.lifetime[2])
	emitter.Speed = NumberRange.new(layer.speed[1], layer.speed[2])
	local sizeScale = 0.8 + 0.4 * intensity
	emitter.Size = NumberSequence.new(layer.size[1] * sizeScale, layer.size[2] * sizeScale)
	emitter.Transparency = NumberSequence.new(layer.transparency[1], layer.transparency[2])
	emitter.LightEmission = layer.lightEmission
	emitter.SpreadAngle = Vector2.new(layer.spread, layer.spread)
	emitter.Acceleration = vec(layer.accel)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-60, 60)
	emitter.LockedToPart = false
	emitter.Parent = attachment
end

local function makeOrbitPart(layer: any, rig: Rig, root: BasePart, level: number, intensity: number)
	local count = Auras.orbitCount(layer, level)
	for i = 1, count do
		local part = Instance.new("Part")
		part.Anchored = false
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
		part.CastShadow = false
		part.Material = Enum.Material.Neon
		part.Color = rgb(layer.color)
		part.Transparency = layer.transparency
		part.Shape = if layer.shape == "ball" then Enum.PartType.Ball else Enum.PartType.Block
		part.Size = vec(layer.size) * (0.85 + 0.3 * intensity)

		local weld = Instance.new("Weld")
		weld.Part0 = root
		weld.Part1 = part
		weld.Parent = part
		part.Parent = rig.folder

		local bob = layer.bob or { 0, 0 }
		table.insert(rig.orbits, {
			weld = weld,
			baseAngle = (i - 1) * 360 / count,
			radius = layer.radius,
			y = layer.y,
			speed = layer.speed,
			bobAmp = bob[1],
			bobSpeed = bob[2],
		})
	end
end

-- Benda diam menempel di tubuh (siluet, awan, lingkaran cahaya, sayap, pilar) dengan goyang/kepak opsional.
local function makeStatue(rig: Rig, layer: any, root: BasePart, intensity: number)
	for _, spec in layer.parts do
		local part = Instance.new("Part")
		part.Anchored = false
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
		part.CastShadow = false
		part.Material = if spec.material == "SmoothPlastic"
			then Enum.Material.SmoothPlastic
			else Enum.Material.Neon
		part.Color = if spec.material == "SmoothPlastic"
			then rgbRaw(spec.color)
			else rgb(spec.color)
		part.Transparency = math.clamp(spec.transparency + (1 - intensity) * 0.25, 0, 1)
		part.Shape = if spec.shape == "ball"
			then Enum.PartType.Ball
			elseif spec.shape == "cylinder" then Enum.PartType.Cylinder
			else Enum.PartType.Block
		part.Size = vec(spec.size)

		local angles = spec.angles or { 0, 0, 0 }
		local base = CFrame.new(vec(spec.offset))
			* CFrame.Angles(math.rad(angles[1]), math.rad(angles[2]), math.rad(angles[3]))
		local weld = Instance.new("Weld")
		weld.Part0 = root
		weld.Part1 = part
		weld.C0 = base
		weld.Parent = part
		part.Parent = rig.folder

		local bob = spec.bob or { 0, 0 }
		local flap = spec.flap or { 0, 0, 1 }
		-- Benda statis (pilar, lingkaran tanpa goyang) tidak perlu diperbarui tiap frame.
		if bob[1] ~= 0 or flap[1] ~= 0 then
			table.insert(rig.statues, {
				weld = weld,
				base = base,
				bobAmp = bob[1],
				bobSpeed = bob[2],
				flapDeg = flap[1],
				flapSpeed = flap[2],
				flapSign = flap[3] or 1,
			})
		end
	end
end

-- Petir: berkas yang menyala sesaat pada selang acak dari awan ke titik acak di tanah sekitar pemain.
local function makeBolt(rig: Rig, layer: any, root: BasePart)
	local a0 = Instance.new("Attachment")
	a0.Position = vec(layer.from)
	a0.Parent = root
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -3, 0)
	a1.Parent = root
	table.insert(rig.extras, a0)
	table.insert(rig.extras, a1)

	local beam = Instance.new("Beam")
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.Color = ColorSequence.new(rgb(layer.color))
	local boltTexture = Assets.texture("bolt")
	if boltTexture ~= "" then
		beam.Texture = boltTexture
		beam.TextureMode = Enum.TextureMode.Stretch
		beam.TextureLength = 1
		beam.Width0 = 1.6
		beam.Width1 = 0.9
	else
		beam.Width0 = 0.4
		beam.Width1 = 0.12
	end
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.FaceCamera = true
	beam.Segments = 20
	beam.Enabled = false
	beam.Parent = rig.folder
	table.insert(rig.bolts, {
		a1 = a1,
		beam = beam,
		reach = layer.reach,
		interval = layer.interval,
		nextAt = os.clock() + math.random() * layer.interval[2],
		offAt = 0,
	})
end

local function makeTrail(rig: Rig, layer: any, root: BasePart)
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(-layer.width / 2, layer.y, 0)
	a0.Parent = root
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(layer.width / 2, layer.y, 0)
	a1.Parent = root
	table.insert(rig.extras, a0)
	table.insert(rig.extras, a1)

	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Lifetime = layer.lifetime
	trail.Color = ColorSequence.new(rgb(layer.color))
	trail.Transparency = NumberSequence.new(0.2, 1)
	trail.LightEmission = 1
	trail.FaceCamera = true
	trail.MinLength = 0.1
	trail.Parent = rig.folder
end

-- Diisi setelah queueRebuild didefinisikan (buildRig dan queueRebuild saling memanggil).
local queueRebuildRef: (Player) -> () = function(_: Player) end

local function buildRig(player: Player)
	destroyRig(player)

	local character = player.Character
	if character == nil then
		return
	end
	local root = character:FindFirstChild("HumanoidRootPart")
		or character:WaitForChild("HumanoidRootPart", 5)
	if
		root == nil
		or not root:IsA("BasePart")
		or player.Character ~= character
		or player.Parent == nil -- keluar selagi menunggu: jangan tinggalkan rig yatim
	then
		return
	end

	local tier = player:GetAttribute("Tier")
	local level = player:GetAttribute("Level")
	if type(tier) ~= "number" or type(level) ~= "number" then
		return
	end
	local spec = Auras.Tiers[tier]
	if spec == nil then
		return
	end
	local lod = lodOf[player] or "full"
	if lod == "none" then
		return -- di luar anggaran/terlalu jauh: tanpa aura (rig sudah dihancurkan di atas)
	end
	local intensity = Auras.intensity(level)
	local tintHex = player:GetAttribute("AuraTint")
	tintColor = nil
	if type(tintHex) == "string" and #tintHex == 7 then
		local okTint, parsed = pcall(Color3.fromHex, tintHex)
		if okTint then
			tintColor = parsed
		end
	end

	-- buildRig bisa yield (WaitForChild): dua pemanggilan beruntun tidak boleh meninggalkan rig yatim.
	destroyRig(player)
	local folder = Instance.new("Folder")
	folder.Name = "AuraRig"
	folder.Parent = character

	-- Efek meditasi: percikan naik di sekitar tubuh, hanya menyala saat Meditating.
	local gatherAttachment = Instance.new("Attachment")
	gatherAttachment.Parent = root
	local gather = Instance.new("ParticleEmitter")
	gather.Texture = Assets.texture("spark")
	gather.Color = ColorSequence.new(Color3.fromRGB(190, 225, 255), Color3.fromRGB(255, 255, 255))
	gather.Rate = 18
	gather.Lifetime = NumberRange.new(1.2, 2)
	gather.Speed = NumberRange.new(0.5, 1.5)
	gather.Size = NumberSequence.new(0.3, 0)
	gather.Transparency = NumberSequence.new(0, 1)
	gather.LightEmission = 1
	gather.SpreadAngle = Vector2.new(180, 180)
	gather.Acceleration = Vector3.new(0, 2, 0)
	gather.Enabled = player:GetAttribute("Meditating") == true
	gather.Parent = gatherAttachment

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local rig: Rig = {
		folder = folder,
		root = root,
		humanoid = humanoid,
		groundY = if humanoid and humanoid.RigType == Enum.HumanoidRigType.R15
			then -(humanoid.HipHeight + root.Size.Y / 2)
			else -3,
		spinners = {},
		mimics = {},
		followers = {},
		footstep = nil,
		hipConn = if humanoid
			then humanoid:GetPropertyChangedSignal("HipHeight"):Connect(function()
				queueRebuildRef(player)
			end)
			else nil,
		statues = {},
		bolts = {},
		extras = { gatherAttachment },
		orbits = {},
		gather = gather,
	}
	rigs[player] = rig

	if spec.light then
		local light = Instance.new("PointLight")
		light.Name = "AuraLight"
		light.Color = rgb(spec.light.color)
		light.Brightness = spec.light.brightness * intensity
		light.Range = spec.light.range
		light.Shadows = false
		light.Parent = root
		table.insert(rig.extras, light)
	end

	-- Mahkota King (semua tingkat): bagian dari data Auras.Crown (detail penuh dan ringan).
	if lod ~= "none" and player:GetAttribute("KingRank") == 1 then -- mahkota = identitas: tampil juga di detail ringan
		makeStatue(rig, Auras.Crown, root, 1)
	end

	local liteEmitterDone = false
	for _, layer in spec.layers do
		if not Auras.unlocked(layer, level) then
			continue -- wujud dirakit bertahap: lapisan ini baru muncul di level lebih tinggi
		end
		if lod == "lite" then
			-- Detail ringan: satu emitter pertama + lapisan siluet (`lite`), supaya wujud tetap terbaca
			-- dari jauh tanpa salinan avatar/roh binatang yang mahal.
			if layer.kind == "emitter" then
				if not liteEmitterDone then
					liteEmitterDone = true
					makeEmitter(rig, root, layer, intensity * 0.6)
				end
				continue
			elseif layer.lite ~= true then
				continue
			end
		end
		if layer.kind == "ring" then
			makeRing(rig, layer, root, spec, level, intensity)
		elseif layer.kind == "ribbon" then
			makeRibbon(rig, layer, root, level, intensity)
		elseif layer.kind == "fan" then
			makeFan(rig, layer, root, level, intensity)
		elseif layer.kind == "ghost" then
			makeGhost(rig, layer, character, root, level)
		elseif layer.kind == "beast" then
			makeBeast(rig, layer, player, root, level)
		elseif layer.kind == "footstep" then
			local texture = Assets.texture(layer.texture)
			if texture ~= "" then
				rig.footstep = {
					texture = texture,
					color = rgb(layer.color),
					from = layer.diameter[1],
					to = layer.diameter[2],
					life = layer.lifetime,
					stride = layer.stride,
					last = nil,
				}
			end
		elseif layer.kind == "emitter" then
			makeEmitter(rig, root, layer, intensity)
		elseif layer.kind == "orbit" then
			makeOrbitPart(layer, rig, root, level, intensity)
		elseif layer.kind == "trail" then
			makeTrail(rig, layer, root)
		elseif layer.kind == "statue" then
			makeStatue(rig, layer, root, intensity)
		elseif layer.kind == "bolt" then
			makeBolt(rig, layer, root)
		end
	end
end

local function queueRebuild(player: Player)
	if rebuildQueued[player] then
		return
	end
	rebuildQueued[player] = true
	task.defer(function()
		rebuildQueued[player] = nil
		if player.Parent ~= nil then
			buildRig(player)
		end
	end)
end

queueRebuildRef = queueRebuild

local function watchPlayer(player: Player)
	player.CharacterAdded:Connect(function()
		queueRebuild(player)
	end)
	player.CharacterRemoving:Connect(function()
		destroyRig(player)
	end)
	player:GetAttributeChangedSignal("Tier"):Connect(function()
		queueRebuild(player)
	end)
	player:GetAttributeChangedSignal("Level"):Connect(function()
		queueRebuild(player)
	end)
	player:GetAttributeChangedSignal("AuraTint"):Connect(function()
		queueRebuild(player)
	end)
	player:GetAttributeChangedSignal("KingRank"):Connect(function()
		queueRebuild(player)
	end)
	player:GetAttributeChangedSignal("Companion"):Connect(function()
		queueRebuild(player) -- roh binatang tingkat 6 mengikuti spesies pendamping
	end)
	player:GetAttributeChangedSignal("Meditating"):Connect(function()
		local rig = rigs[player]
		if rig then
			rig.gather.Enabled = player:GetAttribute("Meditating") == true
		end
	end)
	if player.Character then
		queueRebuild(player)
	end
end

-- Menghitung tingkat detail tiap pemain (jarak ke kamera + anggaran perangkat); membangun ulang rig hanya yang berubah.
local function updateLod()
	local camera = workspace.CurrentCamera
	if camera == nil then
		return
	end
	local touchOnly = (UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled)
		or Prefs.flag("lowFx") -- "Low effects" (M19) memakai anggaran perangkat lemah
	local qualityLevel: number? = nil
	local okQ, q = pcall(function()
		return UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value
	end)
	if okQ and type(q) == "number" and q > 0 then
		qualityLevel = q
	end
	local budget = AuraLod.budgetFor(touchOnly, qualityLevel)
	local entries: { AuraLod.Entry } = {}
	local byId: { [number]: Player } = {}
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			table.insert(entries, {
				id = player.UserId,
				distance = (root.Position - camera.CFrame.Position).Magnitude,
				isLocal = player == Players.LocalPlayer,
			})
			byId[player.UserId] = player
		end
	end
	local lodSnapshot: { [number]: string } = {}
	for player, level in lodOf do
		lodSnapshot[player.UserId] = level
	end
	local assigned =
		AuraLod.assign(entries, budget.full, budget.lite, AuraLod.MaxDistance, lodSnapshot)
	for id, level in assigned do
		local player = byId[id]
		if player and (lodOf[player] or "full") ~= level then
			lodOf[player] = level
			queueRebuild(player)
		end
	end
end

-- Tingkat detail aura pemain ("full" | "lite" | "none"); dipakai FlightController untuk jejak pedang (M15).
function AuraController.lodOf(player: Player): string
	return lodOf[player] or "full"
end

function AuraController.start()
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
	Players.PlayerAdded:Connect(watchPlayer)
	Players.PlayerRemoving:Connect(function(player)
		destroyRig(player)
		rebuildQueued[player] = nil
		lodOf[player] = nil
	end)

	local lodTimer = 0
	RunService.Heartbeat:Connect(function(dt)
		lodTimer += dt
		if lodTimer >= 1 then
			lodTimer = 0
			updateLod()
		end
		local t = os.clock()
		for i = #steps, 1, -1 do
			local st = steps[i]
			local k = (t - st.born) / st.step.life
			if k >= 1 or st.part.Parent == nil then
				st.part:Destroy()
				table.remove(steps, i)
			else
				local d = st.step.from + (st.step.to - st.step.from) * k
				st.part.Size = Vector3.new(d, 0.05, d)
				for _, image in st.images do
					image.ImageTransparency = 0.1 + 0.9 * k
				end
			end
		end
		for _, rig in rigs do
			for _, st in rig.statues do
				local bob = Vector3.new(0, math.sin(t * st.bobSpeed) * st.bobAmp, 0)
				local flap = math.rad(math.sin(t * st.flapSpeed) * st.flapDeg * st.flapSign)
				st.weld.C0 = CFrame.new(bob) * st.base * CFrame.Angles(0, 0, flap)
			end
			for _, bolt in rig.bolts do
				if bolt.beam.Enabled then
					if t >= bolt.offAt then
						bolt.beam.Enabled = false
					end
				elseif t >= bolt.nextAt then
					bolt.a1.Position = Vector3.new(
						(math.random() * 2 - 1) * bolt.reach,
						-3,
						(math.random() * 2 - 1) * bolt.reach
					)
					bolt.beam.CurveSize0 = (math.random() * 2 - 1) * 1.2
					bolt.beam.CurveSize1 = (math.random() * 2 - 1) * 1.2
					bolt.beam.Enabled = true
					bolt.offAt = t + 0.12
					bolt.nextAt = t
						+ bolt.interval[1]
						+ math.random() * (bolt.interval[2] - bolt.interval[1])
				end
			end
			for _, sp in rig.spinners do
				local angle = math.rad(sp.speed * t)
				sp.weld.C0 = sp.base
					* (
						if sp.axis == "z"
							then CFrame.Angles(0, 0, angle)
							else CFrame.Angles(0, angle, 0)
					)
			end
			for _, m in rig.mimics do
				(m.dst :: any).Transform = (m.src :: any).Transform
			end
			for _, f in rig.followers do
				f.body.CFrame = rig.root.CFrame
					* f.offset
					* CFrame.new(0, math.sin(t * f.bobSpeed) * f.bobAmp, 0)
			end
			local footstep = rig.footstep
			if footstep and rig.root.Parent ~= nil then
				local position = rig.root.Position
				local last = footstep.last
				local grounded = rig.humanoid == nil
					or rig.humanoid.FloorMaterial ~= Enum.Material.Air
				if last == nil then
					footstep.last = position
				elseif (position - last).Magnitude >= footstep.stride then
					footstep.last = position
					if grounded then
						spawnStep(footstep, position + Vector3.new(0, rig.groundY + 0.08, 0), t)
					end
				end
			end
			for _, o in rig.orbits do
				local a = math.rad(o.baseAngle + o.speed * t)
				local y = o.y + math.sin(t * o.bobSpeed + o.baseAngle) * o.bobAmp
				-- Rotasi -a membuat sumbu Z benda menyinggung lingkaran (garis putus-putus searah putaran).
				o.weld.C0 = CFrame.new(math.cos(a) * o.radius, y, math.sin(a) * o.radius)
					* CFrame.Angles(0, -a, 0)
			end
		end
	end)
end

return AuraController
