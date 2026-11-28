--!strict
-- Fungsi tabel murni (tanpa layanan Roblox) supaya bisa diuji di luar Studio.

local TableUtil = {}

function TableUtil.deepCopy<T>(value: T): T
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for k, v in value :: any do
		copy[k] = TableUtil.deepCopy(v)
	end
	return copy :: any
end

local function isPlainDictionary(t: any): boolean
	if type(t) ~= "table" then
		return false
	end
	-- Tabel kosong dianggap dictionary; larik (indeks 1..n) tidak ikut direkonsiliasi.
	return next(t) == nil or t[1] == nil
end

-- Mengisi kunci yang hilang di `target` dari `template` secara rekursif.
-- Nilai yang sudah ada tidak diubah; larik dibiarkan apa adanya.
function TableUtil.reconcile(target: { [any]: any }, template: { [any]: any })
	for key, templateValue in template do
		local current = target[key]
		if current == nil then
			target[key] = TableUtil.deepCopy(templateValue)
		elseif isPlainDictionary(current) and isPlainDictionary(templateValue) then
			TableUtil.reconcile(current, templateValue)
		end
	end
end

return TableUtil
