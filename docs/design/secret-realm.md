# Secret Realm (M12): ringkasan desain

**Status** (diperbarui 2026-11-29): kode selesai, diuji di Studio (1 pemain) dan diaudit independen (temuan diperbaiki, lihat bawah): jadwal, gerbang, zona dibangun dari data, panen simpul + jeda, simpul pusat dijaga, tertangkap penjaga, tukar token, equip kosmetik hadiah, panel G.
**Belum terbukti**: 2+ pemain di zona, perangkat/ponsel, DataStore nyata (token tersimpan di profil), keseimbangan token vs waktu bermain nyata, seni/suara (zona memakai bagian polos).
Keputusan pemilik: zona sementara + penjaga + token; hadiah = 1 warna aura + 1 gelar permanen; jadwal otomatis tiap 14 hari UTC.

## Jadwal
`SecretRealmMath.current(now)`: jendela nomor `floor((now - Epoch) / 14 hari) + 1`, realm = `List[(no-1) % #List + 1]`. Epoch 2026-11-30 00:00 UTC (Senin). Deterministik, sama di semua
server, tanpa DataStore. Masa tenggang klaim 3 hari setelah realm berakhir. Server memeriksa pergantian tiap 30 dtk (bangun ulang zona, pemain di zona dikembalikan ke hub).

## Isi realm pertama: Frozen Lotus Hollow (`Data/SecretRealms/frozen_lotus_hollow.luau`)
- Masuk mulai tingkat 2 lewat gerbang di hub (utara, di sela dua jembatan); portal kembali di tepi zona. Zona = pulau radius 54 stud di (0,0,-300), dibangun kode dari data.
- Simpul: 5 Rime Blossom (1 token, 40 dtk), 3 Ice Orchid (2 token, 90 dtk), Heart Lotus di pusat (6 token, 10 menit, herbal dewgrass ukuran Large bermutasi prismatic; sengaja murah sebagai pil). Jeda per pemain per simpul.
- Frost Warden menjaga pusat: jarak pandang 1,6x radius patroli, bereaksi 1,2 dtk setelah melihat pemain, kejar 14 (lari pemain 16), menangkap = pingsan 3 dtk + kembali ke titik masuk.
- Batas 60 token/hari/pemain. Hadiah: Frostlotus Glow (aura, 60 token), Frostlotus Wanderer (gelar, 100 token). Total simpul biasa 11 token per putaran, jadi aura ±1 hari, gelar ±2 hari bermain.
- Herbal dari simpul hanya diberikan selagi token masih diberikan (batas harian 60 token juga membatasi herbal dan Stone; tes menjaga Qi pil herbal maks per hari <= 1 jam laju target tingkat masuk). Saat pemain mulai mengumpulkan di jendela berikutnya, token lama **otomatis ditukar** dengan hadiah terjangkau (termurah dulu) sebelum direset; hadiah yang sudah dimiliki permanen (disimpan di `monetization.cosmetics.owned`, dipakai lewat Store P).

## Realm kedua: Ember Caldera (M15)
Bukti bahwa realm baru = berkas data: `Data/SecretRealms/ember_caldera.luau` + satu baris di `init.luau` + 2 kosmetik di `Data/Cosmetics` (aura Emberheart, gelar Caldera Walker); kode hanya digeneralisasi sedikit (material zona dari `theme.material`, parameter penjaga per realm `chaseSpeed/reactionSeconds/aggroFactor`, nama penjaga di pesan tertangkap). Perbedaan: tingkat minimal 3, lembah lava (Basalt), 6 Cinder Bloom + 3 Magma Orchid, Heart of the Caldera (herbal dewgrass crimson), **Magma Warden** mengejar 15,5 stud/dtk (lebih cepat dari Frost Warden 14, tetap di bawah lari 16) tetapi bereaksi lebih lambat (1,8 dtk vs 1,2). Jendela bergilir: nomor ganjil Frozen Lotus Hollow, genap Ember Caldera (14 hari tiap jendela). Terbukti di Studio (`/realm 15`): gerbang, zona Basalt, panen, pusat 6 token, "Magma Warden caught you!".

## Menambah realm baru
Salin berkas data (id baru, tata letak, simpul, hadiah), tambahkan kosmetiknya ke `Data/Cosmetics` (tanpa `productKey`), lalu tambahkan ke `SecretRealms.List`. Tes `Secret Realm` memvalidasi hadiah dan simpul.

## Kontrak
Remote `RealmAction("exchange", rewardId)` dan `GetRealm()`; hasil lewat `ActionResult` (`realm_gather`, `realm_enter`, `realm_caught`, `realm_exchange`). Server memvalidasi: laju, bentuk, data, tingkat, jarak, jeda per simpul, batas harian, jendela masih sah.
Debug (Studio saja): `/realm <hari>` menggeser jam jadwal, `/realmtokens <n>`.

## Bug yang ditemukan karena uji
- `InventorySanitize.repair` menghapus field baru profil (dua kali: M12.1 `routine`, dan dijaga sejak awal untuk `realm`); tes memeriksa field dipertahankan.
- Penjaga awal terlalu cepat dan tanpa jeda reaksi sehingga simpul pusat mustahil dipanen; disetel (lihat atas) dan dibuktikan di Studio (panen pusat berhasil, 6 token + frost_lotus prismatic).

## Diperbaiki setelah audit independen
- Simpul realm memberi herbal tanpa batas (jalur Qi pil di luar pacing: heart frost_lotus ±24 ribu Qi/jam): herbal kini ikut batas token harian, herbal heart diganti dewgrass prismatic, dan tes agregat menjaganya (terbukti merah bila heart kembali frost_lotus).
- Masa tenggang klaim tidak berguna karena poin/token direset di aktivitas pertama periode baru: kini diganti **klaim/tukar otomatis saat pergantian** (`SeasonMath.rollover`, `SecretRealmMath.rollover`).
- Gerbang dan portal kembali kini memeriksa jarak di server; `windowNo`/`seasonNo` hasil sanitasi dijepit ke nomor jendela yang mungkin; `seenSince` penjaga direset saat pingsan; `LastGatheredBy` (bocor UserId) dihapus; panel tidak macet bila `InvokeServer` gagal; HatchUi menampilkan Qi/detik yang sudah dibatasi.

## Tidak dikerjakan / catatan
- Binatang/telur realm, seni khusus, suara; tampilan visual zona masih polos.
- Tidak ada pembatas jumlah pemain per zona (8 pemain max server); simpul tidak terkunci per pemain di dunia (semua melihat simpul siap; jeda diperiksa server per pemain).
- `tools/release_check.luau` belum memeriksa realm; pastikan epoch dan daftar realm sebelum rilis.

**Catatan penambahan konten (audit M15)**: jendela dipetakan `(no-1) % jumlah daftar + 1`. Menambah entri ke daftar saat sudah ada pemain mengubah isi jendela yang sedang berjalan (dan hadiah klaim musim berjalan). Tambahkan hanya sebelum epoch rilis atau saat pergantian jendela, dan jangan mengubah urutan entri yang ada.
