--!strict
-- Baris upgrade stasiun (M22) untuk panel tungku dan altar (kebun lewat prompt U di PlotVisuals): level sekarang, level berikutnya (efek, biaya, syarat tier)
-- dan tombol beli. Hanya tampilan: pembelian divalidasi server (StationUpgrade -> server/Upgrades).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Data = Shared:WaitForChild("Data")
local NumberFormat = require(Shared:WaitForChild("Util"):WaitForChild("NumberFormat"))
local Realms = require(Data:WaitForChild("Realms"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local UpgradeMath = require(Shared:WaitForChild("UpgradeMath"))
local WorldLayout = require(Data:WaitForChild("WorldLayout"))
local Upgrades = require(Data:WaitForChild("Upgrades"))
local Toast = require(script.Parent.Toast)
local UiKit = require(script.Parent.UiKit)

local Theme = UiKit.Theme
local button, label, row, sectionHeader = UiKit.button, UiKit.label, UiKit.row, UiKit.sectionHeader
local TEXT, MUTED = UiKit.TEXT, UiKit.MUTED

local UpgradeRows = {}

UpgradeRows.REASONS = {
	max_level = "Already at the highest level.",
	tier_too_low = "Your cultivation tier is too low for this upgrade.",
	not_enough_stones = "Not enough Spirit Stones.",
	wrong_shrine = "Perform the ritual at the shrine this upgrade needs.",
	too_far = "Stand closer first.",
	rate = "Slow down a moment.",
	bad_request = "Could not upgrade.",
	no_data = "Data is still loading.",
} :: { [string]: string }

-- Nama kuil menurut id (WorldLayout.pilgrimRoad.shrines).
function UpgradeRows.shrineName(id: number): string
	for _, shrine in WorldLayout.pilgrimRoad.shrines do
		if shrine.id == id then
			return shrine.name
		end
	end
	return `Shrine {id}`
end

-- Mengirim permintaan upgrade dan menampilkan hasilnya. `after` dipanggil setelah selesai (berhasil atau tidak).
function UpgradeRows.request(kind: string, after: (() -> ())?)
	task.spawn(function()
		local ok, result = pcall(function()
			return Remotes.func("StationUpgrade"):InvokeServer(kind)
		end)
		if ok and type(result) == "table" then
			if result.ok then
				Toast.show(`{Upgrades.get(kind).name} upgraded to level {result.level}!`, "good")
			else
				Toast.show(UpgradeRows.REASONS[result.reason] or "Could not upgrade.", "bad")
			end
		else
			Toast.show("Could not upgrade.", "bad")
		end
		if after then
			after()
		end
	end)
end

-- Satu bagian "Upgrade" di akhir daftar. `data` = snapshot pemain (GardenState.data). Mengembalikan urutan berikutnya.
-- kind "altar": tanpa tombol (ritual dilakukan di kuil); hanya menunjukkan kuil tujuan.
function UpgradeRows.add(
	list: ScrollingFrame,
	data: UpgradeMath.Data,
	kind: string,
	order: number,
	shrineName: ((number) -> string)?
): number
	local station = Upgrades.get(kind)
	local level = UpgradeMath.level(data, kind)
	sectionHeader(list, `Upgrade: {station.name}`, order)
	order += 1
	local r = row(list, order, Theme.gold)
	label(
		r,
		`Level {level}/{Upgrades.MaxLevel}: {UpgradeMath.effectText(kind, level)}`,
		UDim2.fromOffset(16, 4),
		UDim2.new(1, -130, 0, 20),
		14,
		TEXT,
		true
	)
	local nextIndex, nextLevel = UpgradeMath.nextLevel(data, kind)
	if nextIndex == nil or nextLevel == nil then
		label(
			r,
			"Maximum level reached.",
			UDim2.fromOffset(16, 24),
			UDim2.new(1, -130, 0, 18),
			12,
			MUTED,
			false
		)
		return order + 1
	end
	local tierOk = data.tier >= nextLevel.minTier
	local needs = if tierOk then "" else `, needs {Realms.getTier(nextLevel.minTier).name}`
	local where = if nextLevel.shrine and shrineName
		then ` Ritual at the {shrineName(nextLevel.shrine)}.`
		else ""
	label(
		r,
		`Next: {UpgradeMath.effectText(kind, nextIndex)} for {NumberFormat.compact(nextLevel.cost)} Stones{needs}.{where}`,
		UDim2.fromOffset(16, 24),
		UDim2.new(1, -130, 0, 18),
		12,
		MUTED,
		false
	)
	if nextLevel.shrine == nil then
		local affordable = tierOk and data.spiritStones >= nextLevel.cost
		button(
			r,
			`Upgrade ({NumberFormat.compact(nextLevel.cost)})`,
			UDim2.new(1, -112, 0.5, -14),
			UDim2.fromOffset(100, 28),
			Theme.success,
			affordable,
			function()
				UpgradeRows.request(kind, nil)
			end
		)
	end
	return order + 1
end

return UpgradeRows
