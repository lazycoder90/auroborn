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

return UiScaleMath
