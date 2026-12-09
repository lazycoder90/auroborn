# M21 + M22: HUB besar, tori, petak tunggal, upgrade petak/tungku/altar

## Status

Diperbarui: 2026-12-05. M21 dikerjakan di cabang `m21-hub-petak` (kode + tes + audit independen 7 temuan, 6 diperbaiki, 1 kosmetik dibiarkan); **belum diuji di Studio** (tampilan, Terrain, ramp, tanda), `docs/design/m21-hub-petak.md` menunggu persetujuan draf. M22 dikerjakan di cabang `m22-upgrade-stasiun` (kode + tes + audit independen 6 temuan; belum diuji di Studio).
Perbarui blok ini tiap kali satu langkah selesai (tanggal + bukti).

- [x] M21.1 HUB 2x + ruang event + bangunan event (2026-12-05, Lune + typecheck)
- [x] M21.2 Tori >= 2x, jembatan 12 stud, tori agung utara (2026-12-05, Lune + typecheck)
- [x] M21.3 Petak digabung jadi 1 bedeng (2026-12-05, Lune + typecheck)
- [x] M21.4 Jalan peziarah utara + 4 kuil (kerangka) (2026-12-05, Lune + typecheck)
- [x] M21 gerbang hijau, audit, commit (Studio MCP BELUM: tidak terhubung)
- [x] M22.1 Kerangka upgrade (data, UpgradeMath, profil v2 + migrasi, remote) (2026-12-05)
- [x] M22.2 Upgrade petak (2026-12-05)
- [x] M22.3 Upgrade tungku pil (2026-12-05)
- [x] M22.4 Upgrade altar tetas lewat kuil (2026-12-05)
- [x] M22.5 Penyetelan pacing (SEEDS=20), angka dilaporkan ke pemilik (2026-12-05)
- [x] M22 gerbang hijau, audit, commit (Studio MCP + 2 pemain BELUM)

## Konteks

Catatan pemilik setelah melihat peta (7 butir): HUB terlalu kecil dan tidak punya ruang event, tori terlalu kecil,
6 petak di pulau harus jadi 1 petak, dan petak / tungku pil / altar tetas harus bisa di-upgrade. Upgrade altar
dikaitkan ke jalan menuju gunung utara: makin tinggi level, makin jauh dari HUB.

Keputusan pemilik (sesi ini):
- "Altar tetes" = altar tetas. Altar tetap di pulau; upgrade lewat **kuil di jalan utara**.
- **Target hari per tier tetap** (`Realms.targetDays` tidak disentuh). Upgrade disetel dengan simulasi.
- Biaya upgrade: **Spirit Stone saja**.
- **Dua milestone**: M21 dunia, M22 upgrade. Masing-masing diuji, diaudit, di-commit sendiri. Tanpa push.

Ini mengubah keputusan lama "Hub tidak bergeser / pulau tetap" (`docs/design/m15-world-gameplay.md`,
`docs/game-prompt.md` §8). Kedua dokumen diperbarui. Semua angka di bawah bertag [proposal] sampai lolos tes
tata letak dan simulasi.

## M21: dunia (cabang `m21-hub-petak`)

### 1. HUB 2x + ruang event + bangunan event (butir 1, 7)
- `WorldLayout.hub.radius` 35 -> **70**. Inti lama (r < 35) tidak berubah: kios, lapak jual, gazebo King,
  Spirit Vein (r24), lintasan Agility (r31), gerbang Realm (r28), `HUB_RETURN`. Tidak ada migrasi data, teks klien
  "north/south" tetap benar.
- Cincin baru r35-70 = **ruang event**. Data baru di `WorldLayout.hub`:
  `lampRadius`, `eventStage`, `eventLots` (lahan kosong bertanda, 6 buah), `buildings` (daftar prop + sudut + radius).
- Prop baru di `src/shared/Data/Props.luau`: `EventStage`, `NoticeBoard`, `FestivalStall` (primitif, gaya sama).
  Hanya bangunan dan lahan; **tidak ada sistem event** di milestone ini.
- Posisi prop HUB yang sekarang literal di `src/server/World.luau:524-544` dipindah ke `WorldLayout.hub`.
- Yang ikut bergeser keluar (semua di `WorldLayout`, dijaga tes yang sudah ada):
  parit 40-74 -> 76-116 (ramp ikut), cincin pulau 105 -> 150, grove 155 -> ~215, zona dekor, jalur sarang
  tetap 60-90 stud. `Guardian.GiveUpDistance` diperiksa ulang. Cekungan Realm (z -300) dan gunung (z -520) tetap.
- Cincin pulau dan grove diputar 22,5 derajat (`islands.angleOffsetDeg`), supaya poros utara kosong untuk jalan.

### 2. Tori >= 2x (butir 2)
- `WorldLayout.torii = { scale = 2.2, grandScale = 3.2 }`; `torii()` di `World.luau:646-675` memakai skala itu
  (sekarang `deco.scale` diabaikan). Lebar bersih 6,4 -> ~14 stud.
- Jembatan 8 -> 12 stud. Tori sisi HUB berdiri di tanah HUB, tori sisi pulau di atas pulau (bukan di jembatan),
  supaya tiang tidak melayang. `WorldMath.fixedDecorations` disesuaikan.
- Satu tori agung di jembatan utara (awal jalan peziarah).

### 3. Petak digabung jadi 1 (butir 3)
- Pulau 46 -> **56** stud (cukup untuk petak 4x4 di M22).
- Satu bedeng `Plot` per pulau. Slot tanam = part tipis `Plot_n` di dalam bedeng, tetap membawa atribut yang sama
  (`PlotIndex`, `HerbId`, ...). Jadi `PlotAction`, `GardenActions`, `PlotVisuals`, `TutorialMarkers`, dan bentuk
  data `plots["1"..]` **tidak berubah**; profil lama tetap sah.
- Fungsi murni baru `WorldMath.plotGrid(capacity)` -> ukuran bedeng + offset slot (sel 7 stud). Di M21 kapasitas
  masih 4/6 menurut tier (2x2 / 3x2).
- Slot di luar kapasitas disembunyikan (bukan label "Locked" per petak).
- `onOwnIsland` dan jarak "panen semua" memakai ukuran pulau baru.

### 4. Jalan peziarah utara (kerangka untuk butir 6)
- `WorldLayout.pilgrimRoad`: jembatan utara -> titik-titik jalan memutar sisi timur cekungan Realm -> kaki gunung
  -> jalur gunung. 4 kuil (`shrines`) dengan `minTier` dan jarak naik:

  | Kuil | Kira-kira | Jarak dari HUB | Tier |
  |---|---|---|---|
  | 1 | utara cincin pulau (0, -200) | 200 | 3 |
  | 2 | sisi cekungan Realm (100, -300) | ~316 | 4 |
  | 3 | kaki gunung (0, -415) | 415 | 5 |
  | 4 | tengah jalur gunung | ~500 + naik | 7 |

- Prop `Shrine` di `Data/Props`. Di M21 kuil hanya berdiri (label nama + syarat tier); ritual datang di M22.
- Tes: jarak kuil naik ketat, `minTier` naik, kuil di luar cekungan/pulau/grove, dekor tidak menimpa jalan.

### Berkas M21
`src/shared/Data/WorldLayout.luau`, `src/shared/WorldMath.luau`, `src/shared/Data/Props.luau`,
`src/server/World.luau`, `src/server/Garden.luau` (jarak), `src/client/PlotVisuals.luau` (slot tersembunyi),
`tools/test/run.luau` (bagian WorldLayout :5436-5775, Props :6920), `tools/map_export.luau` (baca data, buang
`expect` literal yang sudah pindah), `tools/studio/*harness*` (literal posisi), `docs/game-prompt.md` §8,
`docs/budgets.md`, `docs/design/m21-hub-petak.md` (draf singkat ditunjukkan dulu).

## M22: upgrade (cabang `m22-upgrade-stasiun`)

### Kerangka bersama
- Data `src/shared/Data/Upgrades.luau`: per stasiun (`garden`, `furnace`, `altar`) daftar level
  `{ cost, minTier, efek }`.
- Murni `src/shared/UpgradeMath.luau`: `check(data, kind)` dan `purchase(data, kind)` (cek + terapkan tanpa yield,
  pola `ShopMath.purchase` di `src/shared/ShopMath.luau:167`). Alasan gagal: `max_level`, `tier_too_low`,
  `not_enough_stones`.
- Profil: `upgrades = { garden = 1, furnace = 1, altar = 1 }` di `PlayerData/Template.luau`.
  `dataVersion` 1 -> 2. Migrasi di `PlayerData/init.luau:71`: pemain tier >= 4 diberi level yang setara kapasitas
  lama (6 tanaman, 2 slot tungku, 2 slot tetas), supaya **tidak ada yang kehilangan slot**. `InventorySanitize`
  menjepit level ke 1..max dan memakai kapasitas maksimum baru sebagai batas kunci.
- RemoteFunction `StationUpgrade(kind)` di `Remotes.luau`; server: `Limiter`, bentuk, data, jarak, lalu
  `UpgradeMath.purchase`, `PlayerData.replicate`. Pola `ClaimAlbum` (`src/server/Album.luau:112`).
- Kapasitas: `GardenMath.plotCapacity`, `FurnaceMath.slotCapacity`, `EggMath.hatchSlots` menerima level, bukan
  lagi tier. Pass `ExtraSlots` tetap bonus rata di atas level (+2 tanaman, +1 slot tungku, +1 slot tetas).
  Angka 6 tertanam dibuang: `ProductMath.validParam` (`slot <= 6`), komentar `Remotes`, `tools/simulate.luau:243`,
  `tools/balance.luau:131`.
- UI: tombol "Upgrade" + biaya + syarat di `GardenUi`, `FurnaceUi`, `HatchUi`, gaya `UiKit.Theme`.

### Petak (butir 4): upgrade di pulau sendiri
| Level | Tanaman | Grid | Tier |
|---|---|---|---|
| 1 | 4 | 2x2 | 1 |
| 2 | 6 | 3x2 | 2 |
| 3 | 9 | 3x3 | 4 |
| 4 | 12 | 4x3 | 5 |
| 5 | 16 | 4x4 | 7 |

Bedeng membesar lewat `WorldMath.plotGrid`. Anggaran part tanaman (8 pulau x 16) dicek ke `docs/budgets.md`.

### Tungku pil (butir 5): upgrade di tungku sendiri
| Level | Efek | Tier |
|---|---|---|
| 1 | 1 slot | 2 |
| 2 | 2 slot | 3 |
| 3 | seduh borongan 3 herbal sejenis per slot (waktu x3, sekali jalan) | 4 |
| 4 | 3 slot | 5 |
| 5 | borongan 5, seduh 20% lebih cepat | 6 |

Tungku tidak menciptakan Qi (pil dibatasi herbal), jadi gunanya: lebih sedikit bolak-balik dan mengimbangi petak
yang membesar. `Brew` mendapat `count` opsional (nil = 1), profil lama tetap sah. Pil Terobosan tidak berubah.

### Altar tetas (butir 6): ritual di kuil jalan utara
| Level | Efek | Kuil | Tier |
|---|---|---|---|
| 1 | 1 slot | - | 1 |
| 2 | 2 slot | 1 | 3 |
| 3 | tetas 15% lebih cepat | 2 | 4 |
| 4 | 3 slot | 3 | 5 |
| 5 | 4 slot, tetas 30% lebih cepat | 4 | 7 |

Server menolak bila pemain tidak di dekat kuil yang benar (`World.isNear`) atau tier kurang. Qi binatang tetap
dibatasi 120% laju tier (`EggMath.capQiPerSecond`), jadi slot lebih banyak tidak menembus pacing.

### Pacing (target tetap)
- Harga Stone dan `minTier` disetel dengan `tools/simulate.luau` (SEEDS=20, pemain yang upgrade secepat mungkin)
  dan `tools/balance.luau`. Syarat lolos: hari per tier dalam toleransi tes yang sudah ada; bila tidak, yang
  diubah harga / `minTier` / jumlah tanaman, **bukan** `Realms.targetDays`.
- Angka simulasi sebelum dan sesudah dilaporkan ke pemilik sebelum commit.

### Berkas M22
Baru: `Data/Upgrades.luau`, `UpgradeMath.luau`, `src/server/Upgrades.luau`. Diubah: `GardenMath`, `FurnaceMath`,
`FurnaceActions`, `EggMath`, `ProductMath`, `InventorySanitize`, `PlayerData/Template.luau`, `PlayerData/init.luau`,
`Remotes.luau`, `server/Garden|Furnace|Hatch|World.luau`, `client/GardenUi|FurnaceUi|HatchUi|PlotVisuals.luau`,
`tools/simulate.luau`, `tools/balance.luau`, `tools/test/run.luau`, `docs/design/m22-upgrade-stasiun.md`,
`docs/design/furnace-pills.md`, `docs/design/nests-eggs.md` (sekalian betulkan "3 slot" yang salah), `Realms.unlocks` teks.

## Verifikasi (tiap milestone)

```sh
stylua --check src tools
selene src
./tools/typecheck.sh
lune run tools/test/run.luau
rojo build -o /tmp/x.rbxl
```

- Tes baru harus bisa merah: mutasi sekali kode yang diuji (mis. `plotGrid`, `UpgradeMath.purchase`, migrasi v2).
- Tes migrasi: profil v1 tier 1, tier 4, tier 4 + pass -> kapasitas sesudah >= sebelum; jalan dua kali = hasil sama.
- M21 Studio MCP (satu pemain): tangkapan layar HUB, tori di samping karakter, bedeng tunggal, jalan + 4 kuil;
  tanam/panen di slot bedeng; playground peta dibangun ulang (`tools/build_playground.sh`).
- M22 Studio MCP: beli tiap upgrade, tolak saat Stone kurang / tier kurang / jauh dari kuil; bedeng membesar;
  harness 2 pemain di `tools/studio`.
- Audit oleh subagen baru (hanya lokasi kode + lingkup), temuan diverifikasi sebelum diperbaiki.
- Tidak tercakup dan akan ditulis apa adanya: DataStore nyata (migrasi v2 hanya terbukti di Lune/Studio),
  sentuh, gamepad, ponsel, server 8 pemain.
