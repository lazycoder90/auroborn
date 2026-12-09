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

-- Tata letak HUD, satuan desain (M24; disusun ulang setelah review pemilik 2026-12-09: tengah layar hanya notifikasi).
-- Kiri: kolom status (kartu kultivasi, chip mata uang, pelacak, banner fenomena) mulai di `leftTopScale` tinggi
-- layar, yaitu di bawah jendela chat Roblox (kiri atas) dan di atas thumbstick sentuh (kiri bawah).
-- Kanan: kisi menu di tengah kanan, tumpukan aksi (Harvest/Meditate/Fly) di kanan bawah; di layar sentuh tumpukan
-- digeser ke kiri tombol lompat. Tengah: antrean toast (atas) dan teks melayang di atas hotbar (bawah).
UiScaleMath.Hud = {
	margin = 12,
	gap = 8,
	cardWidth = 300,
	cardHeight = 96,
	chipWidth = 190,
	chipHeight = 34,
	chipBlockHeight = 56, -- chip + baris petunjuk bibit di bawahnya
	trackerHeight = 58,
	slot = 46,
	slotGap = 4,
	bottom = 16,
	actionHeight = 48,
	actionSlots = 3, -- Harvest all, Meditate, Fly: ruang yang dicadangkan di bawah kisi menu
	toastWidth = 420,
	toastHeight = 90,
	bannerHeight = 64,
	leftTopScale = 0.32,
	touchJumpReserve = 180, -- PIKSEL LAYAR (bukan satuan desain): lebar area tombol lompat Roblox di kanan bawah
}

function UiScaleMath.hotbarWidth(slots: number): number
	local H = UiScaleMath.Hud
	return slots * H.slot + math.max(0, slots - 1) * H.slotGap
end

-- Urutan kolom kiri dari atas. Offset Y tiap bagian relatif terhadap garis `leftTopScale`.
UiScaleMath.LeftOrder = { "card", "chip", "tracker", "banner" }

local function leftHeight(slot: string): number
	local H = UiScaleMath.Hud
	if slot == "card" then
		return H.cardHeight
	elseif slot == "chip" then
		return H.chipBlockHeight
	elseif slot == "tracker" then
		return H.trackerHeight
	elseif slot == "banner" then
		return H.bannerHeight
	end
	error(`[UiScaleMath] bagian kolom kiri '{slot}' tidak dikenal`)
end
UiScaleMath.leftHeight = leftHeight

function UiScaleMath.leftY(slot: string): number
	local y = 0
	for _, name in UiScaleMath.LeftOrder do
		if name == slot then
			return y
		end
		y += leftHeight(name) + UiScaleMath.Hud.gap
	end
	error(`[UiScaleMath] bagian kolom kiri '{slot}' tidak dikenal`)
end

-- Y antrean toast: atas tengah, satu-satunya penghuni tetap di tengah layar.
function UiScaleMath.toastY(): number
	return UiScaleMath.Hud.margin
end

-- Tinggi tumpukan aksi vertikal untuk `count` tombol.
function UiScaleMath.actionStackHeight(count: number): number
	local H = UiScaleMath.Hud
	if count <= 0 then
		return 0
	end
	return count * H.actionHeight + (count - 1) * H.gap
end

-- Jarak tepi kanan tumpukan aksi dari kanan layar (satuan desain). Di layar sentuh memberi ruang tombol lompat,
-- yang ukurannya piksel layar: dibagi skala UI supaya ruangnya tidak ikut mengecil (audit).
function UiScaleMath.actionRight(touch: boolean, scale: number): number
	local H = UiScaleMath.Hud
	if not touch then
		return H.margin
	end
	local s = if scale == scale and scale > 0 then scale else 1
	return H.margin + H.touchJumpReserve / s
end

-- Jarak tepi bawah tumpukan aksi dari bawah layar. Di layar sentuh tumpukan bergeser ke kiri dan bisa berada di
-- atas hotbar, jadi dinaikkan melewatinya (audit: menabrak slot hotbar terakhir di tablet/potret).
function UiScaleMath.actionBottom(touch: boolean): number
	local H = UiScaleMath.Hud
	return if touch then H.bottom + H.slot + H.gap else H.bottom
end

-- Tinggi yang boleh dipakai kisi menu (terpusat vertikal) supaya tidak menabrak tumpukan aksi di bawahnya.
function UiScaleMath.menuAvailable(height: number): number
	local H = UiScaleMath.Hud
	return height - 2 * (H.bottom + UiScaleMath.actionStackHeight(H.actionSlots) + H.gap)
end

-- Jarak awal teks melayang (+Qi) dari bawah layar (di atas hotbar).
function UiScaleMath.floatBottom(): number
	local H = UiScaleMath.Hud
	return H.bottom + H.slot + H.gap
end

return UiScaleMath
