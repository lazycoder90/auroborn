--!strict
-- Mutasi herbal. Setiap mutasi dipicu oleh satu fenomena langit (lihat Phenomena).

local Mutations = {}

export type Mutation = {
	id: string,
	name: string,
	valueMult: number, -- pengali harga jual dan Qi pil
	glow: { number }, -- RGB warna cahaya/kilau tanaman bermutasi (tampilan saja, M15; sebelumnya di PlotVisuals)
}

Mutations.List = {
	{ id = "dewy", name = "Dewy", valueMult = 1.5, glow = { 120, 190, 255 } },
	{ id = "crimson", name = "Crimson", valueMult = 2.2, glow = { 220, 60, 70 } },
	{ id = "prismatic", name = "Prismatic", valueMult = 3, glow = { 200, 120, 255 } },
	{ id = "stormcharged", name = "Stormcharged", valueMult = 2.5, glow = { 120, 140, 255 } },
	{ id = "umbral", name = "Umbral", valueMult = 6, glow = { 100, 60, 150 } },
} :: { Mutation }

Mutations.ById = {} :: { [string]: Mutation }
for _, mutation in Mutations.List do
	Mutations.ById[mutation.id] = mutation
end

function Mutations.get(id: string): Mutation
	local mutation = Mutations.ById[id]
	assert(mutation, `Mutations.get: mutasi '{id}' tidak ada`)
	return mutation
end

return Mutations
