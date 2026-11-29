--!strict
-- Sarang telur, penjaga, dan telur curian. Server memegang semua keadaan; klien hanya meminta "ambil telur".
--
-- Alur: dekat sarang -> NestTake(beastId) -> membawa 1 telur (atribut Player "CarryingEgg") -> penjaga mengejar
-- pembawa telur -> tertangkap: telur KEMBALI ke sarang dan pemain pingsan sebentar; sampai di pulau sendiri:
-- telur masuk tas (tetas kapan saja di altar). Sarang diisi ulang tiap Nest.RefillSeconds (lonceng se-server).
--
-- Kontrak remote:  NestTake(beastId: string)   (dekat gundukan sarang yang terbuka bagi tingkat pemain)
-- Urutan validasi: laju -> bentuk -> data -> keadaan -> jarak -> aturan murni -> terapkan (tanpa yield).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local EggActions = require(Shared.EggActions)
local EggMath = require(Shared.EggMath)
local NestData = require(Shared.Data.Nest)
local Remotes = require(Shared.Remotes)
local Limiter = require(script.Parent.Limiter)
local PlayerData = require(script.Parent.PlayerData)
local Routine = require(script.Parent.Routine)
local World = require(script.Parent.World)

local Nest = {}

local CARRY_MAX_SECONDS = 180 -- telur curian kembali ke sarang bila tak sampai pulau dalam waktu ini

type Carry = { egg: EggMath.Egg, fromBeast: string, since: number }

local nests: { [string]: EggActions.NestState } = {}
local carrying: { [Player]: Carry } = {}

local function notify(player: Player, payload: { [string]: any })
	Remotes.event("ActionResult"):FireClient(player, payload)
end

local function syncMound(beastId: string)
	local parts = World.nests()[beastId]
	local state = nests[beastId]
	if parts and state then
		parts.mound:SetAttribute("Eggs", #state.eggs)
		parts.mound:SetAttribute("RefillAt", state.lastRefillAt + NestData.RefillSeconds)
	end
end

local function refill(beastId: string)
	local state = nests[beastId]
	if state then
		EggActions.refillNest(state, os.time(), nil)
		syncMound(beastId)
	end
end

-- Melepas telur curian dan mengembalikannya ke sarang asal (tertangkap, mati, keluar, kehabisan waktu).
local function dropCarry(player: Player, reason: string)
	local carry = carrying[player]
	if carry == nil then
		return
	end
	carrying[player] = nil
	player:SetAttribute("CarryingEgg", nil)
	local state = nests[carry.fromBeast]
	local returned = false
	if state then
		returned = EggActions.returnToNest(state, carry.egg)
		syncMound(carry.fromBeast)
	end
	if player.Parent ~= nil then
		notify(player, { action = "egg_lost", ok = true, reason = reason, returned = returned })
	end
end

local function stun(player: Player)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil or humanoid.WalkSpeed <= 0 then
		return
	end
	local speed = humanoid.WalkSpeed
	humanoid.WalkSpeed = 0
	player:SetAttribute("Stunned", true)
	task.delay(NestData.Guardian.StunSeconds, function()
		player:SetAttribute("Stunned", nil)
		if humanoid.Parent ~= nil and humanoid.WalkSpeed == 0 then
			humanoid.WalkSpeed = speed
		end
	end)
end

local function deliver(player: Player, carry: Carry)
	local data = PlayerData.get(player)
	if data == nil then
		return
	end
	local ok = EggActions.addEgg(data, carry.egg)
	if not ok then
		dropCarry(player, "bag_full") -- tas penuh: telur kembali ke sarang, tidak hilang
		return
	end
	carrying[player] = nil
	player:SetAttribute("CarryingEgg", nil)
	PlayerData.replicate(player)
	Routine.record(player, "steal", 1)
	notify(player, {
		action = "egg_deliver",
		ok = true,
		beastId = carry.egg.beastId,
		rarity = carry.egg.rarity,
		sizeId = carry.egg.sizeId,
	})
end

local function onTake(player: Player, beastId: unknown)
	if not Limiter.consume(player, 1) then
		return
	end
	local function fail(reason: string)
		notify(player, { action = "nest_take", ok = false, reason = reason })
	end
	if type(beastId) ~= "string" then
		return fail("bad_request")
	end
	local state = nests[beastId]
	local parts = World.nests()[beastId]
	if state == nil or parts == nil then
		return fail("bad_request")
	end
	local data = PlayerData.get(player)
	if data == nil then
		return fail("no_data")
	end
	if not EggMath.nestUnlocked(beastId, data.tier) then
		return fail("locked")
	end
	if carrying[player] ~= nil then
		return fail("already_carrying")
	end
	if player:GetAttribute("Stunned") == true then
		return fail("stunned")
	end
	if #data.eggs >= NestData.MaxEggs then
		return fail("eggs_full")
	end
	if not World.isNear(player, parts.mound.Position, Config.NestInteractDistance) then
		return fail("too_far")
	end
	local egg = EggActions.takeFromNest(state)
	if egg == nil then
		return fail("nest_empty")
	end
	carrying[player] = { egg = egg, fromBeast = beastId, since = os.clock() }
	player:SetAttribute("CarryingEgg", beastId)
	syncMound(beastId)
	notify(player, {
		action = "nest_take",
		ok = true,
		beastId = beastId,
		rarity = egg.rarity,
		sizeId = egg.sizeId,
	})
end

-- Posisi akar karakter bila pemain hidup, selain itu nil.
local function livingRoot(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid == nil or humanoid.Health <= 0 or root == nil or not root:IsA("BasePart") then
		return nil
	end
	return root
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Satu langkah penjaga: mengejar pembawa telur dari sarangnya (setelah jeda reaksi), menangkap, atau berpatroli.
local function stepGuardian(beastId: string, dt: number, now: number)
	local parts = World.nests()[beastId]
	if parts == nil then
		return
	end
	local guardian, home = parts.guardian, parts.home
	local g = NestData.Guardian

	local target: Player? = nil
	local targetRoot: BasePart? = nil
	local closest = math.huge
	for player, carry in carrying do
		if carry.fromBeast == beastId and os.clock() - carry.since >= g.ReactionSeconds then
			local root = livingRoot(player)
			if root then
				local distFromNest = (flat(root.Position) - flat(parts.mound.Position)).Magnitude
				local distToGuardian = (flat(root.Position) - flat(guardian.Position)).Magnitude
				if distFromNest <= g.GiveUpDistance and distToGuardian < closest then
					closest = distToGuardian
					target, targetRoot = player, root
				end
			end
		end
	end

	local position = guardian.Position
	if target and targetRoot then
		guardian:SetAttribute("State", "chase")
		if closest <= g.CatchRadius then
			dropCarry(target, "caught")
			stun(target)
			guardian:SetAttribute("State", "patrol")
			return
		end
		local direction = flat(targetRoot.Position) - flat(position)
		-- Berhenti sebelum tepat di atas target (lookAt ke titik yang sama menghasilkan CFrame tidak valid saat dt besar).
		local step = math.clamp(closest - g.CatchRadius * 0.5, 0, g.ChaseSpeed * dt)
		local newPos = position + direction.Unit * step
		local lookTarget = Vector3.new(targetRoot.Position.X, newPos.Y, targetRoot.Position.Z)
		if (lookTarget - newPos).Magnitude > 0.05 then
			guardian.CFrame = CFrame.lookAt(newPos, lookTarget)
		else
			guardian.Position = newPos
		end
	else
		guardian:SetAttribute("State", "patrol")
		-- Berputar pelan di sekitar rumah; bila terseret jauh, kembali dengan kecepatan pengejaran.
		local t = now * g.PatrolSpeed / g.PatrolRadius
		local patrolPoint = home
			+ Vector3.new(math.cos(t) * g.PatrolRadius * 0.6, 0, math.sin(t) * g.PatrolRadius * 0.6)
		local toPoint = patrolPoint - position
		local dist = toPoint.Magnitude
		if dist > 0.05 then
			local speed = if dist > 3 then g.ChaseSpeed else g.PatrolSpeed
			local newPos = position + toPoint.Unit * math.min(dist, speed * dt)
			guardian.CFrame = CFrame.lookAt(newPos, newPos + toPoint.Unit)
		end
	end
end

-- Dipakai DebugCommands.
function Nest.forceRefill()
	for beastId in nests do
		refill(beastId)
	end
end

function Nest.carryingEgg(player: Player): boolean
	return carrying[player] ~= nil
end

function Nest.start()
	for _, beastId in NestData.BeastIds do
		nests[beastId] = { beastId = beastId, eggs = {}, lastRefillAt = 0 }
		refill(beastId)
	end

	Remotes.event("NestTake").OnServerEvent:Connect(onTake)

	Players.PlayerRemoving:Connect(function(player)
		dropCarry(player, "left")
	end)

	local checkTimer = 0
	RunService.Heartbeat:Connect(function(dt)
		local now = os.time()
		for beastId, state in nests do
			if EggActions.refillDue(state, now) then
				refill(beastId)
			end
			stepGuardian(beastId, dt, os.clock())
		end

		checkTimer += dt
		if checkTimer < 0.25 then
			return
		end
		checkTimer = 0
		for player, carry in carrying do
			if livingRoot(player) == nil then
				dropCarry(player, "died")
			elseif os.clock() - carry.since > CARRY_MAX_SECONDS then
				dropCarry(player, "timeout")
			elseif World.onOwnIsland(player) then
				deliver(player, carry)
			end
		end
	end)
end

return Nest
