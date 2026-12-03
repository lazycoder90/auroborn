--!strict
-- Daftar Secret Realm berurutan. Realm aktif ditentukan dari tanggal (SecretRealmMath), bergilir tiap WindowSeconds.
-- Menambah realm: buat berkas data baru di folder ini lalu tambahkan ke `List`.

local SecretRealms = {}

SecretRealms.EpochSeconds = 1795996800 -- 2026-11-30 00:00 UTC (Senin): awal jendela pertama
SecretRealms.WindowSeconds = 14 * 86400 -- satu realm tiap 14 hari
SecretRealms.ClaimGraceSeconds = 3 * 86400 -- hadiah masih bisa ditukar sekian lama setelah realm berakhir
SecretRealms.EnterDistance = 14 -- jarak maksimum ke gerbang hub (diperiksa server)
SecretRealms.GatherDistance = 12
SecretRealms.GuardianChaseSpeed = 14 -- lebih lambat dari lari pemain (16): bisa dilolosi
SecretRealms.GuardianReactionSeconds = 1.2 -- jeda sejak pemain terlihat sebelum mengejar (cukup untuk satu panen)
SecretRealms.GuardianAggroFactor = 1.6 -- jarak pandang = patrolRadius x ini
SecretRealms.GuardianCatchRadius = 4.5
SecretRealms.GuardianStunSeconds = 3

SecretRealms.List = {
	require(script.frozen_lotus_hollow),
	require(script.ember_caldera),
	require(script.rime_spire),
} :: { any }

SecretRealms.ById = {} :: { [string]: any }
for _, realm in SecretRealms.List do
	SecretRealms.ById[realm.id] = realm
end

return SecretRealms
