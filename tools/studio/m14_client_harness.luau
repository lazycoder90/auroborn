--!nocheck
-- Harness klien uji 2 pemain (M14): LocalScript SEMENTARA di StarterPlayerScripts. Bereaksi pada atribut Player `HPhase` dari server harness.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local lp = Players.LocalPlayer
local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))
local report = ReplicatedStorage:WaitForChild("M14Report")
local log = {}
Remotes.event("ActionResult").OnClientEvent:Connect(function(r)
	if type(r) == "table" then
		table.insert(
			log,
			{ a = r.action, ok = r.ok, reason = r.reason, tokens = r.tokens, node = r.node }
		)
	end
end)

local function root()
	local c = lp.Character or lp.CharacterAdded:Wait()
	return c:WaitForChild("HumanoidRootPart")
end
local function pivot(pos: Vector3, look: Vector3?)
	local c = lp.Character or lp.CharacterAdded:Wait()
	c:PivotTo(if look then CFrame.lookAt(pos, look) else CFrame.new(pos))
end
local function hold(prompt: ProximityPrompt, secs: number)
	prompt:InputHoldBegin()
	task.wait(secs)
	prompt:InputHoldEnd()
	task.wait(0.4)
end
local function worldFind(name: string): Instance?
	return Workspace:WaitForChild("World"):FindFirstChild(name, true)
end

local handlers = {}
function handlers.setup()
	Remotes.event("DebugCommand"):FireServer("tier", 3, 1)
end
function handlers.vein()
	local vein = worldFind("SpiritVein")
	pivot(vein.Position + Vector3.new(0, 3, 0))
	task.wait(1.5)
	Remotes.event("SetMeditating"):FireServer(true)
end
function handlers.stopMeditate()
	Remotes.event("SetMeditating"):FireServer(false)
end
function handlers.novein()
	local vein = worldFind("SpiritVein")
	pivot(Vector3.new(-vein.Position.X, 4, -vein.Position.Z) + Vector3.new(0, 0, 0))
	task.wait(1.5)
	Remotes.event("SetMeditating"):FireServer(true)
end
function handlers.egg()
	local mound = worldFind("NestMound_spirit_chicken")
	pivot(mound.Position + Vector3.new(0, 3, -6), mound.Position)
	task.wait(1)
	Remotes.event("NestTake"):FireServer("spirit_chicken")
end
function handlers.eggDone()
	pivot(Vector3.new(0, 4, 9))
end
function handlers.realm()
	pivot(Vector3.new(10.7, 3, -22))
	task.wait(1)
	hold(worldFind("RealmGate"):FindFirstChildOfClass("ProximityPrompt"), 1.1)
	local zone = Workspace.World:WaitForChild("SecretRealm")
	local node = zone:WaitForChild("rime_blossom_1")
	pivot(node.Position + Vector3.new(0, 3, 4))
	task.wait(0.8)
	hold(node.ProximityPrompt, 0.9)
	hold(node.ProximityPrompt, 0.9) -- langsung lagi: harus ditolak (jeda per pemain)
	local node2 = zone:WaitForChild("ice_orchid_1")
	pivot(node2.Position + Vector3.new(0, 3, 4))
	task.wait(0.8)
	hold(node2.ProximityPrompt, 0.9)
end
function handlers.realmHeart()
	local zone = Workspace.World:WaitForChild("SecretRealm")
	local heart = zone:WaitForChild("heart")
	local warden = zone:WaitForChild("FrostWarden")
	local away = ((heart.Position - warden.Position) * Vector3.new(1, 0, 1)).Unit
	pivot(heart.Position - away * 11 + Vector3.new(0, 3, 0))
	task.wait(0.4)
	hold(heart.ProximityPrompt, 0.8)
	pivot(heart.Position - away * 32 + Vector3.new(0, 3, 0))
end
function handlers.king()
	local ok, board = pcall(function()
		return Remotes.func("GetKingBoard"):InvokeServer()
	end)
	local top = {}
	if ok and board and board.top then
		for i, e in board.top do
			top[i] = { name = e.name, qi = e.qi }
		end
	end
	report:FireServer("king", { ok = ok, top = top, mine = ok and board and board.mine or nil })
end

local last = ""
local function onPhase()
	local v = lp:GetAttribute("HPhase")
	if v == nil or v == last then
		return
	end
	last = v
	local name = string.match(v, "^[^@]+")
	local fn = handlers[name]
	if fn then
		task.spawn(function()
			local ok, err = pcall(fn)
			if not ok then
				report:FireServer("error", tostring(err))
			end
		end)
	end
	if name == "stopAll" or name == "eggDone" or name == "king" then
		task.delay(1, function()
			report:FireServer("log_" .. name, log)
		end)
	end
end
lp:GetAttributeChangedSignal("HPhase"):Connect(onPhase)
onPhase()
