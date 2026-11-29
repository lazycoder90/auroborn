--!strict
-- Memasang UIScale responsif pada ScreenGui (M13): ikut ukuran kamera/layar, tanpa mengubah tata letak per panel.

local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local UiScaleMath = require(Shared:WaitForChild("UiScaleMath"))

local UiScale = {}

function UiScale.attach(gui: ScreenGui)
	local scale = Instance.new("UIScale")
	scale.Name = "ResponsiveScale"
	scale.Parent = gui
	local function update()
		local camera = Workspace.CurrentCamera
		if camera then
			local size = camera.ViewportSize
			scale.Scale = UiScaleMath.scaleFor(size.X, size.Y)
		end
	end
	update()
	local function watch()
		local camera = Workspace.CurrentCamera
		if camera then
			camera:GetPropertyChangedSignal("ViewportSize"):Connect(update)
			update()
		end
	end
	watch()
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watch)
end

return UiScale
