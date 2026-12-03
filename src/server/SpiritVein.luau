--!strict
-- Urat Roh: titik meditasi di hub yang berpindah tiap slot (deterministik). Hanya `Capacity` pemain pertama yang
-- bermeditasi di dalam radius yang mendapat pengali Qi; sisanya meditasi biasa. Server memegang daftar pemenang
-- (klien hanya melihat penandanya lewat atribut dunia).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local SpiritVeinData = require(Shared.Data.SpiritVein)
local SpiritVeinMath = require(Shared.SpiritVeinMath)

local SpiritVein = {}

local part: Part? = nil
local winners: { [Player]: boolean } = {}
local since: { [Player]: number } = {}
local currentSlot = -1

-- Pengali Qi meditasi untuk pemain ini (1 bila bukan pemenang rebutan).
function SpiritVein.multiplier(player: Player): number
	return if winners[player] then SpiritVeinData.QiMultiplier else 1
end

local function build(): Part
	local root = workspace:WaitForChild("World")
	local vein = Instance.new("Part")
	vein.Name = "SpiritVein"
	vein.Shape = Enum.PartType.Cylinder
	vein.Size = Vector3.new(0.3, SpiritVeinData.Radius * 2, SpiritVeinData.Radius * 2)
	vein.Anchored = true
	vein.CanCollide = false
	vein.CanQuery = false
	vein.Material = Enum.Material.Neon
	vein.Color = Color3.fromRGB(120, 220, 255)
	vein.Transparency = 0.55
	vein.CFrame = CFrame.new(0, 0.2, 0) * CFrame.Angles(0, 0, math.rad(90))
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(120, 220, 255)
	light.Range = 22
	light.Brightness = 2
	light.Parent = vein
	vein:SetAttribute("Kind", "SpiritVein")
	vein:SetAttribute("Capacity", SpiritVeinData.Capacity)
	vein:SetAttribute("Occupied", 0)
	vein.Parent = root
	return vein
end

local function inZone(player: Player, center: Vector3): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid == nil or humanoid.Health <= 0 or root == nil or not root:IsA("BasePart") then
		return false
	end
	local dx, dz = root.Position.X - center.X, root.Position.Z - center.Z
	return math.sqrt(dx * dx + dz * dz) <= SpiritVeinData.Radius
		and math.abs(root.Position.Y - center.Y) < 12
end

local function step()
	local vein = part
	if vein == nil then
		return
	end
	local now = os.time()
	local slot = SpiritVeinMath.slotOf(now)
	if slot ~= currentSlot then
		currentSlot = slot
		local x, z = SpiritVeinMath.position(SpiritVeinMath.spotForSlot(slot))
		vein.CFrame = CFrame.new(x, 0.2, z) * CFrame.Angles(0, 0, math.rad(90))
		vein:SetAttribute("Spot", SpiritVeinMath.spotForSlot(slot))
		vein:SetAttribute("EndsAt", SpiritVeinMath.slotEndsAt(slot))
		-- Urat pindah: antrean diulang. Yang sudah menunggu di titik baru terstempel waktu yang SAMA di langkah ini,
		-- jadi pemenangnya ditentukan pemecah seri acak-adil (SpiritVeinMath.tieBreak), bukan urutan daftar pemain.
		table.clear(since)
	end

	local stepTime = os.clock() -- satu cap waktu per langkah: yang masuk bersamaan benar-benar seri
	local claims: { SpiritVeinMath.Claim } = {}
	local byId: { [number]: Player } = {}
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("Meditating") == true and inZone(player, vein.Position) then
			local entered = since[player] or stepTime
			since[player] = entered
			table.insert(claims, {
				id = player.UserId,
				since = entered,
				tie = SpiritVeinMath.tieBreak(player.UserId, slot),
			})
			byId[player.UserId] = player
		else
			since[player] = nil
		end
	end
	local won = SpiritVeinMath.winnersRotating(
		claims,
		SpiritVeinData.Capacity,
		stepTime,
		SpiritVeinData.MaxHoldSeconds
	)
	-- Pemegang lama yang digeser karena rotasi masuk ke belakang antrean (jam tunggu diulang), agar tidak merebut kursi
	-- kembali begitu pendatang ikut menua.
	for userId, player in byId do
		if
			won[userId] == nil
			and stepTime - (since[player] or stepTime) > SpiritVeinData.MaxHoldSeconds
		then
			since[player] = stepTime
		end
	end
	table.clear(winners)
	local occupied = 0
	for userId in won do
		local player = byId[userId]
		if player then
			winners[player] = true
			occupied += 1
		end
	end
	vein:SetAttribute("Occupied", occupied)
end

function SpiritVein.start()
	part = build()
	Players.PlayerRemoving:Connect(function(player)
		winners[player] = nil
		since[player] = nil
	end)
	task.spawn(function()
		while true do
			step()
			task.wait(0.5)
		end
	end)
end

return SpiritVein
