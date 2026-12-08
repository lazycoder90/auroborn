--!strict
-- Skala UI menurut ukuran layar (M13): antarmuka dirancang untuk ±900x620 piksel. Layar lebih kecil (ponsel) diperkecil agar
-- panel dan baris tombol muat; layar besar diperbesar sampai MaxScale (M24) agar HUD tidak mengecil di monitor lebar.
-- Juga menyimpan angka tata letak HUD bersama (M24) supaya modul HUD tidak saling mengikat lewat angka tulis tangan.
-- Murni, teruji di Lune.

local UiScaleMath = {}

UiScaleMath.DesignWidth = 900
UiScaleMath.DesignHeight = 620
UiScaleMath.MinScale = 0.5
UiScaleMath.MaxScale = 1.4
UiScaleMath.UpscaleWidth = 1100
UiScaleMath.UpscaleHeight = 760

function UiScaleMath.scaleFor(width: number, height: number): number
	if width ~= width or height ~= height or width <= 0 or height <= 0 then
		return 1
	end
	local scale = math.min(width / UiScaleMath.DesignWidth, height / UiScaleMath.DesignHeight)
	if scale <= 1 then
		return math.max(scale, UiScaleMath.MinScale)
	end
	-- Membesar memakai ukuran acuan yang lebih lapang, supaya panel tertinggi (560) + inset bilah atas tetap
	-- muat di monitor sedang (1366x768 tetap ~1; audit M24).
	local up = math.min(width / UiScaleMath.UpscaleWidth, height / UiScaleMath.UpscaleHeight)
	return math.clamp(up, 1, UiScaleMath.MaxScale)
end

UiScaleMath.MenuButtonSize = 60
UiScaleMath.MenuGap = 8
UiScaleMath.MenuMargin = 24
UiScaleMath.MenuMinFit = 0.55
UiScaleMath.MenuColumns = 2 -- kisi menu kanan (M24): dua kolom, tinggi separuh kolom tunggal

function UiScaleMath.menuRows(count: number): number
	return math.max(0, math.ceil(count / UiScaleMath.MenuColumns))
end

-- Tinggi isi kisi menu (satuan desain) untuk `count` tombol.
function UiScaleMath.menuHeight(count: number): number
	local rows = UiScaleMath.menuRows(count)
	if rows == 0 then
		return 0
	end
	return rows * UiScaleMath.MenuButtonSize + (rows - 1) * UiScaleMath.MenuGap
end

function UiScaleMath.menuWidth(): number
	return UiScaleMath.MenuColumns * UiScaleMath.MenuButtonSize
		+ (UiScaleMath.MenuColumns - 1) * UiScaleMath.MenuGap
end

-- Skala tambahan kolom menu agar semua tombol muat di layar pendek (tinggi dalam ruang UI, setelah skala responsif).
function UiScaleMath.menuFit(availableHeight: number, count: number): number
	if availableHeight ~= availableHeight or count <= 0 or availableHeight <= 0 then
		return 1
	end
	local content = UiScaleMath.menuHeight(count)
	return math.clamp(
		(availableHeight - UiScaleMath.MenuMargin) / content,
		UiScaleMath.MenuMinFit,
		1
	)
end

-- Tata letak HUD (M24), satuan desain. Atas tengah: kartu kultivasi, chip mata uang di kanannya, pelacak lalu
-- toast di bawahnya (kiri atas = jendela chat Roblox, kanan atas = daftar pemain: keduanya menutupi PlayerGui).
-- Bawah tengah, dari bawah ke atas: hotbar, baris aksi (Meditate/Harvest/Fly), teks melayang. Baris aksi di
-- tengah supaya tidak menabrak thumbstick (kiri bawah) dan tombol lompat (kanan bawah) di layar sentuh.
UiScaleMath.Hud = {
	margin = 12,
	gap = 8,
	cardWidth = 300,
	cardHeight = 96,
	chipWidth = 190,
	chipHeight = 34,
	trackerHeight = 58,
	slot = 46,
	slotGap = 4,
	bottom = 16,
	actionHeight = 48,
	toastWidth = 420,
	toastHeight = 90,
	bannerHeight = 50,
}

function UiScaleMath.hotbarWidth(slots: number): number
	local H = UiScaleMath.Hud
	return slots * H.slot + math.max(0, slots - 1) * H.slotGap
end

-- Y pelacak (tutorial/misi) di bawah kartu kultivasi.
function UiScaleMath.trackerY(): number
	local H = UiScaleMath.Hud
	return H.margin + H.cardHeight + H.gap
end

-- Y banner fenomena (tepat di bawah pelacak). Banner menetap bermenit-menit, jadi ia yang dekat kartu;
-- toast yang sekilas boleh lebih ke tengah (uji Studio M24: banner di bawah toast menutupi karakter).
function UiScaleMath.bannerY(): number
	local H = UiScaleMath.Hud
	return UiScaleMath.trackerY() + H.trackerHeight + H.gap
end

-- Y antrean toast, di bawah banner.
function UiScaleMath.toastY(): number
	local H = UiScaleMath.Hud
	return UiScaleMath.bannerY() + H.bannerHeight + H.gap
end

-- X chip mata uang relatif tengah layar (tepat di kanan kartu kultivasi).
function UiScaleMath.chipX(): number
	local H = UiScaleMath.Hud
	return H.cardWidth / 2 + H.gap
end

-- Jarak tepi bawah baris aksi dari bawah layar (di atas hotbar).
function UiScaleMath.actionRowBottom(): number
	local H = UiScaleMath.Hud
	return H.bottom + H.slot + H.gap
end

-- Jarak awal teks melayang (+Qi) dari bawah layar (di atas baris aksi).
function UiScaleMath.floatBottom(): number
	local H = UiScaleMath.Hud
	return UiScaleMath.actionRowBottom() + H.actionHeight + H.gap
end

return UiScaleMath
