--!nocheck
-- Harness klien uji 2 pemain (M15.4): LocalScript SEMENTARA di StarterPlayerScripts. Mengikuti atribut Player HPos (posisi) dan HMed (meditasi).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local lp = Players.LocalPlayer
local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))

local lastMed = nil
task.spawn(function()
	while true do
		task.wait(0.2)
		local pos = lp:GetAttribute("HPos")
		local c = lp.Character
		if pos and c and c.PrimaryPart then
			c:PivotTo(CFrame.new(pos))
		end
		local med = lp:GetAttribute("HMed")
		if med ~= nil and med ~= lastMed and lp:GetAttribute("Meditating") ~= med then
			lastMed = med
			Remotes.event("SetMeditating"):FireServer(med)
		end
	end
end)
