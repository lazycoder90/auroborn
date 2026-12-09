# Gaya visual Auroborn (disetujui pemilik 2026-12-03; perubahan berikutnya ditandai `[proposal]`)

Dibaca oleh skill `stud-style`/`stud-modeling` (plugin roblox-skills) dan oleh studkit (`tools/count.py --style`).
Sumber angka: `src/shared/Data/WorldTheme.luau` (Palette), `Data/Props.luau` (POST/IRON/GOLD/EMBER), `Data/Beasts.luau`
(visual Spirit Chicken), `Data/Auras.luau` (warna cahaya tiap tingkat). Mengubah tabel di sini tidak mengubah game:
primitif di game masih memakai tabel Luau; model Blender memakai tabel ini. Keduanya harus disamakan saat model
menggantikan primitif (M17).

## Aturan gaya `[confirmed]`
- Dunia "Lembah Sekte": kayu hangat, batu abu kehijauan, aksen emas dan merah torii; langit dan aura yang berwarna, bukan
  bangunan. Model harus tenang supaya aura tingkat (biru -> emas -> biru muda -> merah muda -> ungu -> emas putih) tetap paling mencolok.
- Model gaya stud (lihat skill `stud-style`): blok bevel 0.08-0.2 stud, stud datar hanya di muka atas utama, 3-5 warna,
  Neon hanya pada pemancar (bara tungku, mata binatang roh, kristal Realm).
- Skala: 1 unit Blender = 1 stud; pemain R15 tinggi 5 stud. Kios 12 stud lebar, altar 8,4 stud, binatang dewasa 2-4 stud
  (pendamping diskalakan 0,45, penjaga 1,6 oleh `Beasts.CompanionScale/GuardianScale`).
- Depan model = -Z Roblox (= -Y Blender); pivot di tengah dasar.
- Arsitektur Tiongkok (keputusan pemilik 2026-12-09): atap genteng (`ClayRoofTiles`) dengan tepi miring ke atas dan
  ujung sudut terangkat, bubungan emas; tiang merah di atas alas batu; gerbang = pailou 4 tiang 3 atap (bukan torii);
  jembatan batu lengkung dengan langkan bertiang kepala bulat. Tidak ada atap kotak datar atau atap kain.

## Palet
Nama hanya `[A-Za-z0-9_]`. Kolom `neon` ya/tidak.

| nama | hex | material | neon | asal |
|---|---|---|---|---|
| hub_floor | #DAD4C6 | Slate | tidak | WorldTheme.Palette.hub |
| island_rim | #C4BEAE | Slate | tidak | Palette.islandRim |
| soil | #745036 | Ground | tidak | Palette.plotSoil |
| bridge_stone | #CCC6BA | Marble | tidak | Palette.bridge |
| balustrade | #E4DED2 | Marble | tidak | Palette.bridgeRail |
| wood_sign | #443024 | Wood | tidak | Palette.signWood |
| post | #3C281E | Wood | tidak | Props POST |
| stone_altar | #9C9890 | Slate | tidak | Palette.altarStone |
| stone_furnace | #807A72 | Slate | tidak | Palette.furnaceStone |
| stone_chimney | #66605A | Slate | tidak | Palette.furnaceChimney |
| rock | #84807A | Slate | tidak | Palette.rock |
| marble | #E4DED2 | Marble | tidak | Palette.kingPedestal |
| gold | #EBB93C | Metal | tidak | Props GOLD |
| finial | #FFD678 | Metal | tidak | Palette.finial |
| iron | #3A383E | Metal | tidak | Props IRON |
| torii_red | #A43428 | Wood | tidak | Palette.torii |
| pavilion_post | #783024 | Wood | tidak | Palette.pavilionPost |
| pavilion_roof | #3A5C4A | ClayRoofTiles | tidak | Palette.pavilionRoof |
| banner | #D6B248 | Fabric | tidak | Palette.banner |
| tree_trunk | #68482E | Wood | tidak | Palette.treeTrunk |
| canopy | #468E48 | Grass | tidak | Palette.treeCanopy |
| ember | #FF6E28 | Neon | ya | Props EMBER (bara tungku) |
| crystal | #96D2FF | Neon | ya | Auras Nascent Soul (kristal Realm) |
| altar_gem | #96DCFF | Neon | ya | Props.Altar AltarGem/RuneRing {150,220,255} |
| beast_body | #F5EBC8 | SmoothPlastic | tidak | Beasts spirit_chicken.visual.body |
| beast_accent | #E6503C | SmoothPlastic | tidak | spirit_chicken.visual.accent |
| beast_dark | #87816E | SmoothPlastic | tidak | body digelapkan 45% (BeastRig "dark") |
| beast_eye | #281E1E | Neon | ya | spirit_chicken.visual.eye (BeastRig: mata Neon) |

Warna aura per tingkat (referensi, bukan untuk model; dari `Data/Auras.luau` `light.color`): Qi Gathering #D2EBFF,
Foundation #50AAFF, Golden Core #FFC846, Nascent Soul #AAD7FF, Spirit Transformation #FFBEE1, Tribulation #A55FFF,
Immortal #FFEBAA.

## Sendi binatang (peta ke rig)
Rig primitif `BeastRig`/`BeastRigMath` menggerakkan part menurut `role` di `Beasts.visual.parts`: `head` (angguk),
`wing` (kepak), `leg` (ayun, `phase` 0/0,5), `tail` (goyang). Nama sendi studkit (`blocky-creature`) dipetakan:
`head` -> role head; `wing_l`/`wing_r` -> role wing; `leg_fl`/`leg_fr`/`leg_bl`/`leg_br` -> role leg (phase 0, 0,5,
0,5, 0); `tail` -> role tail; `body`, `ear_*` -> tanpa role (ikut akar). Model binatang contoh
(`assets/blender/models/spirit_chicken.py`) adalah SATU model statis untuk pameran/ikon; agar dianimasikan rig,
bangun tiap sendi sebagai model sendiri (`spirit_chicken_head.py`, dst.) dengan pangkal sendi di (0,0,0) `[confirmed]`.
