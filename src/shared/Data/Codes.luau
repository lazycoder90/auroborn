--!strict
-- Parameter kode tebus (M19). Daftar kodenya ada di src/server/CodesList.luau (server saja, tidak boleh terbaca klien).

export type Code = {
	id: string,
	code: string,
	stones: number,
	startsAt: number?,
	expiresAt: number?,
}

local Codes = {}

Codes.MaxLength = 32
Codes.MaxFailures = 5 -- salah ketik berturut-turut dalam jendela ini -> tunggu
Codes.FailureWindowSeconds = 60

return Codes
