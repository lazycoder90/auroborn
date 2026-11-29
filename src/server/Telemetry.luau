--!strict
-- Telemetri minimal untuk rilis terbatas (M11): corong pemain baru (langkah tutorial) dan kejadian terobosan, lewat AnalyticsService.
-- Semua panggilan dibungkus pcall: kegagalan/penolakan layanan tidak pernah memengaruhi permainan. Tidak mengirim data pribadi:
-- hanya nomor langkah, tingkat, dan hasil. Di Studio tidak ada yang benar-benar terkirim.

local AnalyticsService = game:GetService("AnalyticsService")
local HttpService = game:GetService("HttpService")

local Telemetry = {}

local FUNNEL_NAME = "NewPlayer"
local STEP_NAMES = { "Plant", "Harvest", "Eat", "FillQi", "Breakthrough", "Done" }

local funnelSession: { [Player]: string } = setmetatable({}, { __mode = "k" }) :: any

-- Langkah tutorial `step` (1-6; 6 = selesai) tercapai.
function Telemetry.tutorialStep(player: Player, step: number)
	local id = funnelSession[player]
	if id == nil then
		id = HttpService:GenerateGUID(false)
		funnelSession[player] = id
	end
	local name = STEP_NAMES[step] or `Step{step}`
	pcall(function()
		AnalyticsService:LogFunnelStepEvent(player, FUNNEL_NAME, id, step, name)
	end)
end

-- Hasil terobosan: tingkat asal dan apakah berhasil.
function Telemetry.breakthrough(player: Player, tierFrom: number, success: boolean)
	pcall(function()
		AnalyticsService:LogCustomEvent(player, "Breakthrough", 1, {
			[Enum.AnalyticsCustomFieldKeys.CustomField01.Name] = `tier{tierFrom}`,
			[Enum.AnalyticsCustomFieldKeys.CustomField02.Name] = if success
				then "success"
				else "fail",
		})
	end)
end

return Telemetry
