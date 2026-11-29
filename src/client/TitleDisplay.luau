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
	-- Prioritas: gelar bulanan King (KingTitle) mengalahkan gelar kosmetik; lencana Former King di baris kedua.
	local lines: { string } = {}
	local kingTitle = player:GetAttribute("KingTitle")
	local cosmetic = player:GetAttribute("Title")
	if type(kingTitle) == "string" and kingTitle ~= "" then
		table.insert(lines, kingTitle)
	elseif type(cosmetic) == "string" and cosmetic ~= "" then
		table.insert(lines, cosmetic)
	end
	if player:GetAttribute("FormerKing") == true and player:GetAttribute("KingRank") ~= 1 then
		table.insert(lines, "Former King")
	end
	local title = table.concat(lines, "\n")
	if title == "" then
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
		gui.Size = UDim2.fromOffset(240, 40)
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
	if existing and existing:IsA("BillboardGui") then
		existing.Size = UDim2.fromOffset(240, 20 * #lines)
	end
end

local function watch(player: Player)
	for _, name in { "Title", "KingTitle", "FormerKing", "KingRank" } do
		player:GetAttributeChangedSignal(name):Connect(function()
			refresh(player)
		end)
	end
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
