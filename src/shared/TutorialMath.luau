--!strict
-- Alur 5 menit pertama (M7): tanam -> panen -> makan -> level 10 -> terobosan. Langkah 6 = selesai.

local Config = require(script.Parent.Config)
local Herbs = require(script.Parent.Data.Herbs)
local Sizes = require(script.Parent.Data.Sizes)

local TutorialMath = {}

TutorialMath.DONE = 6
TutorialMath.Steps = {
	{ event = "plant", text = "Plant your seed: press E on a plot." },
	{ event = "harvest", text = "Wait for it to grow, then press E to harvest." },
	{ event = "eat", text = "Open your Bag (B) and Eat the herb for Qi." },
	{ event = "ready", text = "Keep eating herbs until your Qi bar is full (level 10)." },
	{
		event = "breakthrough",
		text = "Use the Breakthrough Pill in your hotbar (bottom) to become a Qi Gatherer!",
	},
} :: { { event: string, text: string } }

-- Sasaran penanda dunia/UI per langkah (M15, TutorialMarkers): "plot" (petak), "bag" (tombol Bag),
-- "breakthrough" (slot Pil Terobosan di hotbar, M16); nil bila selesai atau langkah tak dikenal.
TutorialMath.Targets = { "plot", "plot", "bag", "bag", "breakthrough" } :: { string }

function TutorialMath.targetKind(step: number): string?
	if type(step) ~= "number" or step ~= step or step ~= math.floor(step) then
		return nil
	end
	return TutorialMath.Targets[step]
end

-- Langkah berikutnya setelah `event` (hanya bila itu kejadian yang ditunggu).
function TutorialMath.advance(step: number, event: string): number
	local current = TutorialMath.Steps[step]
	if current and current.event == event then
		return step + 1
	end
	return step
end

-- Menyesuaikan langkah dengan keadaan nyata (profil lama, makan banyak sekaligus, dsb.).
function TutorialMath.sync(step: number, tier: number, ready: boolean): number
	if step >= TutorialMath.DONE then
		return TutorialMath.DONE
	end
	if tier >= 2 then
		return TutorialMath.DONE
	end
	if ready and step < 5 then
		return 5
	end
	return step
end

-- Pengali kecepatan agar tanaman pertama matang dalam TutorialGrowSeconds. 1 bila bukan tanam pertama.
function TutorialMath.growSpeed(step: number, herbId: string, sizeId: number): number
	-- Hanya bibit pemula (moonleaf): membeli bibit mahal saat langkah 1 tidak boleh matang 10 dtk.
	if step ~= 1 or herbId ~= Config.ReliefSeedHerbId then
		return 1
	end
	local natural = Herbs.get(herbId).growSeconds * Sizes.get(sizeId).timeMult
	return math.max(1, natural / Config.TutorialGrowSeconds)
end

return TutorialMath
