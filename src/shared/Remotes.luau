--!strict
-- Satu pintu untuk semua RemoteEvent / RemoteFunction.
-- Server membuatnya saat modul pertama kali di-require; klien menunggu sampai ada.
-- Aturan: server SELALU memvalidasi semua yang datang dari klien.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER_NAME = "Remotes"

-- Tambahkan nama baru di sini; tidak ada remote yang dibuat di tempat lain.
local EVENTS = {
	"DataUpdated", -- server -> klien: snapshot data pemain
	"CultivationUpdated", -- server -> klien: {tier, level, qi, cost, ready, ...} milik pemain itu
	"BreakthroughStarted", -- server -> semua klien: (userId, tierFrom), adegan dimulai
	"BreakthroughResult", -- server -> semua klien: {userId, name, success, tier, ...}
	"SetMeditating", -- klien -> server: boolean
	"DebugCommand", -- klien -> server: (nama, argumen...) khusus admin / Studio
	"ShopBuy", -- klien -> server: (herbId: string, jumlah: number)
	"PlotAction", -- klien -> server: (nomor petak 1-6 atau 0 = panen semua, herbId: string?) tanam/panen
	"SellItems", -- klien -> server: (kunci item atau "all", jumlah: number?)
	"FurnaceBrew", -- klien -> server: (slot: number, jenis: "qi" | "breakthrough", kunci herbal: string?)
	"FurnaceCollect", -- klien -> server: (slot: number, 0 = ambil semua yang siap)
	"UsePill", -- klien -> server: (kunci pil "qi|N", jumlah: number?)
	"EatHerb", -- klien -> server: (kunci herbal, jumlah: number?) makan mentah, hanya tingkat awal
	"ElderAction", -- klien -> server: (aksi, argumen) panel Elder; hanya admin (diperiksa server)
	"EquipCosmetic", -- klien -> server: (jenis "aura"|"title", id?) pakai/lepas kosmetik yang dimiliki
	"PromptPurchase", -- klien -> server: (kunci produk/pass, parameter?) minta tampilkan pembelian
	"ClaimMission", -- klien -> server: (lingkup "daily"|"weekly", id misi)
	"NestTake", -- klien -> server: (beastId: string) ambil 1 telur dari sarang
	"EggPlace", -- klien -> server: (indeks telur di tas, slot altar)
	"HatchCollect", -- klien -> server: (slot: number, 0 = ambil semua yang menetas)
	"ShopStock", -- server -> klien: snapshot stok toko untuk pemain itu
	"ActionResult", -- server -> klien: {action, ok, reason?, ...} hasil aksi kebun/toko
	"SeasonClaim", -- klien -> server: (jalur "free"|"premium", tingkat) ambil hadiah Season Pass
	"RealmAction", -- klien -> server: ("exchange", id hadiah realm) tukar Realm Token
	"SetFlying", -- klien -> server: boolean; terbang pedang (tingkat >= Flight.MinTier), M15
	"SetSetting", -- klien -> server: (kunci: string, nilai: number|boolean) ubah satu pengaturan pemain, M19
	"SetCompanion", -- klien -> server: (indeks binatang di tas, 0 = lepas) pendamping yang mengikuti, M15
}
local FUNCTIONS = {
	"GetData", -- klien -> server: minta snapshot data
	"AttemptBreakthrough", -- klien -> server: (berhasil dimulai, alasan)
	"GetCultivation", -- klien -> server: ringkasan kultivasi awal (menunggu data siap)
	"GetKingBoard", -- klien -> server: ringkasan papan King bulan ini, King sekarang, Hall of Kings
	"GetShopStock", -- klien -> server: snapshot stok toko awal
	"GetAlbum", -- klien -> server: ringkasan album (halaman, tonggak)
	"ClaimAlbum", -- klien -> server: (id tonggak) ambil hadiah album
	"StationUpgrade", -- klien -> server: (jenis: "garden"|"furnace"|"altar") naikkan level stasiun dengan Stone, M22
	"GetTraining", -- klien -> server: ringkasan lintasan latihan (terbaik, peringkat, batas waktu)
	"GetSeason", -- klien -> server: ringkasan Season Pass (poin, tingkat, hadiah yang sudah diambil)
	"GetRealm", -- klien -> server: ringkasan Secret Realm (jendela, token, hadiah)
	"RedeemCode", -- klien -> server: (kode: string) tebus kode promosi; hadiah Spirit Stone sekali per akun, M19
	"GetNextStock", -- klien -> server: stok rotasi berikutnya (hanya pemilik game pass Shop Foresight)
}

local Remotes = {}

local folder: Folder
if RunService:IsServer() then
	folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
	for _, name in EVENTS do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
	end
	for _, name in FUNCTIONS do
		local remote = Instance.new("RemoteFunction")
		remote.Name = name
		remote.Parent = folder
	end
	folder.Parent = ReplicatedStorage
else
	folder = ReplicatedStorage:WaitForChild(FOLDER_NAME) :: Folder
end

function Remotes.event(name: string): RemoteEvent
	assert(table.find(EVENTS, name), `Remotes.event: '{name}' belum didaftarkan`)
	return folder:WaitForChild(name) :: RemoteEvent
end

function Remotes.func(name: string): RemoteFunction
	assert(table.find(FUNCTIONS, name), `Remotes.func: '{name}' belum didaftarkan`)
	return folder:WaitForChild(name) :: RemoteFunction
end

return Remotes
