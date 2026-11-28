--!strict
-- Menggambar aura semua pemain (termasuk diri sendiri) berdasarkan atribut Player "Tier" dan "Level".
-- Efek dibuat lokal di tiap klien dari data di Auras.luau; tidak ada yang direplikasi dari server.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Auras = require(Shared:WaitForChild("Data"):WaitForChild("Auras"))

type Orbit = {
	weld: Weld,
	baseAngle: number, -- derajat
	radius: number,
	y: number,
	speed: number, -- derajat/detik
	bobAmp: number,
	bobSpeed: number,
}

type Rig = {
	folder: Folder,
	extras: { Instance }, -- benda yang menempel di karakter (attachment, lampu); dihapus bersama rig
	orbits: { Orbit },
	gather: ParticleEmitter, -- efek meditasi
}

local AuraController = {}

local rigs: { [Player]: Rig } = {}
local rebuildQueued: { [Player]: boolean } = {}

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

local function vec(t: { number }): Vector3
	return Vector3.new(t[1], t[2], t[3])
end

local function destroyRig(player: Player)
	local rig = rigs[player]
	if rig then
		rigs[player] = nil
		rig.folder:Destroy()
		for _, instance in rig.extras do
			instance:Destroy()
		end
	end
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

local function buildRig(player: Player)
	destroyRig(player)

	local character = player.Character
	if character == nil then
		return
	end
	local root = character:FindFirstChild("HumanoidRootPart")
		or character:WaitForChild("HumanoidRootPart", 5)
	if root == nil or not root:IsA("BasePart") or player.Character ~= character then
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
	local intensity = Auras.intensity(level)

	local folder = Instance.new("Folder")
	folder.Name = "AuraRig"
	folder.Parent = character

	-- Efek meditasi: percikan naik di sekitar tubuh, hanya menyala saat Meditating.
	local gatherAttachment = Instance.new("Attachment")
	gatherAttachment.Parent = root
	local gather = Instance.new("ParticleEmitter")
	gather.Texture = "rbxasset://textures/particles/sparkles_main.dna"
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

	local rig: Rig =
		{ folder = folder, extras = { gatherAttachment }, orbits = {}, gather = gather }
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

	for _, layer in spec.layers do
		if layer.kind == "emitter" then
			makeEmitter(rig, root, layer, intensity)
		elseif layer.kind == "orbit" then
			makeOrbitPart(layer, rig, root, level, intensity)
		elseif layer.kind == "trail" then
			makeTrail(rig, layer, root)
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

function AuraController.start()
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
	Players.PlayerAdded:Connect(watchPlayer)
	Players.PlayerRemoving:Connect(function(player)
		destroyRig(player)
		rebuildQueued[player] = nil
	end)

	RunService.Heartbeat:Connect(function()
		local t = os.clock()
		for _, rig in rigs do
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
