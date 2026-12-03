--!nocheck
-- Harness klien uji 2 pemain (M18): LocalScript SEMENTARA di StarterPlayerScripts. Menjalankan perintah dari atribut Player
-- `HCmd` ("nama@nomor") dengan argumen `HArg` / `HPos`, lalu melapor ke ReplicatedStorage.M18Report ("done", {id, data}).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local lp = Players.LocalPlayer
local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))
local report = ReplicatedStorage:WaitForChild("M18Report")

local actions = {}
Remotes.event("ActionResult").OnClientEvent:Connect(function(r)
	if type(r) == "table" then
		table.insert(actions, r)
	end
end)
local function lastAction(name)
	for i = #actions, 1, -1 do
		if actions[i].action == name then
			return actions[i]
		end
	end
	return nil
end

local function character()
	return lp.Character or lp.CharacterAdded:Wait()
end
local function root()
	return character():WaitForChild("HumanoidRootPart")
end
local function hold(prompt, secs)
	prompt:InputHoldBegin()
	task.wait(secs)
	prompt:InputHoldEnd()
	task.wait(0.4)
end
local function world(name)
	return Workspace:WaitForChild("World"):FindFirstChild(name, true)
end

local H = {}
function H.pos()
	character():PivotTo(CFrame.new(lp:GetAttribute("HPos")))
	return true
end
function H.med()
	Remotes.event("SetMeditating"):FireServer(lp:GetAttribute("HArg") == "1")
	return true
end
function H.claim()
	local ok, res = pcall(function()
		return Remotes.func("ClaimAlbum"):InvokeServer(lp:GetAttribute("HArg"))
	end)
	return ok and { ok = res.ok, reason = res.reason, stones = res.stones }
		or { err = tostring(res) }
end
function H.train()
	local track = world("TrainingTrack")
	local start = track:WaitForChild("TrainingStart")
	character():PivotTo(CFrame.new(start.Position + Vector3.new(0, 3, 0)))
	task.wait(0.8)
	local before = #actions
	hold(start:FindFirstChildOfClass("ProximityPrompt"), 0.2)
	local hum = character():FindFirstChildOfClass("Humanoid")
	local legs = { 2, 3, 4, 5, 6, 1 }
	for _, i in legs do
		local pad = i == 1 and start or track:WaitForChild(`TrainingCheckpoint{i}`)
		hum:MoveTo(pad.Position)
		local t = os.clock()
		while
			((root().Position - pad.Position) * Vector3.new(1, 0, 1)).Magnitude > 3.5
			and os.clock() - t < 8
		do
			task.wait(0.05)
		end
	end
	task.wait(1.5)
	for i = #actions, before + 1, -1 do
		local a = actions[i]
		if a.action == "training_done" or a.action == "training_fail" then
			return {
				action = a.action,
				ok = a.ok,
				reason = a.reason,
				seconds = a.seconds,
				rank = a.rank,
				newRank = a.newRank,
				stones = a.stones,
			}
		end
	end
	return { action = "none" }
end
local function gateHold()
	local before = #actions
	hold(world("RealmGate"):FindFirstChildOfClass("ProximityPrompt"), 1.1)
	task.wait(0.6)
	for i = #actions, before + 1, -1 do
		if actions[i].action == "realm_enter" then
			return { ok = actions[i].ok, reason = actions[i].reason, name = actions[i].name }
		end
	end
	return { none = true }
end
function H.gate()
	character():PivotTo(CFrame.new(10.7, 3, -22))
	task.wait(1)
	return gateHold()
end
H.gateHold = gateHold -- tanpa pindah (dipakai saat adegan terobosan)
function H.gather()
	local node = Workspace.World:WaitForChild("SecretRealm"):WaitForChild(lp:GetAttribute("HArg"))
	character():PivotTo(CFrame.new(node.Position + Vector3.new(0, 3, 4)))
	task.wait(0.8)
	local before = #actions
	hold(node.ProximityPrompt, 0.9)
	task.wait(0.5)
	for i = #actions, before + 1, -1 do
		if actions[i].action == "realm_gather" then
			return { ok = actions[i].ok, reason = actions[i].reason, tokens = actions[i].tokens }
		end
	end
	return { none = true }
end
function H.watch() -- pantau akar pemain lain `HArg` selama 11 dtk: Y min/maks (replikasi adegan melayang)
	local target = Players:FindFirstChild(lp:GetAttribute("HArg"))
	local lo, hi, n = math.huge, -math.huge, 0
	local t = os.clock()
	while os.clock() - t < 11 do
		local r = target.Character and target.Character:FindFirstChild("HumanoidRootPart")
		if r then
			lo, hi, n = math.min(lo, r.Position.Y), math.max(hi, r.Position.Y), n + 1
		end
		task.wait(0.1)
	end
	local r = target.Character and target.Character:FindFirstChild("HumanoidRootPart")
	return { lo = lo, hi = hi, n = n, final = r and r.Position.Y }
end

local last = ""
local function onCmd()
	local v = lp:GetAttribute("HCmd")
	if v == nil or v == last then
		return
	end
	last = v
	local name, id = string.match(v, "^([^@]+)@(.+)$")
	local fn = H[name]
	task.spawn(function()
		local ok, res = pcall(fn or function()
			error("perintah tak dikenal " .. tostring(name))
		end)
		report:FireServer("done", { id = id, ok = ok, data = if ok then res else tostring(res) })
	end)
end
lp:GetAttributeChangedSignal("HCmd"):Connect(onCmd)
report:FireServer("ready", true)
onCmd()
