--!strict
-- Panel Settings (tombol O, M19): volume efek, ukuran UI, kurangi gerakan, penanda tutorial, efek rendah, palet buta warna.
-- Hanya tampilan: nilai dikirim lewat Prefs.set (remote SetSetting) dan divalidasi server; panel digambar ulang dari data.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local SettingsData = require(Shared:WaitForChild("Data"):WaitForChild("Settings"))
local Prefs = require(script.Parent.Prefs)
local UiKit = require(script.Parent.UiKit)

local label, row, button = UiKit.label, UiKit.row, UiKit.button
local Theme = UiKit.Theme

local SettingsUi = {}

local localPlayer = Players.LocalPlayer

function SettingsUi.start()
	local gui = localPlayer:WaitForChild("PlayerGui"):WaitForChild("GardenUi") :: ScreenGui
	local frame, list, _, subtitle =
		UiKit.panelFrame(gui, "Settings", Vector2.new(480, 420), "Settings")
	subtitle.Text = "Saved to your profile"
	local openButton = UiKit.menuButton(gui, "Settings", "O", 10, Theme.muted)

	local codeText = ""
	local codeResult = "Enter a promo code (Spirit Stones only)."
	local REASONS: { [string]: string } = {
		bad_input = "Letters, digits, - and _ only.",
		unknown = "Unknown code.",
		not_yet = "This code is not active yet.",
		expired = "This code has expired.",
		already = "You already used this code.",
		slow_down = "Too many tries. Wait a minute.",
		rate = "Slow down.",
		full = "Your Spirit Stone pouch is full. Spend some first.",
	}
	local render: () -> ()

	local function redeem()
		local text = codeText
		task.spawn(function()
			local ok, result = pcall(function()
				return Remotes.func("RedeemCode"):InvokeServer(text)
			end)
			if ok and type(result) == "table" then
				if result.ok then
					codeResult = `Redeemed: +{result.stones} Spirit Stones`
					codeText = ""
				else
					codeResult = REASONS[result.reason] or "Could not redeem."
				end
			else
				codeResult = "Could not redeem."
			end
			if frame.Visible then
				render()
			end
		end)
	end

	render = function()
		UiKit.clearList(list)
		for index, def in SettingsData.Defs do
			local r = row(list, index, Theme.primary)
			r.Size = UDim2.new(1, -8, 0, if def.note then 56 else 46)
			label(
				r,
				def.label,
				UDim2.fromOffset(16, 6),
				UDim2.new(0.5, -16, 0, 20),
				14,
				UiKit.TEXT,
				true
			)
			if def.note then
				label(
					r,
					def.note,
					UDim2.fromOffset(16, 30),
					UDim2.new(0.6, -16, 0, 18),
					12,
					UiKit.MUTED,
					false
				)
			end
			if def.kind == "bool" then
				local on = Prefs.flag(def.key)
				button(
					r,
					if on then "On" else "Off",
					UDim2.new(1, -96, 0, 10),
					UDim2.fromOffset(80, 28),
					if on then Theme.success else Theme.track,
					true,
					function()
						Prefs.set(def.key, not on)
					end
				)
			else
				local value = Prefs.number(def.key)
				local step = def.step or 0.1
				label(
					r,
					`{math.floor(value * 100 + 0.5)}%`,
					UDim2.new(1, -118, 0, 12),
					UDim2.fromOffset(46, 24),
					14,
					UiKit.TEXT,
					true
				)
				button(
					r,
					"-",
					UDim2.new(1, -170, 0, 10),
					UDim2.fromOffset(40, 28),
					Theme.primary,
					value > (def.min or 0),
					function()
						Prefs.set(def.key, Prefs.number(def.key) - step)
						render()
					end
				)
				button(
					r,
					"+",
					UDim2.new(1, -60, 0, 10),
					UDim2.fromOffset(40, 28),
					Theme.primary,
					value < (def.max or 1),
					function()
						Prefs.set(def.key, Prefs.number(def.key) + step)
						render()
					end
				)
			end
		end
		UiKit.sectionHeader(list, "Redeem code", #SettingsData.Defs + 1)
		local r = row(list, #SettingsData.Defs + 2, Theme.gold)
		r.Size = UDim2.new(1, -8, 0, 70)
		local box = UiKit.create("TextBox", {
			Position = UDim2.fromOffset(16, 8),
			Size = UDim2.new(1, -140, 0, 28),
			BackgroundColor3 = Theme.card,
			BorderSizePixel = 0,
			Font = UiKit.Font.body,
			TextSize = 14,
			TextColor3 = Theme.text,
			PlaceholderText = "CODE",
			PlaceholderColor3 = Theme.muted,
			Text = codeText,
			ClearTextOnFocus = false,
			ZIndex = 9,
		}, r)
		box:GetPropertyChangedSignal("Text"):Connect(function()
			codeText = box.Text
		end)
		button(
			r,
			"Redeem",
			UDim2.new(1, -104, 0, 8),
			UDim2.fromOffset(88, 28),
			Theme.success,
			true,
			redeem
		)
		label(
			r,
			codeResult,
			UDim2.fromOffset(16, 42),
			UDim2.new(1, -32, 0, 20),
			12,
			UiKit.MUTED,
			false
		)
	end

	local function toggle()
		if UiKit.toggle(frame) then
			render()
		end
	end
	openButton.Activated:Connect(toggle)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.O then
			toggle()
		end
	end)
	-- Gambar ulang hanya bila nilai pengaturan berubah (snapshot data datang sering; jangan membuang fokus kotak kode).
	local function signature(): string
		local parts = {}
		for _, def in SettingsData.Defs do
			table.insert(
				parts,
				tostring(if def.kind == "bool" then Prefs.flag(def.key) else Prefs.number(def.key))
			)
		end
		return table.concat(parts, ",")
	end
	local shown = signature()
	Prefs.onChanged(function()
		local now = signature()
		if frame.Visible and now ~= shown then
			render()
		end
		shown = now
	end)
end

return SettingsUi
