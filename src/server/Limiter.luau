--!strict
-- Pembatas laju per pemain (token bucket) untuk handler remote. Murah dan dipanggil PALING AWAL,
-- sebelum validasi lain, supaya spam ditolak sebelum menyentuh data atau DataStore.
-- Bucket dibersihkan saat pemain keluar.

local Players = game:GetService("Players")

local Limiter = {}

type Bucket = { tokens: number, updatedAt: number }

local CAPACITY = 10 -- lonjakan maksimum
local REFILL_PER_SECOND = 5 -- laju rata-rata yang diizinkan

local buckets: { [Player]: Bucket } = setmetatable({}, { __mode = "k" }) :: any -- kunci lemah: tidak bocor bila remote tiba setelah pemain keluar

-- Mengembalikan true bila aksi diizinkan (dan menghabiskan `cost` token).
function Limiter.consume(player: Player, cost: number?): boolean
	local now = os.clock()
	local bucket: Bucket = buckets[player] or { tokens = CAPACITY, updatedAt = now }
	bucket.tokens = math.min(CAPACITY, bucket.tokens + (now - bucket.updatedAt) * REFILL_PER_SECOND)
	bucket.updatedAt = now
	buckets[player] = bucket

	local price = cost or 1
	if bucket.tokens < price then
		return false
	end
	bucket.tokens -= price
	return true
end

Players.PlayerRemoving:Connect(function(player)
	buckets[player] = nil
end)

return Limiter
