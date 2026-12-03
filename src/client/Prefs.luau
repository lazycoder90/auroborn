--!strict
-- Pengaturan pemain di sisi klien (M19): cermin `data.settings` dari GardenState dengan bawaan bila data belum tiba.
-- Modul tampilan (Sfx, UiScale, Juice, TutorialMarkers, AuraController) membaca dari sini; perubahan dikirim ke server.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local SettingsMath = require(Shared:WaitForChild("SettingsMath"))
local GardenState = require(script.Parent.GardenState)

local Prefs = {}

local function state(): SettingsMath.State?
	local data = GardenState.data
	return if data then data.settings else nil
end

function Prefs.number(key: string): number
	return SettingsMath.get(state(), key) :: number
end

function Prefs.flag(key: string): boolean
	return SettingsMath.get(state(), key) :: boolean
end

-- Menunggu snapshot pertama (maks `seconds`); true bila data sudah ada.
function Prefs.waitForData(seconds: number): boolean
	local deadline = os.clock() + seconds
	while GardenState.data == nil and os.clock() < deadline do
		task.wait(0.05)
	end
	return GardenState.data ~= nil
end

function Prefs.onChanged(fn: () -> ())
	GardenState.onChanged(fn)
end

-- Menulis ke cermin lokal lebih dulu (klik beruntun +/- bertumpuk, bukan hilang), lalu server menetapkan nilai sebenarnya.
function Prefs.set(key: string, value: number | boolean)
	local current = state()
	if current then
		SettingsMath.set(current, key, value)
	end
	Remotes.event("SetSetting"):FireServer(key, value)
end

return Prefs
