--!strict
-- Slot suara (M15). id "" = senyap (slot ada, aset belum dipilih). Isi hanya dengan audio milik Roblox
-- ("rbxassetid://<angka>") setelah diperiksa di Studio; tes menjaga bentuknya. Volume 0 < v <= 1.

local Sounds = {}

export type Slot = { id: string, volume: number, looped: boolean? } -- looped: musik/ambien yang diputar terus (Sfx.startLoops)

Sounds.Slots = {
	harvest = { id = "", volume = 0.5 }, -- panen herbal
	hatch = { id = "", volume = 0.6 }, -- binatang menetas
	levelup = { id = "", volume = 0.6 }, -- naik level
	breakthrough = { id = "", volume = 0.8 }, -- terobosan berhasil
	caught = { id = "", volume = 0.7 }, -- disambar penjaga
	buy = { id = "", volume = 0.4 }, -- beli / jual
	bell = { id = "", volume = 0.5 }, -- lonceng isi ulang sarang / rotasi toko
	flight = { id = "", volume = 0.4 }, -- mulai terbang
	crown = { id = "", volume = 0.8 }, -- penobatan Cultivation King (M20)
	ambient = { id = "", volume = 0.25, looped = true }, -- ambien lembah (M20)
	music = { id = "", volume = 0.2, looped = true }, -- musik latar (M20)
	click = { id = "", volume = 0.3 }, -- tombol UI (M16)
} :: { [string]: Slot }

function Sounds.get(name: string): Slot?
	return Sounds.Slots[name]
end

return Sounds
