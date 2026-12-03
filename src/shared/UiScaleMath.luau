--!strict
-- Skala UI menurut ukuran layar (M13): antarmuka dirancang untuk ±900x620 piksel. Layar lebih kecil (ponsel) diperkecil agar
-- panel dan baris tombol muat; layar besar tidak diperbesar. Murni, teruji di Lune.

local UiScaleMath = {}

UiScaleMath.DesignWidth = 900
UiScaleMath.DesignHeight = 620
UiScaleMath.MinScale = 0.5

function UiScaleMath.scaleFor(width: number, height: number): number
	if width ~= width or height ~= height or width <= 0 or height <= 0 then
		return 1
	end
	local scale = math.min(width / UiScaleMath.DesignWidth, height / UiScaleMath.DesignHeight)
	return math.clamp(scale, UiScaleMath.MinScale, 1)
end

UiScaleMath.MenuButtonSize = 60
UiScaleMath.MenuGap = 8
UiScaleMath.MenuMargin = 24
UiScaleMath.MenuMinFit = 0.55

-- Skala tambahan kolom menu agar semua tombol muat di layar pendek (tinggi dalam ruang UI, setelah skala responsif).
function UiScaleMath.menuFit(availableHeight: number, count: number): number
	if availableHeight ~= availableHeight or count <= 0 or availableHeight <= 0 then
		return 1
	end
	local content = count * UiScaleMath.MenuButtonSize + (count - 1) * UiScaleMath.MenuGap
	return math.clamp(
		(availableHeight - UiScaleMath.MenuMargin) / content,
		UiScaleMath.MenuMinFit,
		1
	)
end

return UiScaleMath
