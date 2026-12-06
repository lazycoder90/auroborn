# M22: upgrade petak, tungku pil, altar tetas

Rencana: `docs/plan/m21-m22-hub-petak-upgrade.md`. Cabang `m22-upgrade-stasiun` (dari `m21-hub-petak`). Biaya hanya Spirit Stone;
tier kultivasi tidak pernah dijual.

## Data dan aturan
`Data/Upgrades.luau` (level 1 gratis = default profil, level 2-5 dibeli). `UpgradeMath` (murni): `level`, `effect`, `check`, `purchase`,
`legacyLevels`, `effectText`. Alasan tolak: `bad_kind`, `max_level`, `tier_too_low`, `wrong_shrine`, `not_enough_stones`.

| Stasiun | Level 1 | 2 | 3 | 4 | 5 |
|---|---|---|---|---|---|
| Petak (tier / biaya) | 4 | 6 (2 / 400) | 9 (4 / 2.500) | 12 (5 / 12.000) | 16 (7 / 60.000) |
| Tungku (tier / biaya) | 1 slot | 2 (3 / 600) | 2 + borongan 3 (4 / 4.000) | 3 + borongan 3 (5 / 20.000) | 3 + borongan 5, 20% cepat (6 / 100.000) |
| Altar (kuil, tier / biaya) | 1 slot | 2 (kuil 1, 3 / 800) | 2, 15% cepat (kuil 2, 4 / 5.000) | 3 (kuil 3, 5 / 25.000) | 4, 30% cepat (kuil 4, 7 / 120.000) |

Game pass Extra Slots tetap bonus rata di atas level: +2 petak, +1 slot tungku, +1 slot tetas. Borongan: `FurnaceBrew(slot, "qi", itemKey, count)`
memakai `count` herbal sejenis dalam satu slot, waktu x count (tidak ada Qi baru), hasil `count` pil sejenis.

Robux: `FinishTimer` ditolak (`batch_brew`) untuk seduhan borongan, dan `FinishTimer` tanpa parameter / `FinishAllTimers` melewatinya
(`ProductMath.runningTimers` tidak memuatnya), karena satu pembelian akan menghasilkan sampai 5 pil (keputusan pemilik 2026-12-06). Tombol
"Finish (R$)" disembunyikan untuk seduhan itu.

## Remote dan server
`StationUpgrade(kind)` (RemoteFunction, `Limiter`): bentuk -> data -> jarak -> `UpgradeMath.purchase` -> sinkron bedeng/tungku/altar -> replikasi.
Jarak: petak <= `Config.UpgradeBedDistance` (40) dari pusat bedeng; tungku <= `FurnaceInteractDistance`; altar <= `ShrineInteractDistance` (16)
dari kuil yang tepat (id kuil dari `WorldMath`, posisi dari `World.shrinePosition`).
UI: prompt `U` di bedeng, baris upgrade di panel tungku dan altar, prompt ritual di tiap kuil (`ShrineVisuals`).

## Profil v2
`dataVersion` 2, `upgrades = { garden, furnace, altar }`. Migrasi v1 -> v2 memberi level setara kapasitas lama (tier >= 4: level 2 untuk
ketiganya), jadi tidak ada yang kehilangan slot. Kunci slot: petak 1..16, tungku 1..4, altar 1..5. `InventorySanitize` menjepit level 1..5 dan
membuang seduhan dengan `count` tidak sah.

## Pacing (`tools/simulate_avg.sh 2.5 250 missions=1`, SEEDS=20; pemain teladan membeli upgrade secepat bisa)
Hari kumulatif sampai tier:

| | Golden Core | Nascent | Spirit Tr. | Tribulation | Immortal |
|---|---|---|---|---|---|
| Target tetap | 3,1 | 10,1 | 24,1 | 45,1 | 73,1 |
| Tanpa upgrade (sebelum M22) | 4,6 | 16,6 | 34,8 | 79,4 | 91,8 |
| **Dengan upgrade (tabel di atas)** | 4,4 | 13,4 | 26,7 | 58,6 | 70,2 |

Hanya petak yang mempercepat pacing (tanpa petak: lebih lambat dari awal, Stone terbagi ke upgrade lain; tanpa tungku: sedikit lebih cepat;
tanpa altar: sama). Tabel petak rencana dipilih pemilik (2026-12-05) walau 24% lebih cepat dari pacing lama, karena lebih dekat ke target tetap
`Realms.targetDays` (tidak disentuh). Alternatif yang diukur dan ditolak: 4/6/8/10/12 dengan tier 1/4/6/7/8 dan biaya x5 (Immortal 80,6),
4/6/7/8/9 (85,2). Simulasi tidak memodelkan borongan tungku (hanya mengurangi bolak-balik) dan menganggap peziarahan ke kuil instan.
Angka 5 seed berderau besar; semua angka di atas 20 seed (galat baku +-2-5 hari).

## Terbukti dan belum
Terbukti (Lune, typecheck, selene, stylua, rojo build): data, `UpgradeMath` (tiap alasan), borongan, kecepatan, migrasi (kapasitas sesudah >=
sebelum untuk tier 1-8 dengan/tanpa pass, hasil sama bila diulang), sanitasi, pendaftaran remote; mutasi membuat tes merah.
Belum terbukti: Studio (bedeng melebar, prompt U/ritual, panel tungku/altar, tangkapan layar), 2 pemain, DataStore nyata (migrasi v2 hanya di Lune),
sentuh, gamepad, ponsel, instance count dengan bedeng 16 slot. Harness `tools/studio` untuk M22 belum ditulis.
