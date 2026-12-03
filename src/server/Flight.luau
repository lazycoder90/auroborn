--!strict
-- Terbang pedang di server (M15): memutuskan siapa boleh terbang, menandai atribut Player "Flying", membuat rig
-- pedang yang terlihat semua pemain, dan watchdog yang menghentikan terbang bila syaratnya hilang.
-- Fisika gerak dijalankan klien (pemilik jaringan karakternya); server hanya membatasi keadaan dan tinggi.
--
-- Kontrak remote:  SetFlying(value: boolean)
-- Urutan validasi: laju -> bentuk -> data -> keadaan (FlightMath.canStartFlight) -> terapkan.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Cosmetics = require(Shared.Data.Cosmetics)
local FlightData = require(Shared.Data.Flight)
local FlightMath = require(Shared.FlightMath)
local Remotes = require(Shared.Remotes)
local Limiter = require(script.Parent.Limiter)
local PlayerData = require(script.Parent.PlayerData)

local Flight = {}

-- Diisi Main.server (menghindari require melingkar): Nest.carryingEgg, Cultivation.isBusy.
Flight.isCarrying = function(_player: Player): boolean
	return false
end
Flight.isBusy = function(_player: Player): boolean
	return false
end

local flying: { [Player]: boolean } = {}

local function notify(player: Player, payload: { [string]: any })
	Remotes.event("ActionResult"):FireClient(player, payload)
end

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

local function livingRoot(player: Player): (BasePart?, Humanoid?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid == nil or humanoid.Health <= 0 or root == nil or not root:IsA("BasePart") then
		return nil, nil
	end
	return root, humanoid
end

local function stateOf(player: Player): FlightMath.State
	local root = livingRoot(player)
	local data = PlayerData.get(player)
	local position = if root then root.Position else Vector3.zero
	return {
		alive = root ~= nil,
		tier = if data then data.tier else 0,
		carrying = Flight.isCarrying(player),
		meditating = player:GetAttribute("Meditating") == true,
		stunned = player:GetAttribute("Stunned") == true,
		busy = Flight.isBusy(player),
		x = position.X,
		y = position.Y,
		z = position.Z,
	}
end

local function buildSword(root: BasePart, shape: Cosmetics.Sword?)
	local s = FlightData.Sword
	local bladeSize = if shape and shape.bladeSize then shape.bladeSize else s.bladeSize
	local bladeColor = if shape then shape.bladeColor else s.bladeColor
	local guardColor = if shape then shape.guardColor else s.guardColor
	local rig = Instance.new("Model")
	rig.Name = "SwordRig"
	local blade = Instance.new("Part")
	blade.Name = "Blade"
	blade.Size = Vector3.new(bladeSize[1], bladeSize[2], bladeSize[3])
	blade.Color = rgb(bladeColor)
	blade.Material = Enum.Material.Metal
	blade.Massless = true
	blade.CanCollide = false
	blade.CanQuery = false
	blade.CanTouch = false
	blade.CFrame = root.CFrame * CFrame.new(0, s.offsetY, 0)
	blade.Parent = rig
	local guard = Instance.new("Part")
	guard.Name = "Guard"
	guard.Size = Vector3.new(s.guardSize[1], s.guardSize[2], s.guardSize[3])
	guard.Color = rgb(guardColor)
	guard.Material = Enum.Material.Metal
	guard.Massless = true
	guard.CanCollide = false
	guard.CanQuery = false
	guard.CanTouch = false
	guard.CFrame = root.CFrame * CFrame.new(0, s.offsetY + 0.2, bladeSize[3] * 0.4)
	guard.Parent = rig
	for _, part in { blade, guard } do
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = root
		weld.Part1 = part
		weld.Parent = part
	end
	rig.PrimaryPart = blade
	rig.Parent = root.Parent
end

local function removeSword(player: Player)
	local character = player.Character
	local rig = character and character:FindFirstChild("SwordRig")
	if rig then
		rig:Destroy()
	end
end

function Flight.isFlying(player: Player): boolean
	return flying[player] == true
end

function Flight.stop(player: Player, reason: string?)
	if not flying[player] then
		return
	end
	flying[player] = nil
	removeSword(player)
	if player.Parent ~= nil then
		player:SetAttribute("Flying", nil)
		notify(player, { action = "flight", ok = true, flying = false, reason = reason })
	end
end

local function start(player: Player): (boolean, string?)
	local ok, reason = FlightMath.canStartFlight(stateOf(player))
	if not ok then
		return false, reason
	end
	local root = livingRoot(player)
	if root == nil then
		return false, "dead"
	end
	flying[player] = true
	removeSword(player)
	local data = PlayerData.get(player)
	local swordId = data and data.monetization.cosmetics.sword
	buildSword(root, if swordId then Cosmetics.SwordById[swordId] else nil)
	player:SetAttribute("Flying", true)
	notify(player, { action = "flight", ok = true, flying = true })
	return true, nil
end

local function onSetFlying(player: Player, value: unknown)
	if not Limiter.consume(player, 1) then
		return
	end
	if type(value) ~= "boolean" then
		return
	end
	if value == false then
		Flight.stop(player, "landed")
		return
	end
	if flying[player] then
		return
	end
	local ok, reason = start(player)
	if not ok then
		notify(player, { action = "flight", ok = false, reason = reason })
	end
end

-- Titik kembali di hub (sama dengan HUB_RETURN di SecretRealm): penerbang yang melewati tepi lubang Realm
-- dipindahkan ke sini, karena dinding lubang (40 stud) lebih rendah dari batas terbang (MaxY 120) dan
-- gerbang harus tetap satu-satunya pintu masuk.
local HUB_RETURN = Vector3.new(0, 4, 9)

local function ejectFromHollow(player: Player)
	local root = livingRoot(player)
	if root then
		(root.Parent :: Model):PivotTo(CFrame.new(HUB_RETURN))
	end
end

local function hook(player: Player)
	player.CharacterRemoving:Connect(function()
		Flight.stop(player, "dead")
	end)
end

function Flight.start()
	Remotes.event("SetFlying").OnServerEvent:Connect(onSetFlying)

	Players.PlayerRemoving:Connect(function(player)
		flying[player] = nil
	end)
	Players.PlayerAdded:Connect(hook)
	for _, player in Players:GetPlayers() do
		hook(player)
	end

	task.spawn(function()
		while true do
			task.wait(FlightData.WatchdogSeconds)
			for player in flying do
				local stop, reason = FlightMath.shouldEndFlight(stateOf(player))
				if stop then
					Flight.stop(player, reason)
					if reason == "realm" then
						ejectFromHollow(player)
					end
				end
			end
		end
	end)
end

return Flight
