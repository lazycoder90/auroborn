--!strict
-- Keadaan sisi klien untuk kebun/toko: salinan data terbaru dari server, stok toko, dan bibit terpilih.
-- Server tetap sumber kebenaran; ini hanya cermin untuk tampilan. Modul lain mendaftar lewat `onChanged`.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Herbs = require(Shared:WaitForChild("Data"):WaitForChild("Herbs"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local GardenState = {}

export type StockEntry = {
	herbId: string,
	price: number,
	remaining: number,
	cap: number,
	boughtByYou: number,
}

export type Stock = {
	slot: number,
	endsAt: number,
	entries: { StockEntry },
}

GardenState.data = nil :: any
GardenState.stock = nil :: Stock?
GardenState.selectedSeed = nil :: string?

local listeners: { () -> () } = {}

local function emit()
	for _, fn in listeners do
		task.spawn(fn)
	end
end

function GardenState.onChanged(fn: () -> ())
	table.insert(listeners, fn)
end

-- Bibit terpilih harus selalu bibit yang masih dimiliki; bila tidak, pilih yang pertama ada.
local function reconcileSelection()
	local data = GardenState.data
	local seeds = data and data.seeds or {}
	local selected = GardenState.selectedSeed
	if selected ~= nil and (seeds[selected] or 0) > 0 then
		return
	end
	GardenState.selectedSeed = nil
	for _, herb in Herbs.List do
		if (seeds[herb.id] or 0) > 0 then
			GardenState.selectedSeed = herb.id
			return
		end
	end
end

function GardenState.selectSeed(herbId: string?)
	GardenState.selectedSeed = herbId
	reconcileSelection()
	emit()
end

function GardenState.seedCount(): number
	local total = 0
	local data = GardenState.data
	if data and data.seeds then
		for _, n in data.seeds do
			total += n
		end
	end
	return total
end

function GardenState.start()
	Remotes.event("DataUpdated").OnClientEvent:Connect(function(newData)
		GardenState.data = newData
		reconcileSelection()
		emit()
	end)
	Remotes.event("ShopStock").OnClientEvent:Connect(function(stock: Stock)
		GardenState.stock = stock
		emit()
	end)

	task.spawn(function()
		local data = Remotes.func("GetData"):InvokeServer()
		if data and GardenState.data == nil then
			GardenState.data = data
			reconcileSelection()
		end
		local stock = Remotes.func("GetShopStock"):InvokeServer()
		if stock and GardenState.stock == nil then
			GardenState.stock = stock
		end
		emit()
	end)
end

return GardenState
