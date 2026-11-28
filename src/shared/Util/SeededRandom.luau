--!strict
-- Pembangkit acak deterministik (Park-Miller / Lehmer, modulus 2^31-1). Hanya memakai aritmetika
-- float yang eksak (hasil kali < 2^53), jadi hasilnya sama di semua server dan di uji Lune.
-- Dipakai untuk stok toko: slot waktu yang sama selalu menghasilkan stok yang sama.

local SeededRandom = {}

local MODULUS = 2147483647 -- 2^31 - 1
local MULTIPLIER = 48271

-- Mengembalikan fungsi yang menghasilkan angka 0 < x < 1 pada tiap panggilan.
function SeededRandom.new(seed: number): () -> number
	local state = math.floor(math.abs(seed)) % (MODULUS - 1) + 1 -- 1 .. MODULUS-1, tidak pernah 0
	return function()
		state = (state * MULTIPLIER) % MODULUS
		return state / MODULUS
	end
end

return SeededRandom
