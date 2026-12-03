--!strict
-- Memasang UIScale responsif pada ScreenGui (M13): ikut ukuran kamera/layar, tanpa mengubah tata letak per panel.

local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local UiScaleMath = require(Shared:WaitForChild("UiScaleMath"))
local Prefs = require(script.Parent.Prefs)

local UiScale = {}

function UiScale.attach(gui: ScreenGui)
	local scale = Instance.new("UIScale")
	scale.Name = "ResponsiveScale"
	scale.Parent = gui
	local viewportConnection: RBXScriptConnection? = nil
	local function update()
		local camera = Workspace.CurrentCamera
		if camera then
			local size = camera.ViewportSize
			scale.Scale = UiScaleMath.scaleFor(size.X, size.Y) * Prefs.number("uiScale")
		end
	end
	-- Sambungan ke kamera lama diputus saat CurrentCamera berganti (tidak menumpuk).
	local function watch()
		if viewportConnection then
			viewportConnection:Disconnect()
			viewportConnection = nil
		end
		local camera = Workspace.CurrentCamera
		if camera then
			viewportConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(update)
		end
		update()
	end
	watch()
	Prefs.onChanged(update) -- ukuran UI dari menu Settings
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watch)
	gui.Destroying:Connect(function()
		if viewportConnection then
			viewportConnection:Disconnect()
		end
	end)
end

return UiScale
