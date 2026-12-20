--!strict
-- Hasard reproductible (xorshift32). L'état est un simple nombre gardé dans la sauvegarde du
-- joueur : même état, mêmes toiles. Aucun appel à math.random ni à Random dans les règles.

export type Rng = { state: number }

local Rng = {}

function Rng.new(seed: number): Rng
	local s = bit32.band(math.floor(seed), 0xFFFFFFFF)
	if s == 0 then
		s = 0x9E3779B9
	end
	return { state = s }
end

function Rng.nextU32(r: Rng): number
	local x = r.state
	x = bit32.bxor(x, bit32.lshift(x, 13))
	x = bit32.bxor(x, bit32.rshift(x, 17))
	x = bit32.bxor(x, bit32.lshift(x, 5))
	r.state = x
	return x
end

-- Un nombre dans [0, 1).
function Rng.float(r: Rng): number
	return Rng.nextU32(r) / 4294967296
end

function Rng.range(r: Rng, lo: number, hi: number): number
	return lo + Rng.float(r) * (hi - lo)
end

-- Un entier dans [lo, hi], bornes comprises.
function Rng.int(r: Rng, lo: number, hi: number): number
	return lo + math.floor(Rng.float(r) * (hi - lo + 1))
end

function Rng.chance(r: Rng, p: number): boolean
	return Rng.float(r) < p
end

function Rng.pick<T>(r: Rng, list: { T }): T
	return list[Rng.int(r, 1, #list)]
end

return Rng
