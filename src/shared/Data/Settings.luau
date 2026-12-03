--!strict
-- Pengaturan pemain (M19): definisi, rentang, dan bawaan. Disimpan di profil (`data.settings`) dan diubah lewat remote SetSetting.

export type Def = {
	key: string,
	kind: "number" | "bool",
	label: string,
	default: number | boolean,
	min: number?,
	max: number?,
	step: number?,
	note: string?,
}

local Settings = {}

Settings.Defs = {
	{
		key = "sfx",
		kind = "number",
		label = "Sound effects",
		default = 1,
		min = 0,
		max = 1,
		step = 0.1,
	},
	{
		key = "uiScale",
		kind = "number",
		label = "UI size",
		default = 1,
		min = 0.8,
		max = 1.2,
		step = 0.1,
	},
	{
		key = "reduceMotion",
		kind = "bool",
		label = "Reduce motion",
		default = false,
		note = "No camera shake or pulsing",
	},
	{ key = "markers", kind = "bool", label = "Tutorial markers", default = true },
	{
		key = "lowFx",
		kind = "bool",
		label = "Low effects",
		default = false,
		note = "Simpler auras",
	},
	{
		key = "colorblind",
		kind = "bool",
		label = "Color-blind palette",
		default = false,
		note = "Applies fully after rejoin",
	},
} :: { Def }

Settings.ByKey = {} :: { [string]: Def }
for _, def in Settings.Defs do
	Settings.ByKey[def.key] = def
end

return Settings
