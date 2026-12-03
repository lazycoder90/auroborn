--!strict
-- Pemutar efek suara (M15) dari slot Data/Sounds. Slot dengan id "" tidak membuat Sound apa pun.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Sounds =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Data"):WaitForChild("Sounds"))
local Prefs = require(script.Parent.Prefs)

local Sfx = {}

local cache: { [string]: Sound } = {}

local function ensure(name: string, slot: Sounds.Slot): Sound
	local existing = cache[name] :: Sound?
	if existing then
		return existing
	end
	local created = Instance.new("Sound")
	created.Name = `Sfx_{name}`
	created.SoundId = slot.id
	created.Volume = slot.volume
	created.Parent = SoundService
	cache[name] = created
	return created
end

-- Memutar semua slot berulang (musik, ambien) yang idnya terisi; volume mengikuti pengaturan SFX. Slot kosong: tidak apa-apa.
function Sfx.startLoops()
	local loops: { { sound: Sound, base: number } } = {}
	for name, slot in Sounds.Slots do
		if slot.looped and slot.id ~= "" then
			local sound = ensure(name, slot)
			sound.Looped = true
			table.insert(loops, { sound = sound, base = slot.volume })
		end
	end
	local function apply()
		local gain = Prefs.number("sfx")
		for _, loop in loops do
			loop.sound.Volume = loop.base * gain
			if gain > 0 and not loop.sound.IsPlaying then
				loop.sound:Play()
			elseif gain <= 0 and loop.sound.IsPlaying then
				loop.sound:Pause()
			end
		end
	end
	apply()
	Prefs.onChanged(apply)
end

function Sfx.play(name: string)
	local slot = Sounds.get(name)
	if slot == nil or slot.id == "" then
		return
	end
	local sound = ensure(name, slot)
	sound.Volume = slot.volume * Prefs.number("sfx")
	if sound.Volume > 0 then
		sound:Play()
	end
end

return Sfx
