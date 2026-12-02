--!strict
-- Meneruskan perintah chat uji ke server. Server yang memutuskan boleh atau tidak
-- (hanya admin, atau siapa saja di Studio), jadi berkas ini aman ada di klien.
--   /qi <jumlah>  /tier <tingkat> [level]  /ready  /pill [jumlah]  /cooldown  /resetme

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))

local DebugCommands = {}

local COMMANDS = {
	"qi",
	"tier",
	"ready",
	"pill",
	"cooldown",
	"resetme",
	"stones",
	"seed",
	"grow",
	"herb",
	"brewdone",
	"egg",
	"hatchdone",
	"nestrefill",
	"phenomenon",
	"kingperiod",
	"kingwindow",
	"kingfake",
	"kingtick",
	"kingadmin",
	"buy",
	"buyagain",
	"receipt",
	"pass",
	"dayskip",
	"away",
	"mission",
	"tutorial",
	"realm",
	"season",
	"realmtokens",
}

function DebugCommands.start()
	local container = TextChatService:FindFirstChild("TextChatCommands")
	if container == nil then
		return -- chat lama (LegacyChatService): perintah uji tidak tersedia
	end

	for _, name in COMMANDS do
		local command = Instance.new("TextChatCommand")
		command.Name = `Debug_{name}`
		command.PrimaryAlias = `/{name}`
		command.Parent = container
		command.Triggered:Connect(function(_source, text: string)
			local args = string.split(text, " ")
			table.remove(args, 1) -- buang nama perintahnya
			Remotes.event("DebugCommand"):FireServer(name, table.unpack(args))
		end)
	end
end

return DebugCommands
