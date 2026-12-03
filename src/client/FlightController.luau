--!strict
-- Terbang pedang di klien (M15). Server memutuskan boleh/tidak (atribut Player "Flying" dan rig pedang);
-- klien hanya menggerakkan karakternya sendiri (LinearVelocity + AlignOrientation) selama atribut itu true,
-- dan menggambar jejak pedang (Trail) untuk semua pemain terbang pada LOD aura "full".
--
-- Kendali: F atau tombol layar "Fly" = mulai/berhenti; W/A/S/D (atau stik) relatif kamera; Space = naik,
-- Shift = turun; di layar sentuh tombol naik/turun. Batas kecepatan/tinggi: FlightMath.clampVelocity.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FlightData = require(Shared:WaitForChild("Data"):WaitForChild("Flight"))
local Cosmetics = require(Shared:WaitForChild("Data"):WaitForChild("Cosmetics"))
local FlightMath = require(Shared:WaitForChild("FlightMath"))
local Realms = require(Shared:WaitForChild("Data"):WaitForChild("Realms"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local AuraController = require(script.Parent.AuraController)
local CultivationHud = require(script.Parent.CultivationHud) -- posisi tombol relatif hotbar (M16)
local Toast = require(script.Parent.Toast)
local UiKit = require(script.Parent.UiKit)
local UiScale = require(script.Parent.UiScale)
local Theme = UiKit.Theme

local FlightController = {}

local localPlayer = Players.LocalPlayer

local REASONS: { [string]: string } = {
	dead = "You cannot fly right now.",
	tier = `Sword flight unlocks at {Realms.getTier(FlightData.MinTier).name}.`,
	carrying = "You cannot fly while carrying an egg.",
	meditating = "Stop meditating first.",
	stunned = "You are stunned.",
	busy = "Wait for the breakthrough to finish.",
	realm = "You cannot fly inside the Secret Realm.",
}
local END_REASONS: { [string]: string } = {
	carrying = "The egg weighs you down: you land.",
	tier = "Your cultivation no longer carries you.",
	realm = "The Secret Realm pulls you down: back to the hub.",
	too_high = "The sky is too thin: you descend.",
	too_low = "You fell out of the sky.",
}

type Movers = {
	velocity: LinearVelocity,
	orientation: AlignOrientation,
	attachment: Attachment,
	humanoid: Humanoid,
	connection: RBXScriptConnection,
}
local movers: Movers? = nil
local upHeld, downHeld = false, false

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

-- Vektor gerak dari modul kendali Roblox (bekerja saat PlatformStand); cadangan: Humanoid.MoveDirection.
local function moveVector(humanoid: Humanoid): Vector3
	local ok, controls = pcall(function()
		local scripts = localPlayer:FindFirstChild("PlayerScripts")
		local module = scripts and scripts:FindFirstChild("PlayerModule")
		if module == nil then
			return nil
		end
		return (require(module :: ModuleScript) :: any):GetControls()
	end)
	if ok and controls then
		local v = controls:GetMoveVector()
		if typeof(v) == "Vector3" and v.Magnitude > 0 then
			-- Vektor kendali relatif kamera (x = kanan, z = maju negatif).
			local camera = workspace.CurrentCamera
			local look = camera.CFrame.LookVector
			local right = camera.CFrame.RightVector
			local forward = Vector3.new(look.X, 0, look.Z)
			local side = Vector3.new(right.X, 0, right.Z)
			local out = forward * -v.Z + side * v.X
			return if out.Magnitude > 0 then out.Unit * math.min(v.Magnitude, 1) else Vector3.zero
		end
		return Vector3.zero
	end
	return humanoid.MoveDirection
end

local function stopMovers()
	local m = movers
	if m == nil then
		return
	end
	movers = nil
	m.connection:Disconnect()
	m.velocity:Destroy()
	m.orientation:Destroy()
	m.attachment:Destroy()
	if m.humanoid.Parent ~= nil then
		m.humanoid.PlatformStand = false
	end
end

local function startMovers()
	stopMovers()
	local character = localPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid == nil or root == nil or not root:IsA("BasePart") then
		return
	end
	local attachment = Instance.new("Attachment")
	attachment.Name = "FlightAttachment"
	attachment.Parent = root
	local velocity = Instance.new("LinearVelocity")
	velocity.Name = "FlightVelocity"
	velocity.Attachment0 = attachment
	velocity.RelativeTo = Enum.ActuatorRelativeTo.World
	velocity.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	velocity.MaxForce = math.huge
	velocity.VectorVelocity = Vector3.zero
	velocity.Parent = root
	local orientation = Instance.new("AlignOrientation")
	orientation.Name = "FlightOrientation"
	orientation.Mode = Enum.OrientationAlignmentMode.OneAttachment
	orientation.Attachment0 = attachment
	orientation.Responsiveness = 25
	orientation.MaxTorque = math.huge
	orientation.CFrame = root.CFrame
	orientation.Parent = root
	humanoid.PlatformStand = true

	local connection = RunService.RenderStepped:Connect(function()
		if root.Parent == nil then
			return
		end
		local move = moveVector(humanoid)
		local horizontal = move * FlightData.Speed
		local vertical = ((if upHeld then 1 else 0) - (if downHeld then 1 else 0))
			* FlightData.VerticalSpeed
		local vx, vy, vz =
			FlightMath.clampVelocity(horizontal.X, vertical, horizontal.Z, root.Position.Y)
		velocity.VectorVelocity = Vector3.new(vx, vy, vz)
		local camera = workspace.CurrentCamera
		local look = camera.CFrame.LookVector
		local facing = if horizontal.Magnitude > 0.5
			then Vector3.new(horizontal.X, 0, horizontal.Z).Unit
			else Vector3.new(look.X, 0, look.Z)
		if facing.Magnitude > 0.05 then
			-- Condong ke depan saat melaju.
			local tilt = if horizontal.Magnitude > 0.5 then math.rad(-25) else 0
			orientation.CFrame = CFrame.lookAt(Vector3.zero, facing) * CFrame.Angles(tilt, 0, 0)
		end
	end)
	movers = {
		velocity = velocity,
		orientation = orientation,
		attachment = attachment,
		humanoid = humanoid,
		connection = connection,
	}
end

-- Jejak pedang pemain mana pun (hanya LOD "full").
local function updateTrail(player: Player)
	local character = player.Character
	local rig = character and character:FindFirstChild("SwordRig")
	local blade = rig and rig:FindFirstChild("Blade")
	if blade == nil or not blade:IsA("BasePart") then
		return
	end
	local wantTrail = AuraController.lodOf(player) == "full"
	local existing = blade:FindFirstChild("SwordTrail")
	if wantTrail and existing == nil then
		local s = FlightData.Sword
		local shapeId = player:GetAttribute("SwordShape")
		local shape = if type(shapeId) == "string" then Cosmetics.SwordById[shapeId] else nil
		local bladeLength = if shape and shape.bladeSize then shape.bladeSize[3] else s.bladeSize[3]
		local trailColor = if shape then shape.trailColor else s.trailColor
		local a0 = Instance.new("Attachment")
		a0.Name = "TrailA"
		a0.Position = Vector3.new(0, 0, bladeLength / 2)
		a0.Parent = blade
		local a1 = Instance.new("Attachment")
		a1.Name = "TrailB"
		a1.Position = Vector3.new(0, 0, -bladeLength / 2)
		a1.Parent = blade
		local trail = Instance.new("Trail")
		trail.Name = "SwordTrail"
		trail.Attachment0 = a0
		trail.Attachment1 = a1
		trail.Color = ColorSequence.new(rgb(trailColor))
		trail.Transparency = NumberSequence.new(0.3, 1)
		trail.Lifetime = s.trailLifetime
		trail.LightEmission = 0.6
		trail.Parent = blade
	elseif not wantTrail and existing then
		existing:Destroy()
	end
end

local function toggle()
	local flying = localPlayer:GetAttribute("Flying") == true
	Remotes.event("SetFlying"):FireServer(not flying)
end

function FlightController.start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "FlightGui"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 10
	gui.Parent = localPlayer:WaitForChild("PlayerGui")
	UiScale.attach(gui)

	-- Di kanan hotbar (M16): Fly di baris hotbar, Up/Down (sentuh) bertumpuk di atasnya (satu kolom agar
	-- muat di lebar desain 900 dan tidak menyentuh kolom menu kanan).
	local function button(name: string, text: string, x: number, y: number): TextButton
		local b = Instance.new("TextButton")
		b.Name = name
		b.AnchorPoint = Vector2.new(0, 1)
		b.Position = UDim2.new(0.5, CultivationHud.SideGap + x, 1, -CultivationHud.BottomMargin + y)
		b.Size = UDim2.fromOffset(92, 52)
		b.BackgroundColor3 = Theme.primary
		b.Font = Enum.Font.GothamBold
		b.TextSize = 14
		b.TextColor3 = Color3.new(1, 1, 1)
		b.Text = text
		b.Visible = false
		b.Parent = gui
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 8)
		corner.Parent = b
		return b
	end
	local flyButton = button("Fly", "Fly (F)", 0, 0)
	local upButton = button("Up", "Up", 0, -60)
	local downButton = button("Down", "Down", 0, -120)
	local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

	local function refreshButtons()
		local tier = localPlayer:GetAttribute("Tier")
		local unlocked = type(tier) == "number" and tier >= FlightData.MinTier
		local flying = localPlayer:GetAttribute("Flying") == true
		flyButton.Visible = unlocked
		flyButton.Text = if flying then "Land (F)" else "Fly (F)"
		upButton.Visible = unlocked and flying and touch
		downButton.Visible = unlocked and flying and touch
	end
	flyButton.Activated:Connect(toggle)
	upButton.MouseButton1Down:Connect(function()
		upHeld = true
	end)
	upButton.MouseButton1Up:Connect(function()
		upHeld = false
	end)
	downButton.MouseButton1Down:Connect(function()
		downHeld = true
	end)
	downButton.MouseButton1Up:Connect(function()
		downHeld = false
	end)

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.F then
			toggle()
		elseif input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonA then
			upHeld = true
		elseif
			input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.ButtonL2
		then
			-- ButtonB sudah dipakai UiKit untuk menutup panel; turun memakai pelatuk kiri.
			downHeld = true
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonA then
			upHeld = false
		elseif
			input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.ButtonL2
		then
			downHeld = false
		end
	end)

	localPlayer:GetAttributeChangedSignal("Flying"):Connect(function()
		if localPlayer:GetAttribute("Flying") == true then
			startMovers()
		else
			stopMovers()
			upHeld, downHeld = false, false
		end
		refreshButtons()
	end)
	localPlayer:GetAttributeChangedSignal("Tier"):Connect(refreshButtons)
	localPlayer.CharacterAdded:Connect(function()
		stopMovers()
	end)
	refreshButtons()

	Remotes.event("ActionResult").OnClientEvent:Connect(function(result)
		if type(result) ~= "table" or result.action ~= "flight" then
			return
		end
		if result.ok == false then
			Toast.show(REASONS[result.reason] or "You cannot fly right now.", "bad")
		elseif result.flying == false and END_REASONS[result.reason] then
			Toast.show(END_REASONS[result.reason], "info")
		end
	end)

	-- Jejak pedang pemain terbang (termasuk diri sendiri), diperbarui tiap 0,5 dtk mengikuti LOD aura.
	local accumulator = 0
	RunService.Heartbeat:Connect(function(dt)
		accumulator += dt
		if accumulator < 0.5 then
			return
		end
		accumulator = 0
		for _, player in Players:GetPlayers() do
			if player:GetAttribute("Flying") == true then
				updateTrail(player)
			end
		end
	end)
end

return FlightController
