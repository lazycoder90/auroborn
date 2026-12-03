# Ide Asli: Game Kultivasi Roblox (Auroborn)

> **Diperbarui 2026-12-03:** model 3D kini dari Blender (skrip Python, studkit dari plugin `roblox-skills`), bukan Blockbench; lihat `CLAUDE.md` bagian Assets. Teks di bawah adalah sejarah.

Ringkasan ide yang disetujui di awal proyek. Rincian lengkap, tahap, dan keputusan: [`rencana-induk.md`](rencana-induk.md).

## Konsep
Game Roblox untuk server **8 pemain** (7 pemain + 1 admin "Elder"). Tema **kultivasi**. Dua pola dari game acuan dipakai polanya saja (bukan disalin), dijadikan dua sumber Qi:
- **Pola tanam**: bibit berkelangkaan, ukuran acak, mutasi dari kondisi yang berganti.
- **Pola curi**: rebut telur dari penjaga, reset sarang 5 menit, latihan lari, tetas, pendapatan pasif.

## Kriteria yang mengikat
1. Simpel.
2. Banyak titik percepat dengan Robux (waktu dan gaya, **tidak pernah tingkat**).
3. Event baru tiap 2 minggu.
4. Naik tingkat butuh main rutin.
5. Pemain baru langsung ketagihan.
6. Semua aset dibuat sendiri (kode + Blockbench).

## Loop inti
```
Kebun herbal ──► tungku ──► pil Qi (lonjakan)      ─┐
                                                    ├─► level 1–10 ─► terobosan ─► tingkat baru + aura baru
Curi telur ──► tetas ──► binatang roh ──► Qi/detik ─┘
```
Mata uang: **Qi** (pengalaman) dan **Spirit Stone** (belanja).

## Progresi
8 tingkat × 10 level: Mortal, Qi Gathering, Foundation, Golden Core, Nascent Soul, Spirit Transformation, Tribulation, Immortal. Tiap tingkat punya **aura** sendiri (daya tarik utama) dan membuka fitur baru. Terobosan: butuh Pil Terobosan, bisa gagal, adegan petir terlihat se-server. Target: pemain gratis rutin masuk Immortal ±6–7 minggu; Robux berat ±10–14 hari (percepatan dibatasi ±3–4x).

## Pilar sistem
Kebun & toko bibit · fenomena langit & mutasi · tungku & pil · sarang, penjaga, tetas · lintasan latihan · Urat Roh (titik meditasi berpindah) · rutin (Qi offline, login beruntun, misi, album, season pass) · pemain baru (5 menit pertama terarah, bonus, berkah senior) · panel Elder (admin tidak ikut bersaing).

## Cultivation King bulanan
Qi terbanyak **dalam bulan itu** (lintas server, reset tiap tanggal 1 UTC). Patung emas avatar di hub, papan 10 besar, gelar + aura mahkota, lencana "Former King", Hall of Kings, upacara pergantian, konfirmasi admin.

## Live-ops
Secret Realm tiap 2 minggu, tingkat baru tiap 2–3 bulan, lalu bertahap: tukar-menukar, sekte, turnamen, kesengsaraan langit bersama.

## Gaya & aset
Low-poly kotak, palet terbatas, efek cahaya sebagai daya tarik. Model di Blockbench, tekstur di Krita, efek dari kode/data, suara sintetis/rekaman sendiri.

## Nama
Belum final. Kandidat: "King Cultivate" (usulan pemilik), "Cultivation King", "King of Cultivation". Disimpan di satu tempat (`shared/Config.GameName`).
