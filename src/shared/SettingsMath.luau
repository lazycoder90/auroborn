--!strict
-- Hitungan murni pengaturan pemain (M19): bawaan, pembersihan profil, dan validasi perubahan dari klien. Tanpa layanan Roblox.

local SettingsData = require(script.Parent.Data.Settings)

local SettingsMath = {}

export type State = { [string]: number | boolean }

function SettingsMath.newState(): State
	local state: State = {}
	for _, def in SettingsData.Defs do
		state[def.key] = def.default
	end
	return state
end

-- Nilai sah untuk `def`, atau nil bila tipe/angka tidak valid. Angka dijepit ke rentang dan dibulatkan ke kelipatan step.
function SettingsMath.coerce(def: SettingsData.Def, value: unknown): (number | boolean)?
	if def.kind == "bool" then
		return if type(value) == "boolean" then value else nil
	end
	if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
		return nil
	end
	local lo, hi, step = def.min or 0, def.max or 1, def.step or 0.1
	local clamped = math.clamp(value, lo, hi)
	local snapped = lo + math.floor((clamped - lo) / step + 0.5) * step
	return math.clamp(math.floor(snapped * 1000 + 0.5) / 1000, lo, hi)
end

-- Profil lama/rusak -> keadaan lengkap: kunci asing dibuang, nilai tak sah diganti bawaan.
function SettingsMath.sanitize(raw: unknown): State
	local state = SettingsMath.newState()
	if type(raw) == "table" then
		for _, def in SettingsData.Defs do
			local value = SettingsMath.coerce(def, (raw :: any)[def.key])
			if value ~= nil then
				state[def.key] = value
			end
		end
	end
	return state
end

-- Mengubah satu pengaturan dari klien. Mengembalikan (ok, alasan).
function SettingsMath.set(state: State, key: unknown, value: unknown): (boolean, string?)
	if type(key) ~= "string" then
		return false, "bad_key"
	end
	local def = SettingsData.ByKey[key]
	if def == nil then
		return false, "bad_key"
	end
	local clean = SettingsMath.coerce(def, value)
	if clean == nil then
		return false, "bad_value"
	end
	state[key] = clean
	return true, nil
end

-- Nilai efektif dengan bawaan bila kunci tidak ada (dipakai klien yang datanya belum tiba).
function SettingsMath.get(state: State?, key: string): number | boolean
	local def = SettingsData.ByKey[key]
	assert(def, `pengaturan tak dikenal: {key}`)
	local value = if state then state[key] else nil
	if value == nil then
		return def.default
	end
	return value
end

return SettingsMath
