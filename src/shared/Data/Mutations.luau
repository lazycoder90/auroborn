--!strict
-- Mutasi herbal. Setiap mutasi dipicu oleh satu fenomena langit (lihat Phenomena).

local Mutations = {}

export type Mutation = {
	id: string,
	name: string,
	valueMult: number, -- pengali harga jual dan Qi pil
}

Mutations.List = {
	{ id = "dewy", name = "Dewy", valueMult = 1.5 },
	{ id = "crimson", name = "Crimson", valueMult = 2.2 },
	{ id = "prismatic", name = "Prismatic", valueMult = 3 },
	{ id = "stormcharged", name = "Stormcharged", valueMult = 2.5 },
	{ id = "umbral", name = "Umbral", valueMult = 6 },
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
