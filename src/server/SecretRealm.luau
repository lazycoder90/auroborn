--!strict
-- Secret Realm (M12): zona sementara yang dibangun dari berkas data (`Data/SecretRealms/*.luau`), dibuka lewat gerbang di hub.
-- Realm aktif ditentukan dari tanggal (SecretRealmMath.current), sama di semua server tanpa DataStore. Isi: simpul herbal
-- (Realm Token + herbal), simpul pusat yang dijaga (lebih banyak token, herbal bermutasi), penjaga, dan portal kembali.
-- Token ditukar dengan kosmetik permanen. Server memegang semua keadaan; klien hanya menekan prompt dan meminta tukar.
--
-- Kontrak:  RealmAction("exchange", rewardId: string)   GetRealm() -> ringkasan
-- Urutan validasi: laju -> bentuk -> data -> keadaan -> jarak -> aturan murni -> terapkan (tanpa yield).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Cosmetics = require(Shared.Data.Cosmetics)
local ItemKey = require(Shared.ItemKey)
local Remotes = require(Shared.Remotes)
local Props = require(Shared.Data.Props)
local WorldLayout = require(Shared.Data.WorldLayout)
local SecretRealmMath = require(Shared.SecretRealmMath)
local SecretRealms = require(Shared.Data.SecretRealms)
local Limiter = require(script.Parent.Limiter)
local PlayerData = require(script.Parent.PlayerData)
local World = require(script.Parent.World)

local SecretRealm = {}

-- Diisi Main.server (menghindari require melingkar): sedang adegan terobosan (akar dijangkar) -> gerbang menolak.
SecretRealm.isBusy = function(_player: Player): boolean
	return false
end

local GATE_POSITION = Vector3.new(WorldLayout.realmGate.x, 0, WorldLayout.realmGate.z) -- tepi hub utara (data: WorldLayout.realmGate)
local HUB_RETURN = Vector3.new(0, 4, 9)
local WINDOW_POLL_SECONDS = 30

local folder: Folder? = nil
local currentWindow: SecretRealmMath.Window? = nil
local gatePrompt: ProximityPrompt? = nil
local gateLabel: TextLabel? = nil
local guardian: BasePart? = nil
local guardianHome = Vector3.zero
local guardianAggro = 34
local lastGather: { [Player]: { [string]: number } } = setmetatable({}, { __mode = "k" }) :: any
local zoneSpawn = Vector3.zero
local seenSince: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any -- sejak kapan pemain terlihat penjaga
local debugOffset = 0 -- detik; hanya diubah di Studio (/realm), untuk menguji jadwal realm

local function now(): number
	return os.time() + debugOffset
end

local function make(className: string, props: { [string]: any }, parent: Instance?): any
	local instance = Instance.new(className)
	for key, value in props do
		(instance :: any)[key] = value
	end
	instance.Parent = parent
	return instance
end

local function color(rgb: { number }): Color3
	return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end

local function notify(player: Player, payload: { [string]: any })
	Remotes.event("ActionResult"):FireClient(player, payload)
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

local function inZone(position: Vector3, realm: any): boolean
	local c = realm.zoneCenter
	return (Vector3.new(position.X, 0, position.Z) - Vector3.new(c[1], 0, c[3])).Magnitude
		<= realm.zoneRadius + 6
end

local function teleport(player: Player, position: Vector3)
	local root = livingRoot(player)
	if root then
		(root.Parent :: Model):PivotTo(CFrame.new(position))
	end
end

-- Pemain yang sedang berada di zona dikembalikan ke hub (mis. realm berganti).
local function evacuate(realm: any)
	for _, player in Players:GetPlayers() do
		local root = livingRoot(player)
		if root and inZone(root.Position, realm) then
			teleport(player, HUB_RETURN)
		end
	end
end

-- Memberi satu herbal ke tas (tanpa yield); false bila penuh.
local function giveHerb(
	data: PlayerData.Data,
	herbId: string,
	sizeId: number,
	mutationId: string?
): boolean
	local key = ItemKey.make(herbId, sizeId, mutationId)
	local count = data.herbs[key] or 0
	if count >= Config.MaxItemCount then
		return false
	end
	data.herbs[key] = count + 1
	return true
end

local function stun(player: Player, seconds: number)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil or humanoid.WalkSpeed <= 0 then
		return
	end
	local speed = humanoid.WalkSpeed
	humanoid.WalkSpeed = 0
	player:SetAttribute("Stunned", true)
	task.delay(seconds, function()
		player:SetAttribute("Stunned", nil)
		if humanoid.Parent ~= nil and humanoid.WalkSpeed == 0 then
			humanoid.WalkSpeed = speed
		end
	end)
end

-- Memanen satu simpul. `node` = entri data (atau heart). Mengembalikan tanpa efek bila syarat gagal.
local function gather(player: Player, part: BasePart, node: any, realm: any)
	if not Limiter.consume(player, 1) then
		return
	end
	local window = SecretRealmMath.current(now())
	if window == nil or currentWindow == nil or window.windowNo ~= currentWindow.windowNo then
		return
	end
	local data = PlayerData.get(player)
	local root = livingRoot(player)
	if data == nil or root == nil or player:GetAttribute("Stunned") == true then
		return
	end
	if data.tier < realm.minTier then
		notify(player, { action = "realm_gather", ok = false, reason = "tier_too_low" })
		return
	end
	if (root.Position - part.Position).Magnitude > SecretRealms.GatherDistance + 6 then
		return
	end
	local at = now()
	local mine = lastGather[player]
	if mine == nil then
		mine = {}
		lastGather[player] = mine
	end
	local nodeKey = part.Name
	if not SecretRealmMath.nodeReady(mine[nodeKey], at, node.cooldownSeconds) then
		notify(player, { action = "realm_gather", ok = false, reason = "cooling_down" })
		return
	end
	-- Terapkan tanpa yield
	local herbId, sizeId, mutationId = SecretRealmMath.herbOf(node)
	-- Pergantian realm: token lama otomatis ditukar dengan hadiah yang terjangkau sebelum direset (tidak hangus sia-sia).
	SecretRealmMath.rollover(data, window)
	local tokens = SecretRealmMath.award(data.realm, window, SecretRealmMath.dayOf(at), node.tokens)
	-- Herbal ikut batas harian: hanya diberikan bila token masih diberikan (simpul tidak jadi sumber herbal/Stone tanpa batas).
	local gotHerb = tokens > 0 and giveHerb(data, herbId, sizeId, mutationId)
	mine[nodeKey] = at
	PlayerData.replicate(player)
	notify(player, {
		action = "realm_gather",
		ok = true,
		node = node.name,
		tokens = tokens,
		herb = if gotHerb then herbId else nil,
		mutation = if gotHerb then mutationId else nil,
		totalTokens = data.realm.tokens,
		capped = tokens < node.tokens,
	})
end

local function buildZone(window: SecretRealmMath.Window)
	local realm = window.realm
	local world = Workspace:WaitForChild("World")
	local f = make("Folder", { Name = "SecretRealm" }, world)
	folder = f
	local c = Vector3.new(realm.zoneCenter[1], realm.zoneCenter[2], realm.zoneCenter[3])
	local theme = realm.theme

	make("Part", {
		Name = "ZoneGround",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(2, realm.zoneRadius * 2, realm.zoneRadius * 2),
		CFrame = CFrame.new(c.X, c.Y - 1, c.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Anchored = true,
		Color = color(theme.ground),
		Material = (function(): Enum.Material
			-- Nama material tidak valid di data tidak boleh menggagalkan pembangunan zona (audit M15).
			local ok, material = pcall(function()
				return (Enum.Material :: any)[theme.material or "Ice"]
			end)
			return if ok and material then material else Enum.Material.Ice
		end)(),
	}, f)
	make("Part", {
		Name = "ZoneRim",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.5, realm.zoneRadius * 2 + 1.5, realm.zoneRadius * 2 + 1.5),
		CFrame = CFrame.new(c.X, c.Y + 0.1, c.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Anchored = true,
		CanCollide = false,
		Color = color(theme.accent),
		Material = Enum.Material.Neon,
		Transparency = 0.5,
	}, f)
	make(
		"PointLight",
		{ Color = color(theme.accent), Brightness = 1.5, Range = 60 },
		f:FindFirstChild("ZoneRim")
	)

	zoneSpawn = c + Vector3.new(0, 4, realm.zoneRadius - 8)
	-- Portal kembali
	local back = make("Part", {
		Name = "ReturnPortal",
		Size = Vector3.new(4, 7, 1),
		CFrame = CFrame.new(c.X, c.Y + 3.5, c.Z + realm.zoneRadius - 3),
		Anchored = true,
		CanCollide = false,
		Color = color(theme.accent),
		Material = Enum.Material.Neon,
		Transparency = 0.35,
	}, f)
	local backPrompt = make("ProximityPrompt", {
		ActionText = "Return to hub",
		ObjectText = realm.name,
		HoldDuration = 0.4,
		MaxActivationDistance = 12,
		RequiresLineOfSight = false,
	}, back)
	backPrompt.Triggered:Connect(function(player: Player)
		local root = livingRoot(player)
		if
			root == nil
			or (root.Position - back.Position).Magnitude > SecretRealms.EnterDistance + 6
		then
			return
		end
		teleport(player, HUB_RETURN)
	end)

	local function nodePart(
		name: string,
		position: Vector3,
		node: any,
		size: number,
		rgb: { number }
	): BasePart
		local part = make("Part", {
			Name = name,
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(size, size, size),
			CFrame = CFrame.new(position),
			Anchored = true,
			Color = color(rgb),
			Material = Enum.Material.Neon,
			Transparency = 0.15,
		}, f)
		part:SetAttribute("Kind", "RealmNode")
		part:SetAttribute("NodeId", node.id)
		part:SetAttribute("Cooldown", node.cooldownSeconds)
		local prompt = make("ProximityPrompt", {
			ActionText = "Gather",
			ObjectText = node.name,
			HoldDuration = 0.6,
			MaxActivationDistance = SecretRealms.GatherDistance,
			RequiresLineOfSight = false,
		}, part)
		prompt.Triggered:Connect(function(player: Player)
			gather(player, part, node, realm)
		end)
		return part
	end

	for _, node in realm.nodes do
		for i = 1, node.count do
			local angle = (i - 1) * (2 * math.pi / node.count)
				+ (if node.ring > 0.7 then 0.4 else 0)
			local radius = realm.zoneRadius * node.ring
			nodePart(
				`{node.id}_{i}`,
				c + Vector3.new(math.sin(angle) * radius, 2, math.cos(angle) * radius),
				node,
				3.2,
				theme.node
			)
		end
	end
	nodePart("heart", c + Vector3.new(0, 3, 0), realm.heart, 5, theme.heartNode)

	-- Penjaga pusat
	guardianHome = c + Vector3.new(0, 3.6, 0)
	guardianAggro = realm.heart.guardian.patrolRadius
		* (realm.heart.guardian.aggroFactor or SecretRealms.GuardianAggroFactor)
	local g = make("Part", {
		Name = "Warden",
		Size = Vector3.new(5, 6, 5),
		CFrame = CFrame.new(guardianHome + Vector3.new(realm.heart.guardian.patrolRadius, 0, 0)),
		Anchored = true,
		CanCollide = false,
		Color = Color3.fromRGB(120, 170, 230),
		Material = Enum.Material.Glass,
		Transparency = 0.2,
	}, f)
	g:SetAttribute("Kind", "Guardian")
	g:SetAttribute("State", "patrol")
	guardian = g
end

local function destroyZone()
	if folder then
		folder:Destroy()
		folder = nil
	end
	guardian = nil
end

local function gateText(window: SecretRealmMath.Window?): string
	if window == nil then
		return "Secret Realm\n(no realm open)"
	end
	local left = math.max(0, window.endsAt - now())
	return `Secret Realm: {window.realm.name}\nOpen for {math.floor(left / 86400)}d {math.floor(
		left % 86400 / 3600
	)}h`
end

local function refreshWindow()
	local window = SecretRealmMath.current(now())
	if window ~= nil and currentWindow ~= nil and window.windowNo == currentWindow.windowNo then
		if gateLabel then
			gateLabel.Text = gateText(window)
		end
		return
	end
	if currentWindow then
		evacuate(currentWindow.realm)
	end
	destroyZone()
	currentWindow = window
	if window then
		buildZone(window)
	end
	if gatePrompt then
		gatePrompt.Enabled = window ~= nil
		gatePrompt.ObjectText = if window then window.realm.name else ""
	end
	if gateLabel then
		gateLabel.Text = gateText(window)
	end
end

local function buildGate()
	local world = Workspace:WaitForChild("World")
	-- Bingkai batu beratap genteng di sekeliling lempeng portal (hias; bentuk dari Data/Props).
	local frame = make("Model", { Name = "RealmGateFrame" }, world)
	World.buildProp(Props.RealmGateFrame, CFrame.lookAt(GATE_POSITION, Vector3.zero), frame)
	local gate = make("Part", {
		Name = "RealmGate",
		Size = Vector3.new(8, 11, 1.2),
		CFrame = CFrame.lookAt(GATE_POSITION + Vector3.new(0, 5.5, 0), Vector3.new(0, 5.5, 0)),
		Anchored = true,
		CanCollide = false,
		Color = Color3.fromRGB(150, 225, 255),
		Material = Enum.Material.Neon,
		Transparency = 0.4,
	}, world)
	local gui = make("BillboardGui", {
		Size = UDim2.fromOffset(260, 60),
		StudsOffset = Vector3.new(0, 10.5, 0), -- di atas atap bingkai gerbang (puncak atap ~Y 13,6)
		MaxDistance = 80,
		AlwaysOnTop = false,
	}, gate)
	gateLabel = make("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 15,
		TextColor3 = Color3.fromRGB(220, 245, 255),
		TextStrokeTransparency = 0.3,
		TextWrapped = true,
		Text = "",
	}, gui)
	local prompt = make("ProximityPrompt", {
		ActionText = "Enter Secret Realm",
		HoldDuration = 0.8,
		MaxActivationDistance = SecretRealms.EnterDistance,
		RequiresLineOfSight = false,
		Enabled = false,
	}, gate)
	gatePrompt = prompt
	prompt.Triggered:Connect(function(player: Player)
		if not Limiter.consume(player, 2) then
			return
		end
		local window = currentWindow
		local data = PlayerData.get(player)
		local root = livingRoot(player)
		if window == nil or data == nil or root == nil then
			return
		end
		if (root.Position - gate.Position).Magnitude > SecretRealms.EnterDistance + 6 then
			return
		end
		if SecretRealm.isBusy(player) then
			notify(player, { action = "realm_enter", ok = false, reason = "busy" })
			return
		end
		if data.tier < window.realm.minTier then
			notify(player, {
				action = "realm_enter",
				ok = false,
				reason = "tier_too_low",
				minTier = window.realm.minTier,
			})
			return
		end
		teleport(player, zoneSpawn)
		notify(player, { action = "realm_enter", ok = true, name = window.realm.name })
	end)
end

-- Penjaga: mengejar pemain terdekat di zona (dalam jarak aggro dari pusat), menangkap = pingsan + kembali ke titik masuk.
local function stepGuardian(dt: number, clock: number)
	local g, window = guardian, currentWindow
	if g == nil or window == nil then
		return
	end
	local gcfg = window.realm.heart.guardian
	local patrol = gcfg.patrolRadius
	local chaseSpeed = gcfg.chaseSpeed or SecretRealms.GuardianChaseSpeed
	local reaction = gcfg.reactionSeconds or SecretRealms.GuardianReactionSeconds
	local target: Player? = nil
	local targetRoot: BasePart? = nil
	local closest = math.huge
	for _, player in Players:GetPlayers() do
		local root = livingRoot(player)
		if player:GetAttribute("Stunned") == true then
			seenSince[player] = nil
		end
		if root and player:GetAttribute("Stunned") ~= true then
			local fromHome = (Vector3.new(root.Position.X, 0, root.Position.Z) - Vector3.new(
				guardianHome.X,
				0,
				guardianHome.Z
			)).Magnitude
			if fromHome <= guardianAggro then
				local since = seenSince[player]
				if since == nil then
					since = clock
					seenSince[player] = since
				end
				if clock - since >= reaction and fromHome < closest then
					closest, target, targetRoot = fromHome, player, root
				end
			else
				seenSince[player] = nil
			end
		end
	end
	local position = g.Position
	if target and targetRoot then
		g:SetAttribute("State", "chase")
		local flatDir =
			Vector3.new(targetRoot.Position.X - position.X, 0, targetRoot.Position.Z - position.Z)
		local dist = flatDir.Magnitude
		if dist <= SecretRealms.GuardianCatchRadius then
			seenSince[target] = nil
			stun(target, SecretRealms.GuardianStunSeconds)
			teleport(target, zoneSpawn)
			notify(target, { action = "realm_caught", ok = true, warden = gcfg.name })
			g:SetAttribute("State", "patrol")
			return
		end
		local newPos = position + flatDir.Unit * math.min(dist - 1, chaseSpeed * dt)
		g.Position = newPos
	else
		g:SetAttribute("State", "patrol")
		local t = clock * 0.5
		local point = guardianHome + Vector3.new(math.cos(t) * patrol, 0, math.sin(t) * patrol)
		local toPoint = point - position
		if toPoint.Magnitude > 0.05 then
			g.Position = position + toPoint.Unit * math.min(toPoint.Magnitude, chaseSpeed * dt)
		end
	end
end

-- Ringkasan untuk klien (hanya data milik pemain itu).
local function summary(player: Player): { [string]: any }?
	local data = PlayerData.get(player)
	if data == nil then
		return nil
	end
	local at = now()
	local current = SecretRealmMath.current(at)
	-- Hadiah yang bisa ditukar: realm milik token pemain (jendela terakhir mereka mengumpulkan) bila masih dalam masa klaim.
	local claimWindow = SecretRealmMath.windowByNo(data.realm.windowNo)
	if claimWindow and at >= claimWindow.claimEndsAt then
		claimWindow = nil
	end
	local rewards = {}
	if claimWindow then
		for _, r in claimWindow.realm.rewards do
			local list: any = Cosmetics.byKind(r.kind) or {}
			local item: any = list[r.cosmeticId]
			table.insert(rewards, {
				id = r.id,
				kind = r.kind,
				name = if item then (item.name or item.text) else r.cosmeticId,
				cost = r.cost,
				owned = data.realm.claimed[r.id] == true
					or data.monetization.cosmetics.owned[`{r.kind}:{r.cosmeticId}`] == true,
			})
		end
	end
	return {
		active = current ~= nil,
		name = if current then current.realm.name else nil,
		description = if current then current.realm.description else nil,
		minTier = if current then current.realm.minTier else nil,
		endsAt = if current then current.endsAt else nil,
		dailyTokenCap = if current then current.realm.dailyTokenCap else nil,
		dayTokens = if data.realm.day == SecretRealmMath.dayOf(at) then data.realm.dayTokens else 0,
		tokens = data.realm.tokens,
		claimName = if claimWindow then claimWindow.realm.name else nil,
		claimEndsAt = if claimWindow then claimWindow.claimEndsAt else nil,
		rewards = rewards,
	}
end

local function onAction(player: Player, action: unknown, arg: unknown)
	if not Limiter.consume(player, 2) then
		return
	end
	if action ~= "exchange" or type(arg) ~= "string" or #arg > 40 then
		return
	end
	local data = PlayerData.get(player)
	if data == nil then
		return
	end
	local ok, reason = SecretRealmMath.exchange(data, now(), arg)
	if ok then
		PlayerData.replicate(player)
	end
	notify(player, { action = "realm_exchange", ok = ok, reason = reason, reward = arg })
end

-- Studio saja: geser jam realm sebanyak `days` hari (0 = normal) lalu bangun ulang zona.
function SecretRealm.debugShiftDays(days: number)
	debugOffset = math.floor(days * 86400)
	refreshWindow()
end

function SecretRealm.refresh()
	refreshWindow()
end

-- Dipakai DebugCommands (Studio): geser jam realm dengan memajukan jendela tidak mungkin, jadi cukup bangun ulang.
function SecretRealm.windowInfo(): SecretRealmMath.Window?
	return currentWindow
end

function SecretRealm.start()
	buildGate()
	refreshWindow()
	Remotes.event("RealmAction").OnServerEvent:Connect(onAction)
	Remotes.func("GetRealm").OnServerInvoke = function(player: Player)
		if not Limiter.consume(player, 1) then
			return nil
		end
		return summary(player)
	end
	RunService.Heartbeat:Connect(function(dt)
		stepGuardian(math.min(dt, 0.1), os.clock())
	end)
	task.spawn(function()
		while true do
			task.wait(WINDOW_POLL_SECONDS)
			refreshWindow()
		end
	end)
end

return SecretRealm
