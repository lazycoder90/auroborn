--!strict
-- Hitungan murni kode tebus (M19): normalisasi input, penebusan sekali per akun, jendela waktu, batas salah ketik. Tanpa layanan Roblox.

local CodesData = require(script.Parent.Data.Codes)

local CodesMath = {}

export type State = { used: { [string]: boolean } }

function CodesMath.newState(): State
	return { used = {} }
end

-- Huruf besar, tanpa spasi tepi; nil bila bukan string, kosong, terlalu panjang, atau memuat karakter di luar A-Z 0-9 - _.
function CodesMath.normalize(input: unknown): string?
	if type(input) ~= "string" or #input > CodesData.MaxLength * 2 then
		return nil
	end
	local text = string.upper(string.match(input, "^%s*(.-)%s*$") or "")
	if text == "" or #text > CodesData.MaxLength or string.find(text, "[^A-Z0-9_%-]") then
		return nil
	end
	return text
end

-- Menebus `input` pada waktu `now` terhadap `list`. Mengembalikan (ok, alasan, stones).
-- Alasan: bad_input | unknown | not_yet | expired | already.
function CodesMath.redeem(
	state: State,
	now: number,
	input: unknown,
	list: { CodesData.Code }
): (boolean, string?, number?)
	local text = CodesMath.normalize(input)
	if text == nil then
		return false, "bad_input", nil
	end
	for _, entry in list do
		if entry.code == text then
			if entry.startsAt and now < entry.startsAt then
				return false, "not_yet", nil
			end
			if entry.expiresAt and now >= entry.expiresAt then
				return false, "expired", nil
			end
			if state.used[entry.id] then
				return false, "already", nil
			end
			state.used[entry.id] = true
			return true, nil, entry.stones
		end
	end
	return false, "unknown", nil
end

-- Penghitung salah ketik per pemain (di memori server): true bila masih boleh mencoba, dan mencatat kegagalan.
export type Failures = { count: number, windowStart: number }

function CodesMath.allowAttempt(f: Failures, now: number): boolean
	if now - f.windowStart >= CodesData.FailureWindowSeconds then
		f.count, f.windowStart = 0, now
	end
	return f.count < CodesData.MaxFailures
end

function CodesMath.noteFailure(f: Failures, now: number)
	if now - f.windowStart >= CodesData.FailureWindowSeconds then
		f.count, f.windowStart = 0, now
	end
	f.count += 1
end

return CodesMath
