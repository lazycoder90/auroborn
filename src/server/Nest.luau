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
local GuardianMath = require(Shared.GuardianMath)
local MonetizationData = require(Shared.Data.Monetization)
local NestData = require(Shared.Data.Nest)
local Remotes = require(Shared.Remotes)
local Flight = require(script.Parent.Flight)
local Limiter = require(script.Parent.Limiter)
local PlayerData = require(script.Parent.PlayerData)
local ProductMath = require(Shared.ProductMath)
local Routine = require(script.Parent.Routine)
local World = require(script.Parent.World)

local Nest = {}

local TELEPORT_SPEED_FACTOR = 1.6 -- toleransi lompat/jatuh/lag terhadap WalkSpeed
local TELEPORT_TOLERANCE = 12 -- stud tambahan (selisih posisi saat ambil)
local CARRY_MAX_SECONDS = 180 -- telur curian kembali ke sarang bila tak sampai pulau dalam waktu ini

-- reaction: jeda reaksi penjaga yang berlaku saat telur diambil (lebih lama bila penjaga sedang terlelap, M15).
type Carry = {
	egg: EggMath.Egg,
	fromBeast: string,
	since: number,
	fromPos: Vector3,
	reaction: number,
}

local nests: { [string]: EggActions.NestState } = {}
local nestSeed: { [string]: number } = {} -- indeks sarang: geseran siklus terjaga/terlelap
local lastPhase: { [string]: GuardianMath.Phase } = {} -- atribut Dozing/PhaseEndsAt hanya ditulis saat berubah
-- Telur curian per pemain (1; atau 2 dengan game pass Carry Two).
local carrying: { [Player]: { Carry } } = {}
local protectedUntil: { [Player]: number } = {} -- jimat pelindung aktif sampai os.clock() ini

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

local function setCarryAttributes(player: Player)
	local list = carrying[player]
	player:SetAttribute("CarryingEgg", if list and list[1] then list[1].fromBeast else nil)
	player:SetAttribute("CarryCount", if list then #list else nil)
end

-- Melepas SEMUA telur curian dan mengembalikannya ke sarang asal (tertangkap, mati, keluar, kehabisan waktu).
local function dropCarry(player: Player, reason: string)
	local list = carrying[player]
	if list == nil then
		return
	end
	carrying[player] = nil
	protectedUntil[player] = nil
	setCarryAttributes(player)
	local allReturned = true
	for _, carry in list do
		local state = nests[carry.fromBeast]
		local returned = false
		if state then
			returned = EggActions.returnToNest(state, carry.egg)
			syncMound(carry.fromBeast)
		end
		allReturned = allReturned and returned
	end
	if player.Parent ~= nil then
		notify(player, { action = "egg_lost", ok = true, reason = reason, returned = allReturned })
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

local function deliver(player: Player, list: { Carry })
	local data = PlayerData.get(player)
	if data == nil then
		return
	end
	carrying[player] = nil
	protectedUntil[player] = nil
	setCarryAttributes(player)
	local delivered = 0
	local allReturned = true
	local first: Carry? = nil
	for _, carry in list do
		if EggActions.addEgg(data, carry.egg) then
			delivered += 1
			first = first or carry
		else
			-- Tas penuh: telur kembali ke sarang, tidak hilang.
			local state = nests[carry.fromBeast]
			local returned = false
			if state then
				returned = EggActions.returnToNest(state, carry.egg)
				syncMound(carry.fromBeast)
			end
			allReturned = allReturned and returned
		end
	end
	if delivered == 0 then
		notify(
			player,
			{ action = "egg_lost", ok = true, reason = "bag_full", returned = allReturned }
		)
		return
	end
	PlayerData.replicate(player)
	Routine.record(player, "steal", delivered)
	local shown = first :: Carry
	notify(player, {
		action = "egg_deliver",
		ok = true,
		count = delivered,
		beastId = shown.egg.beastId,
		rarity = shown.egg.rarity,
		sizeId = shown.egg.sizeId,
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
	local list = carrying[player] or {}
	local capacity = if ProductMath.hasPass(data.monetization, "CarryTwo") then 2 else 1
	if #list >= capacity then
		return fail("already_carrying")
	end
	if player:GetAttribute("Stunned") == true then
		return fail("stunned")
	end
	if Flight.isFlying(player) then
		return fail("flying") -- M15: telur dicuri dengan berjalan kaki (penjaga mengejar di darat)
	end
	if #data.eggs + #list >= NestData.MaxEggs then
		return fail("eggs_full")
	end
	if not World.isNear(player, parts.mound.Position, Config.NestInteractDistance) then
		return fail("too_far")
	end
	local egg = EggActions.takeFromNest(state)
	if egg == nil then
		return fail("nest_empty")
	end
	local takeRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local phase = GuardianMath.phase(workspace:GetServerTimeNow(), nestSeed[beastId] or 0)
	table.insert(list, {
		egg = egg,
		fromBeast = beastId,
		since = os.clock(),
		fromPos = if takeRoot and takeRoot:IsA("BasePart") then takeRoot.Position else Vector3.zero,
		reaction = GuardianMath.reactionSeconds(phase),
	})
	carrying[player] = list
	setCarryAttributes(player)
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

-- Menulis fase terjaga/terlelap ke atribut gundukan (klien menggambar "Zzz" dan baris label) hanya saat berubah.
local function syncPhase(
	beastId: string,
	parts: World.NestParts,
	phase: GuardianMath.Phase,
	endsAt: number
)
	if lastPhase[beastId] == phase then
		return
	end
	lastPhase[beastId] = phase
	parts.mound:SetAttribute("Dozing", phase == "dozing")
	parts.mound:SetAttribute("PhaseEndsAt", endsAt)
end

-- Satu langkah penjaga: mengejar pembawa telur dari sarangnya (setelah jeda reaksi), menangkap, atau berpatroli.
-- Saat terlelap (M15) penjaga diam di rumah; pencurian tetap membangunkannya setelah jeda reaksi yang lebih lama,
-- dan ia mengejar lebih lambat sampai fase terjaga berikutnya.
local function stepGuardian(beastId: string, dt: number, now: number)
	local parts = World.nests()[beastId]
	if parts == nil then
		return
	end
	local guardian, home = parts.guardian, parts.home
	local g = NestData.Guardian
	local phase, phaseEndsAt =
		GuardianMath.phase(workspace:GetServerTimeNow(), nestSeed[beastId] or 0)
	syncPhase(beastId, parts, phase, phaseEndsAt)
	local chaseSpeed = GuardianMath.chaseSpeed(phase)
	local giveUp = GuardianMath.giveUpDistance(beastId)

	local target: Player? = nil
	local targetRoot: BasePart? = nil
	local closest = math.huge
	for player, list in carrying do
		local chasing = false
		for _, carry in list do
			if carry.fromBeast == beastId and os.clock() - carry.since >= carry.reaction then
				chasing = true
			end
		end
		local root = if chasing then livingRoot(player) else nil
		if root then
			local distFromNest = (flat(root.Position) - flat(parts.mound.Position)).Magnitude
			local distToGuardian = (flat(root.Position) - flat(guardian.Position)).Magnitude
			if distFromNest <= giveUp and distToGuardian < closest then
				closest = distToGuardian
				target, targetRoot = player, root
			end
		end
	end

	local position = guardian.Position
	if target and targetRoot then
		guardian:SetAttribute("State", "chase")
		if closest <= g.CatchRadius then
			local protectedNow = (protectedUntil[target] or 0) > os.clock()
			if not protectedNow then
				local data = PlayerData.get(target)
				if data and data.monetization.talismans.protect > 0 then
					-- Jimat pelindung: tertangkap sekali tanpa kehilangan telur; penjaga tak bisa menangkap beberapa detik.
					data.monetization.talismans.protect -= 1
					protectedUntil[target] = os.clock() + MonetizationData.ProtectGraceSeconds
					PlayerData.replicate(target)
					notify(target, { action = "talisman", ok = true })
					protectedNow = true
				end
			end
			if not protectedNow then
				dropCarry(target, "caught")
				stun(target)
				guardian:SetAttribute("State", "patrol")
				return
			end
		end
		local direction = flat(targetRoot.Position) - flat(position)
		-- Berhenti sebelum tepat di atas target (lookAt ke titik yang sama menghasilkan CFrame tidak valid saat dt besar).
		local step = math.clamp(closest - g.CatchRadius * 0.5, 0, chaseSpeed * dt)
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
		-- Terlelap: diam tepat di rumah (hanya pulang bila terseret).
		local t = now * g.PatrolSpeed / g.PatrolRadius
		local patrolPoint = if phase == "dozing"
			then home
			else home + Vector3.new(
				math.cos(t) * g.PatrolRadius * 0.6,
				0,
				math.sin(t) * g.PatrolRadius * 0.6
			)
		local toPoint = patrolPoint - position
		local dist = toPoint.Magnitude
		if dist > 0.05 then
			local speed = if dist > 3 then chaseSpeed else g.PatrolSpeed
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
	for index, beastId in NestData.BeastIds do
		nests[beastId] = { beastId = beastId, eggs = {}, lastRefillAt = 0 }
		nestSeed[beastId] = index - 1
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
		for player, list in carrying do
			local oldest = list[1]
			if livingRoot(player) == nil then
				dropCarry(player, "died")
			elseif oldest and os.clock() - oldest.since > CARRY_MAX_SECONDS then
				dropCarry(player, "timeout")
			elseif World.onOwnIsland(player) then
				-- Anti-teleport (audit M14): jarak dari titik ambil dibatasi kecepatan maksimum wajar x waktu + toleransi.
				-- Posisi karakter dikendalikan klien; lompat instan ke pulau sendiri melewati penjaga, jadi telur kembali ke sarang.
				local root = livingRoot(player)
				local humanoid = player.Character
					and player.Character:FindFirstChildOfClass("Humanoid")
				local speed = math.max(if humanoid then humanoid.WalkSpeed else 16, 16)
					* TELEPORT_SPEED_FACTOR
				local travelled = if root and oldest
					then (root.Position - oldest.fromPos).Magnitude
					else 0
				if
					oldest
					and travelled > speed * (os.clock() - oldest.since) + TELEPORT_TOLERANCE
				then
					dropCarry(player, "teleport")
				else
					deliver(player, list)
				end
			end
		end
	end)
end

return Nest
