--!strict
-- Pendamping binatang (M15), digambar LOKAL untuk semua pemain dari atribut Player "Companion"
-- ("beastId:rarity:sizeId", ditulis server). Model primitif dari Beasts.visual, anchored + non-kolisi,
-- mengikuti pemiliknya dengan lerp dan ayunan kecil. Kelangkaan >= GlowRarity: aksen Neon + cahaya.
-- LOD mengikuti aura (AuraController.lodOf): "none" = disembunyikan, "lite" = tanpa cahaya.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Data = Shared:WaitForChild("Data")
local Beasts = require(Data:WaitForChild("Beasts"))
local EggMath = require(Shared:WaitForChild("EggMath"))
local Rarities = require(Data:WaitForChild("Rarities"))
local Sizes = require(Data:WaitForChild("Sizes"))
local AuraController = require(script.Parent.AuraController)

local CompanionController = {}

type Rig = { key: string, model: Model, light: PointLight?, board: BillboardGui?, phase: number }
local rigs: { [Player]: Rig } = {}

local SHAPES: { [string]: Enum.PartType } = {
	Block = Enum.PartType.Block,
	Ball = Enum.PartType.Ball,
	Cylinder = Enum.PartType.Cylinder,
}

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

local function destroyRig(player: Player)
	local rig = rigs[player]
	if rig then
		rigs[player] = nil
		rig.model:Destroy()
	end
end

local function buildRig(player: Player, key: string, egg: EggMath.Egg): Rig
	local beast = Beasts.get(egg.beastId)
	local visual = beast.visual
	local scale = Beasts.CompanionScale * Sizes.get(egg.sizeId).scale
	local glow = egg.rarity >= Beasts.GlowRarity
	local model = Instance.new("Model")
	model.Name = `Companion_{player.UserId}`
	local light: PointLight? = nil
	local board: BillboardGui? = nil
	local primary: BasePart? = nil
	for _, spec in visual.parts do
		local part = Instance.new("Part")
		part.Name = spec.name
		part.Shape = SHAPES[spec.shape] or Enum.PartType.Block
		part.Size = Vector3.new(spec.size[1], spec.size[2], spec.size[3]) * scale
		local accent = spec.color == "accent"
		part.Color = if accent then rgb(visual.accent) else rgb(visual.body)
		part.Material = if accent and glow then Enum.Material.Neon else Enum.Material.SmoothPlastic
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.CFrame =
			CFrame.new(spec.offset[1] * scale, spec.offset[2] * scale, spec.offset[3] * scale)
		part.Parent = model
		if spec.name == "Body" then
			primary = part
		end
	end
	local body = primary or model:FindFirstChildWhichIsA("BasePart")
	if body then
		model.PrimaryPart = body
		if glow then
			local l = Instance.new("PointLight")
			l.Color = rgb(visual.accent)
			l.Range = 8
			l.Brightness = 1.2
			l.Parent = body
			light = l
		end
		-- Label kecil: nama kelangkaan + binatang.
		local b = Instance.new("BillboardGui")
		b.Size = UDim2.fromOffset(140, 20)
		b.StudsOffset = Vector3.new(0, 1.6, 0)
		b.MaxDistance = 40
		b.Adornee = body
		b.Parent = body
		board = b
		local text = Instance.new("TextLabel")
		text.Size = UDim2.fromScale(1, 1)
		text.BackgroundTransparency = 1
		text.Font = Enum.Font.Gotham
		text.TextSize = 12
		text.TextColor3 = Color3.fromHex(Rarities.get(egg.rarity).color)
		text.TextStrokeTransparency = 0.4
		text.Text = `{Rarities.get(egg.rarity).name} {beast.name}`
		text.Parent = b
	end
	model.Parent = workspace
	return {
		key = key,
		model = model,
		light = light,
		board = board,
		phase = math.random() * math.pi * 2,
	}
end

local function refreshRig(player: Player)
	local key = player:GetAttribute("Companion")
	local rig = rigs[player]
	if type(key) ~= "string" then
		destroyRig(player)
		return
	end
	if rig and rig.key == key then
		return
	end
	destroyRig(player)
	local egg = EggMath.parseCompanionKey(key)
	if egg then
		rigs[player] = buildRig(player, key, egg)
	end
end

local function step(dt: number, now: number)
	for player, rig in rigs do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local body = rig.model.PrimaryPart
		if root == nil or not root:IsA("BasePart") or body == nil or rig.model.Parent == nil then
			continue
		end
		local lod = AuraController.lodOf(player)
		local visible = lod ~= "none"
		for _, part in rig.model:GetChildren() do
			if part:IsA("BasePart") and part.Transparency ~= (if visible then 0 else 1) then
				part.Transparency = if visible then 0 else 1
			end
		end
		if rig.light then
			rig.light.Enabled = lod == "full"
		end
		if rig.board and rig.board.Enabled ~= visible then
			rig.board.Enabled = visible -- label ikut sembunyi saat LOD "none"
		end
		if not visible then
			continue
		end
		local o = Beasts.FollowOffset
		local target = root.CFrame * CFrame.new(o[1], o[2], o[3])
		local bob = math.sin(now * 2 + rig.phase) * Beasts.BobHeight
		local goal = CFrame.lookAt(
			target.Position + Vector3.new(0, bob, 0),
			target.Position + root.CFrame.LookVector * 10 + Vector3.new(0, bob, 0)
		)
		local alpha = math.clamp(dt * Beasts.FollowLerp, 0, 1)
		-- Jauh tertinggal (teleport / spawn ulang): langsung menyusul.
		local current = rig.model:GetPivot()
		if (current.Position - goal.Position).Magnitude > 40 then
			alpha = 1
		end
		rig.model:PivotTo(current:Lerp(goal, alpha))
	end
end

local function watch(player: Player)
	player:GetAttributeChangedSignal("Companion"):Connect(function()
		refreshRig(player)
	end)
	refreshRig(player)
end

function CompanionController.start()
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(destroyRig)
	RunService.Heartbeat:Connect(function(dt)
		step(dt, os.clock())
	end)
end

return CompanionController
