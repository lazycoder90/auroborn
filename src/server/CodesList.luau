--!strict
-- Daftar kode tebus (M19). SERVER SAJA: kode, hadiah, dan jendela waktunya tidak boleh terbaca klien (ReplicatedStorage dapat
-- dibaca semua pemain). Kosong sampai pemilik menambahkan kode promosi; hadiah hanya Spirit Stone (tidak pernah Qi atau tingkat).
-- Satu kode = satu entri: `id` (kunci tersimpan, jangan diubah setelah dipakai pemain), `code` (yang diketik, huruf besar,
-- A-Z 0-9 - _ maks 32), `stones`, `startsAt`/`expiresAt` (detik UNIX, opsional).

local List: { { id: string, code: string, stones: number, startsAt: number?, expiresAt: number? } } =
	{}

return List
