--!strict
-- Tests des règles, hors de Roblox :  luau tests/run.luau
-- Chaque test reçoit un état neuf (graine fixe) et vérifie un comportement du jeu.

local Atelier = require("../src/shared/Rules/Atelier")
local Balance = require("../src/shared/Rules/Balance")
local Rng = require("../src/shared/Rules/Rng")
local Types = require("../src/shared/Rules/Types")
local View = require("../src/shared/Rules/View")

type State = Types.State
type Event = Types.Event

local CTX: Types.Context = { now = 1000 }

local passed, failed = 0, 0
local current = ""

local function check(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

local function eq(a: any, b: any, msg: string)
	if a ~= b then
		error(string.format("%s : attendu %s, obtenu %s", msg, tostring(b), tostring(a)), 2)
	end
end

local function find(ev: { Event }, t: string): any
	for _, e in ev do
		if e.type == t then
			return e
		end
	end
	return nil
end

local function test(name: string, fn: () -> ())
	current = name
	local ok, err = pcall(fn)
	if ok then
		passed += 1
	else
		failed += 1
		print("ÉCHEC  " .. current .. "\n        " .. tostring(err))
	end
end

local function allCells(): { number }
	local t = {}
	for i = 1, Atelier.CELLS do
		table.insert(t, i)
	end
	return t
end

-- Frotte toute la toile par paquets autorisés, `rounds` fois.
local function scrubAll(s: State, rounds: number, ctx: Types.Context?, tool: string?): { Event }
	local out: { Event } = {}
	local cells = allCells()
	for _ = 1, rounds do
		for i = 1, #cells, Atelier.MAX_CELLS_PER_SCRUB do
			local batch = table.move(cells, i, math.min(i + Atelier.MAX_CELLS_PER_SCRUB - 1, #cells), 1, {})
			for _, e in
				Atelier.apply(s, { type = "scrub", cells = batch, tool = tool or "chiffon" }, ctx or CTX)
			do
				table.insert(out, e)
			end
		end
	end
	return out
end

-- Met un lot précis sur l'étal et l'achète.
local function buy(s: State, tier: number, layers: number, val: number)
	local lot = Atelier.makeLot(s)
	lot.tier, lot.layers, lot.val, lot.price = tier, layers, val, 10
	if tier == 2 then
		lot.pid = "vangogh_nuit"
	end
	s.etal[1] = lot
	local ev = Atelier.apply(s, { type = "buy_lot", i = 1 }, CTX)
	check(find(ev, "lot_bought") ~= nil, "achat refusé : " .. tostring(ev[1].reason))
end

-- --- Hasard -------------------------------------------------------------------------------

test("même graine, même étal", function()
	local a, b = Atelier.newState(42), Atelier.newState(42)
	for i = 1, Balance.ETAL_SIZE do
		eq(a.etal[i].price, b.etal[i].price, "prix")
		eq(a.etal[i].val, b.etal[i].val, "valeur")
	end
end)

test("Rng reste dans ses bornes", function()
	local r = Rng.new(7)
	for _ = 1, 5000 do
		local f = Rng.float(r)
		check(f >= 0 and f < 1, "float hors bornes")
		local n = Rng.int(r, 1, 3)
		check(n >= 1 and n <= 3 and n % 1 == 0, "int hors bornes")
	end
end)

test("aux puces, les proportions de qualité suivent l'équilibrage", function()
	local s = Atelier.newState(3)
	local counts = { 0, 0, 0 }
	for _ = 1, 4000 do
		local lot = Atelier.makeLot(s)
		counts[lot.tier + 1] += 1
		check(lot.layers >= 1 and lot.layers <= 2, "pas de repeint aux puces sans scalpel")
		check(lot.price >= 5, "prix minimum")
	end
	local chef = counts[3] / 4000
	check(chef > 0.015 and chef < 0.05, "chefs-d'œuvre : " .. chef)
end)

-- --- Acheter ------------------------------------------------------------------------------

test("acheter pose la toile sur le chevalet et remplit l'étal", function()
	local s = Atelier.newState(1)
	s.money = 10000
	local price = s.etal[2].price
	local ev = Atelier.apply(s, { type = "buy_lot", i = 2 }, CTX)
	check(find(ev, "lot_bought") ~= nil, "pas acheté")
	eq(s.money, 10000 - price, "argent")
	eq(#s.etal, Balance.ETAL_SIZE, "étal rempli")
	check(s.easel ~= nil, "chevalet vide")
end)

test("un seul tableau à la fois sur le chevalet", function()
	local s = Atelier.newState(1)
	s.money = 10000
	Atelier.apply(s, { type = "buy_lot", i = 1 }, CTX)
	local ev = Atelier.apply(s, { type = "buy_lot", i = 1 }, CTX)
	eq(ev[1].reason, "chevalet_occupe", "refus")
end)

test("pas assez d'argent", function()
	local s = Atelier.newState(1)
	s.money = 0
	local ev = Atelier.apply(s, { type = "buy_lot", i = 1 }, CTX)
	eq(ev[1].reason, "pas_assez_d_argent", "refus")
end)

test("un repeint demande le scalpel", function()
	local s = Atelier.newState(1)
	s.etal[1].layers = 3
	s.etal[1].price = 1
	local ev = Atelier.apply(s, { type = "buy_lot", i = 1 }, CTX)
	eq(ev[1].reason, "il_faut_un_outil", "refus")
	eq(ev[1].tool, "scalpel", "outil")
end)

test("index invalide refusé", function()
	local s = Atelier.newState(1)
	for _, i in { 0, -1, 99, 1.5, "x" } do
		local ev = Atelier.apply(s, { type = "buy_lot", i = i }, CTX)
		eq(ev[1].type, "rejected", "refus de " .. tostring(i))
	end
end)

-- --- Nettoyer -----------------------------------------------------------------------------

test("une couche de poussière part en deux passages, puis la toile se révèle", function()
	local s = Atelier.newState(5)
	buy(s, 1, 1, 400)
	local ev = scrubAll(s, 1)
	check(find(ev, "revealed") == nil, "révélée trop tôt")
	ev = scrubAll(s, 1)
	local r = find(ev, "revealed")
	check(r ~= nil, "pas révélée")
	eq(s.stats.cleaned, 1, "compteur")
end)

test("le vernis est long au chiffon, rapide au solvant", function()
	local a = Atelier.newState(5)
	buy(a, 0, 2, 50)
	scrubAll(a, Balance.PASSES.chiffon[1] + Balance.PASSES.chiffon[2] - 1)
	check(not (a.easel :: Types.Easel).revealed, "au chiffon : encore sale")
	scrubAll(a, 1)
	check((a.easel :: Types.Easel).revealed, "au chiffon : propre")

	local b = Atelier.newState(5)
	b.tools.solvant = true
	buy(b, 0, 2, 50)
	scrubAll(b, Balance.PASSES.solvant[1] + Balance.PASSES.solvant[2], nil, "solvant")
	check((b.easel :: Types.Easel).revealed, "au solvant : propre")
end)

test("on ne tient que les outils achetés", function()
	local s = Atelier.newState(5)
	buy(s, 0, 1, 50)
	local ev = Atelier.apply(s, { type = "scrub", cells = { 1 }, tool = "solvant" }, CTX)
	eq(ev[1].reason, "outil_absent", "pas de solvant")
	ev = Atelier.apply(s, { type = "scrub", cells = { 1 }, tool = "marteau" }, CTX)
	eq(ev[1].reason, "outil_absent", "outil inconnu")
end)

test("un repeint ne part qu'au scalpel, et le chiffon le dit", function()
	local s = Atelier.newState(5)
	s.tools.scalpel = true
	buy(s, 1, 3, 500)
	scrubAll(s, Balance.PASSES.chiffon[1] + Balance.PASSES.chiffon[2])
	local ev = Atelier.apply(s, { type = "scrub", cells = { 1, 2 }, tool = "chiffon" }, CTX)
	local w = find(ev, "wrong_tool")
	check(w ~= nil, "mauvais outil signalé")
	eq(w.best, "scalpel", "conseil")
	ev = scrubAll(s, Balance.PASSES.scalpel[3], nil, "scalpel")
	check(find(ev, "revealed") ~= nil, "révélée au scalpel")
end)

test("le frottage renvoie l'avancement de chaque case touchée", function()
	local s = Atelier.newState(5)
	buy(s, 0, 2, 50)
	local ev = Atelier.apply(s, { type = "scrub", cells = { 7 }, tool = "chiffon" }, CTX)
	local c = ev[1].changed
	eq(c[1], 7, "case")
	eq(c[2], 0, "couches")
	eq(c[3], 1, "passages")
	ev = Atelier.apply(s, { type = "scrub", cells = { 7 }, tool = "chiffon" }, CTX)
	eq(ev[1].changed[2], 1, "poussière enlevée")
	eq(ev[1].changed[3], 0, "passages remis à zéro")
end)

test("finir à 100 % vaut plus que révéler à 85 %", function()
	local s = Atelier.newState(5)
	buy(s, 1, 1, 1000)
	local e = s.easel :: Types.Easel
	-- Nettoie exactement 85 % des cases.
	local cells = allCells()
	local n = math.ceil(Atelier.CELLS * Balance.REVEAL_SHARE)
	for _ = 1, 2 do
		for i = 1, n, Atelier.MAX_CELLS_PER_SCRUB do
			local batch = table.move(cells, i, math.min(i + Atelier.MAX_CELLS_PER_SCRUB - 1, n), 1, {})
			Atelier.apply(s, { type = "scrub", cells = batch, tool = "chiffon" }, CTX)
		end
	end
	check(e.revealed, "révélée")
	local at85 = Atelier.easelValue(e)
	scrubAll(s, 2)
	local at100 = Atelier.easelValue(e)
	eq(at100, 1200, "valeur à 100 %")
	check(at85 < at100 and at85 >= 1000, "valeur à 85 % : " .. at85)
end)

test("insister au solvant abîme la peinture, jusqu'à un plafond", function()
	local s = Atelier.newState(5)
	s.tools.solvant = true
	buy(s, 1, 1, 1000)
	local ev = scrubAll(s, 200, nil, "solvant")
	check(find(ev, "damaged") ~= nil, "pas de dégât")
	eq((s.easel :: Types.Easel).dmg, Balance.DAMAGE_MAX, "plafond")
end)

test("sans solvant, frotter une case propre ne fait rien", function()
	local s = Atelier.newState(5)
	buy(s, 1, 1, 1000)
	scrubAll(s, 50)
	eq((s.easel :: Types.Easel).dmg, 0, "dégâts")
end)

test("le frottage refuse les cases invalides et les gros paquets", function()
	local s = Atelier.newState(5)
	buy(s, 1, 1, 1000)
	local ev = Atelier.apply(s, { type = "scrub", cells = { 0, -3, 999, 1.5, 0 / 0, "a", {} } }, CTX)
	eq(#ev, 0, "rien ne se passe")
	local big = table.create(Atelier.MAX_CELLS_PER_SCRUB + 1, 1)
	ev = Atelier.apply(s, { type = "scrub", cells = big }, CTX)
	eq(ev[1].reason, "trop_de_cases", "refus")
	ev = Atelier.apply(s, { type = "scrub", cells = "pas une table" }, CTX)
	eq(ev[1].reason, "cases_invalides", "refus")
end)

-- --- Vendre, accrocher --------------------------------------------------------------------

test("le marchand paie 75 %, et Vautrin arrive après la première vente", function()
	local s = Atelier.newState(5)
	buy(s, 1, 1, 400)
	scrubAll(s, 2)
	local before = s.money
	local ev = Atelier.apply(s, { type = "sell" }, CTX)
	eq(find(ev, "sold").price, 360, "prix (400 × 1,2 de finition × 0,75)")
	eq(s.money, before + 360, "argent")
	check(find(ev, "vautrin_arrives") ~= nil, "Vautrin")
	check(s.easel == nil, "chevalet libéré")
end)

test("le pass ×2 double la vente", function()
	local s = Atelier.newState(5)
	buy(s, 1, 1, 400)
	scrubAll(s, 2)
	local ev = Atelier.apply(s, { type = "sell" }, { now = 1, perks = { x2 = true } })
	eq(find(ev, "sold").price, 720, "prix")
end)

test("on ne vend pas une toile pas encore révélée", function()
	local s = Atelier.newState(5)
	buy(s, 1, 1, 400)
	eq(Atelier.apply(s, { type = "sell" }, CTX)[1].reason, "pas_revele", "refus")
	eq(Atelier.apply(s, { type = "hang" }, CTX)[1].reason, "pas_revele", "refus")
end)

test("le mur rapporte chaque seconde, et se remplit", function()
	local s = Atelier.newState(5)
	for _ = 1, Balance.WALL_SLOTS do
		buy(s, 1, 1, 1000)
		scrubAll(s, 2)
		check(find(Atelier.apply(s, { type = "hang" }, CTX), "hung") ~= nil, "accroché")
	end
	buy(s, 1, 1, 1000)
	scrubAll(s, 2)
	eq(Atelier.apply(s, { type = "hang" }, CTX)[1].reason, "mur_plein", "mur plein")
	-- 4 toiles à 1 200 F × 0,002 = 9,6 F par seconde.
	local before = s.money
	Atelier.apply(s, { type = "tick", dt = 1 }, CTX)
	check(math.abs(s.money - before - 9.6) < 1e-6, "revenu : " .. (s.money - before))
	-- Le pass galerie ajoute 4 places.
	check(
		find(Atelier.apply(s, { type = "hang" }, { now = 1, perks = { galerie = true } }), "hung") ~= nil,
		"pass galerie"
	)
end)

test("décrocher revend au marchand", function()
	local s = Atelier.newState(5)
	buy(s, 1, 1, 1000)
	scrubAll(s, 2)
	Atelier.apply(s, { type = "hang" }, CTX)
	local ev = Atelier.apply(s, { type = "unhang", i = 1 }, CTX)
	eq(find(ev, "unhung").price, 900, "prix")
	eq(#s.wall, 0, "mur vide")
end)

test("hors ligne : la moitié, plafonnée à deux heures", function()
	local s = Atelier.newState(5)
	s.wall = {
		{ tier = 1, pid = "", minor = "Boudin", val = 1000, frame = "bois", artSeed = 1, landscape = true },
	}
	s.lastSeen = 1000
	local ev = Atelier.apply(s, { type = "login" }, { now = 1000 + 10 * 3600 })
	-- 1 000 × 0,002 × 7 200 s × 0,5 = 7 200 F.
	eq(find(ev, "offline_income").gain, 7200, "gain")
end)

test("la première connexion donne un étal propre au joueur", function()
	local a, b = Atelier.newState(1), Atelier.newState(1)
	Atelier.apply(a, { type = "login", seed = 111 }, CTX)
	Atelier.apply(b, { type = "login", seed = 222 }, CTX)
	check(a.etal[1].artSeed ~= b.etal[1].artSeed, "étals différents")
	local before = a.etal[1].artSeed
	Atelier.apply(a, { type = "login", seed = 333 }, { now = 2000 })
	eq(a.etal[1].artSeed, before, "pas de nouveau tirage ensuite")
end)

-- --- Outils et lieux ----------------------------------------------------------------------

test("acheter un outil, une seule fois", function()
	local s = Atelier.newState(5)
	s.money = 1000
	check(find(Atelier.apply(s, { type = "buy_tool", id = "eponge" }, CTX), "tool_bought") ~= nil, "acheté")
	eq(s.money, 880, "argent")
	eq(Atelier.apply(s, { type = "buy_tool", id = "eponge" }, CTX)[1].reason, "deja_la", "refus")
	eq(Atelier.apply(s, { type = "buy_tool", id = "laser" }, CTX)[1].reason, "outil_inconnu", "refus")
	check(Atelier.brushRadius(s, "chiffon") == Balance.BRUSH.eponge, "brosse large")
end)

test("ouvrir Drouot coûte, puis y retourner est gratuit", function()
	local s = Atelier.newState(5)
	s.money = 2000
	local ev = Atelier.apply(s, { type = "choose_place", i = 2 }, CTX)
	check(find(ev, "place_unlocked") ~= nil, "ouvert")
	eq(s.money, 500, "argent")
	Atelier.apply(s, { type = "choose_place", i = 1 }, CTX)
	Atelier.apply(s, { type = "choose_place", i = 2 }, CTX)
	eq(s.money, 500, "gratuit")
	eq(Atelier.apply(s, { type = "choose_place", i = 3 }, CTX)[1].reason, "pas_assez_d_argent", "château")
end)

test("un étal neuf, mais pas trop souvent", function()
	local s = Atelier.newState(5)
	check(find(Atelier.apply(s, { type = "refresh_etal" }, { now = 100 }), "etal_refreshed") ~= nil, "1er")
	eq(Atelier.apply(s, { type = "refresh_etal" }, { now = 105 })[1].reason, "trop_tot", "refus")
	check(find(Atelier.apply(s, { type = "refresh_etal" }, { now = 116 }), "etal_refreshed") ~= nil, "2e")
end)

-- --- Vautrin ------------------------------------------------------------------------------

local function startDebt(s: State)
	s.debt.started = true
	s.debt.left = 2
end

test("l'horloge de Vautrin attend la première vente", function()
	local s = Atelier.newState(5)
	for _ = 1, 400 do
		Atelier.apply(s, { type = "tick", dt = 1 }, CTX)
	end
	eq(s.debt.index, 1, "pas passé")
	eq(s.money, Balance.START_MONEY, "rien pris")
end)

test("Vautrin se fait payer, puis réclame davantage", function()
	local s = Atelier.newState(5)
	s.money = 1000
	startDebt(s)
	Atelier.apply(s, { type = "tick", dt = 1 }, CTX)
	local ev = Atelier.apply(s, { type = "tick", dt = 1 }, CTX)
	check(find(ev, "vautrin_paid") ~= nil, "payé")
	eq(s.money, 700, "argent")
	eq(s.debt.index, 2, "dette suivante")
	eq(s.debt.amount, Balance.DEBTS[2].amount, "montant")
end)

test("sans argent, il décroche la toile la plus chère", function()
	local s = Atelier.newState(5)
	s.money = 10
	s.wall = {
		{ tier = 1, pid = "", minor = "Boudin", val = 500, frame = "bois", artSeed = 1, landscape = true },
		{
			tier = 2,
			pid = "monet_pie",
			minor = "",
			val = 6000,
			frame = "dore",
			artSeed = 2,
			landscape = true,
		},
	}
	startDebt(s)
	local ev = Atelier.apply(s, { type = "tick", dt = 3 }, CTX)
	local seized = find(ev, "vautrin_seizes")
	check(seized ~= nil, "saisie")
	eq(seized.item.pid, "monet_pie", "la plus chère")
	eq(#s.wall, 1, "une toile reste")
	eq(s.debt.index, 2, "dette effacée")
end)

test("sans rien, il vide les poches et revient avec des intérêts (jamais de défaite)", function()
	local s = Atelier.newState(5)
	s.money = 100
	startDebt(s)
	local ev = Atelier.apply(s, { type = "tick", dt = 3 }, CTX)
	local t = find(ev, "vautrin_takes")
	check(t ~= nil, "pris")
	eq(s.money, 0, "poches vides")
	eq(s.debt.amount, 220, "(300 − 100) × 1,1")
	eq(s.debt.left, Balance.DEBT_RETRY_SECONDS, "revient plus tôt")
	eq(s.debt.index, 1, "même dette")
end)

test("payer d'avance, jusqu'à être libre", function()
	local s = Atelier.newState(5)
	s.money = 1e9
	for _ = 1, #Balance.DEBTS - 1 do
		check(find(Atelier.apply(s, { type = "pay_vautrin" }, CTX), "next_debt") ~= nil, "suivante")
	end
	check(find(Atelier.apply(s, { type = "pay_vautrin" }, CTX), "free") ~= nil, "libre")
	eq(Atelier.apply(s, { type = "pay_vautrin" }, CTX)[1].reason, "plus_de_dette", "fini")
end)

test("une durée de tick absurde est refusée ou bornée", function()
	local s = Atelier.newState(5)
	eq(Atelier.apply(s, { type = "tick", dt = -1 }, CTX)[1].reason, "duree_invalide", "négatif")
	eq(Atelier.apply(s, { type = "tick", dt = 0 / 0 }, CTX)[1].reason, "duree_invalide", "NaN")
	s.wall = {
		{ tier = 1, pid = "", minor = "Boudin", val = 1000, frame = "bois", artSeed = 1, landscape = true },
	}
	local before = s.money
	Atelier.apply(s, { type = "tick", dt = 1e9 }, CTX)
	check(s.money - before <= 10 + 1e-6, "borné à 5 s")
end)

test("action inconnue", function()
	local s = Atelier.newState(5)
	eq(Atelier.apply(s, { type = "triche" }, CTX)[1].reason, "action_inconnue", "refus")
end)

-- --- Ce que voit le client -----------------------------------------------------------------

local function leaks(t: any, path: string): string?
	if type(t) ~= "table" then
		return nil
	end
	for k, v in t do
		if k == "val" or k == "pid" or k == "minor" or k == "tier" or k == "rng" then
			return path .. "." .. tostring(k)
		end
		local inner = leaks(v, path .. "." .. tostring(k))
		if inner then
			return inner
		end
	end
	return nil
end

test("le client ne voit jamais la qualité d'une toile encrassée", function()
	local s = Atelier.newState(9)
	s.money = 10000
	local v = View.state(s, CTX)
	v.wall = nil -- le mur montre des toiles révélées : c'est voulu
	v.stats = nil
	eq(leaks(v, "état"), nil, "fuite")
	local ev = Atelier.apply(s, { type = "buy_lot", i = 1 }, CTX)
	eq(leaks(View.event(s, ev[1], CTX), "événement"), nil, "fuite")
	v = View.state(s, CTX)
	v.wall, v.stats = nil, nil
	eq(leaks(v, "chevalet"), nil, "fuite")
	check(v.etal[1].est == nil, "pas d'estimation sans loupe")
	s.tools.loupe = true
	check(View.state(s, CTX).etal[1].est ~= nil, "estimation avec la loupe")
end)

test("une fois révélée, le client voit la toile et son prix", function()
	local s = Atelier.newState(9)
	buy(s, 2, 1, 6000)
	scrubAll(s, 2)
	local v = View.state(s, CTX)
	eq(v.easel.pid, "vangogh_nuit", "toile")
	eq(v.easel.dealer, 5400, "prix")
end)

-- --- Partie complète ----------------------------------------------------------------------

test("une heure de jeu simple : on progresse sans jamais d'état incohérent", function()
	local s = Atelier.newState(2024)
	for _ = 1, 400 do
		if s.easel == nil then
			-- Achète le lot le moins cher qu'on peut nettoyer.
			local best, bestPrice = 0, math.huge
			for i, lot in s.etal do
				if lot.price <= s.money and Atelier.missingTool(s, lot) == "" and lot.price < bestPrice then
					best, bestPrice = i, lot.price
				end
			end
			if best == 0 then
				Atelier.apply(s, { type = "refresh_etal" }, { now = s.lastRefresh + 100 })
			else
				Atelier.apply(s, { type = "buy_lot", i = best }, CTX)
			end
		else
			scrubAll(s, 1)
			local e = s.easel :: Types.Easel
			if e.revealed then
				local slots = Atelier.wallSlots(s, CTX)
				if e.lot.tier >= 1 and #s.wall < slots then
					Atelier.apply(s, { type = "hang" }, CTX)
				else
					Atelier.apply(s, { type = "sell" }, CTX)
				end
			end
		end
		for _, t in Balance.TOOLS do
			if not s.tools[t.id] and s.money > t.price * 2 then
				Atelier.apply(s, { type = "buy_tool", id = t.id }, CTX)
			end
		end
		Atelier.apply(s, { type = "tick", dt = 5 }, CTX)
		check(s.money >= 0, "argent négatif")
		check(#s.etal == Balance.ETAL_SIZE, "étal incomplet")
	end
	check(s.stats.cleaned > 20, "toiles nettoyées : " .. s.stats.cleaned)
	print(
		string.format(
			"        (partie simulée : %d toiles, %d F, %d au mur, dette n°%d, %d saisies)",
			s.stats.cleaned,
			s.money,
			#s.wall,
			s.debt.index,
			s.stats.seized
		)
	)
end)

print(string.format("%d tests réussis, %d en échec", passed, failed))
if failed > 0 then
	error("des tests ont échoué")
end
