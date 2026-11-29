--!strict
-- Gelar kosmetik di atas kepala pemain (dari atribut Player "Title" yang diatur server). Hanya tampilan.

local Players = game:GetService("Players")

local TitleDisplay = {}

local function refresh(player: Player)
	local character = player.Character
	local head = character and character:WaitForChild("Head", 5)
	if head == nil or not head:IsA("BasePart") then
		return
	end
	local existing = head:FindFirstChild("TitleLabel")
	local title = player:GetAttribute("Title")
	if type(title) ~= "string" or title == "" then
		if existing then
			existing:Destroy()
		end
		return
	end
	local label: TextLabel
	if existing and existing:IsA("BillboardGui") then
		label = existing:FindFirstChildOfClass("TextLabel") :: TextLabel
	else
		local gui = Instance.new("BillboardGui")
		gui.Name = "TitleLabel"
		gui.Size = UDim2.fromOffset(220, 24)
		gui.StudsOffset = Vector3.new(0, 3.2, 0)
		gui.MaxDistance = 80
		gui.ResetOnSpawn = false
		gui.Adornee = head
		gui.Parent = head
		label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamMedium
		label.TextSize = 14
		label.TextColor3 = Color3.fromRGB(255, 226, 150)
		label.TextStrokeTransparency = 0.4
		label.Parent = gui
	end
	label.Text = title
end

local function watch(player: Player)
	player:GetAttributeChangedSignal("Title"):Connect(function()
		refresh(player)
	end)
	player.CharacterAdded:Connect(function()
		task.wait(0.5)
		refresh(player)
	end)
	task.defer(refresh, player)
end

function TitleDisplay.start()
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerAdded:Connect(watch)
end

return TitleDisplay
