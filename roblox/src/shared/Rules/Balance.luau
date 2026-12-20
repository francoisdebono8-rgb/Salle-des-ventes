--!strict
-- Les chiffres réglables du jeu. Repris de core/atelier_balance.gd (jeu Godot), adaptés à une
-- partie qui ne finit jamais : l'argent, les outils, les lieux et le mur se gardent d'une session
-- à l'autre. Rien de secret ici : ce module est aussi lu par le client.

export type Place = {
	id: string,
	name: string,
	sub: string,
	base: number, -- prix de base d'un lot
	unlock: number, -- prix pour ouvrir le lieu
	p: { number }, -- chances : croûte, belle toile, chef-d'œuvre
	mult: number, -- multiplicateur de valeur
	maxLayers: number, -- couches de crasse au plus (1 poussière, 2 vernis, 3 repeint)
}

export type Tool = {
	id: string,
	name: string,
	price: number,
	text: string,
}

export type Debt = { amount: number, seconds: number }

local Balance = {}

Balance.START_MONEY = 200
Balance.ETAL_SIZE = 3
Balance.WALL_SLOTS = 4
Balance.REFRESH_COOLDOWN = 15 -- secondes entre deux étals neufs gratuits

Balance.PLACES = {
	{
		id = "puces",
		name = "Les puces",
		sub = "Saint-Ouen, au petit matin",
		base = 50,
		unlock = 0,
		p = { 0.78, 0.19, 0.03 },
		mult = 1.0,
		maxLayers = 2,
	},
	{
		id = "drouot",
		name = "Drouot",
		sub = "Les lots de la salle 9",
		base = 350,
		unlock = 1500,
		p = { 0.45, 0.46, 0.09 },
		mult = 1.9,
		maxLayers = 3,
	},
	{
		id = "chateau",
		name = "Un château",
		sub = "Une succession en Sologne",
		base = 2200,
		unlock = 7000,
		p = { 0.12, 0.56, 0.32 },
		mult = 3.4,
		maxLayers = 3,
	},
} :: { Place }

-- Provenances par qualité réelle (un indice, pas une preuve).
Balance.PROVENANCES = {
	{ "Fond de grenier", "Débarras", "Vendu au poids", "Brocante" },
	{ "Succession Dr L.", "Ancien atelier", "Pension de famille" },
	{ "Collection d'un amateur", "Succession d'un marchand", "Cachet de cire au dos" },
}

-- Peintres mineurs réels : les « belles toiles ».
Balance.MINORS = { "Jongkind", "Lépine", "Guillaumin", "Maufra", "Boudin", "Loiseau", "Lebourg", "Moret" }

-- Cadres, du plus pauvre au plus riche.
Balance.FRAMES = { "nu", "bois", "dore", "baroque" }

-- Les trois couches, de la surface vers la peinture. `needs` : outil à posséder pour acheter une
-- toile qui a cette couche.
Balance.LAYERS = {
	{ id = "poussiere", name = "Poussière", needs = "" },
	{ id = "vernis", name = "Vernis jauni", needs = "" },
	{ id = "repeint", name = "Repeint", needs = "scalpel" },
}

-- Les outils qu'on tient en main pour frotter. `owned` : outil à acheter ("" = au départ).
Balance.HAND_TOOLS = {
	{ id = "chiffon", name = "Chiffon", owned = "" },
	{ id = "solvant", name = "Coton et solvant", owned = "solvant" },
	{ id = "scalpel", name = "Scalpel", owned = "scalpel" },
}

-- Passages nécessaires par outil et par couche (poussière, vernis, repeint) ; 0 = sans effet.
-- Le chiffon vient à bout du vernis, mais lentement ; seul le scalpel gratte un repeint.
Balance.PASSES = {
	chiffon = { 2, 6, 0 },
	solvant = { 2, 2, 0 },
	scalpel = { 0, 0, 3 },
} :: { [string]: { number } }

-- Ces outils abîment la peinture si l'on insiste sur une case déjà propre.
Balance.HARSH = { solvant = true, scalpel = true } :: { [string]: boolean }

-- Rayon de la brosse, en cases, par outil (l'éponge élargit le chiffon).
Balance.BRUSH = { chiffon = 1.3, eponge = 2.1, solvant = 1.2, scalpel = 0.8 } :: { [string]: number }

-- La toile est découpée en cases.
Balance.GRID_W = 20
Balance.GRID_H = 16
-- Part des cases propres pour révéler la toile.
Balance.REVEAL_SHARE = 0.85
-- Au-delà, chaque case propre en plus ajoute à la valeur, jusqu'à ce bonus à 100 %.
Balance.FINISH_BONUS = 0.2

-- Insister sur une case propre avec un outil dur abîme la peinture.
Balance.SOLVENT_OVERSCRUB = 8
Balance.DAMAGE_EVERY = 6
Balance.DAMAGE_STEP = 5
Balance.DAMAGE_MAX = 50

-- Le marchand paie tout de suite cette part de la valeur.
Balance.DEALER_SHARE = 0.75

-- Une toile au mur rapporte cette part de sa valeur chaque seconde.
Balance.WALL_INCOME = 0.002
-- Chaque chef-d'œuvre au mur augmente tous les revenus du mur.
Balance.WALL_CHEF_BONUS = 0.1
-- Hors ligne : la galerie rapporte moins, et au plus pendant ce temps.
Balance.OFFLINE_SHARE = 0.5
Balance.OFFLINE_CAP = 2 * 60 * 60

Balance.TOOLS = {
	{ id = "eponge", name = "L'éponge", price = 120, text = "Ton chiffon frotte plus large." },
	{ id = "loupe", name = "La loupe", price = 450, text = "Estimation sur l'étal, et de meilleurs lots." },
	{
		id = "solvant",
		name = "Le solvant",
		price = 600,
		text = "Le vernis part trois fois plus vite. N'insiste pas sur une case propre.",
	},
	{
		id = "scalpel",
		name = "Le scalpel",
		price = 1200,
		text = "Gratte les repeints. Indispensable à Drouot.",
	},
} :: { Tool }

-- Vautrin. Son horloge ne tourne que quand tu joues, et démarre après ta première vente.
-- S'il manque de l'argent, il décroche ta plus belle toile ; si le mur est vide, il prend
-- ce que tu as et repasse plus tôt, avec des intérêts.
Balance.DEBTS = {
	{ amount = 300, seconds = 240 },
	{ amount = 1500, seconds = 360 },
	{ amount = 4000, seconds = 480 },
	{ amount = 9000, seconds = 600 },
	{ amount = 16000, seconds = 720 },
	{ amount = 30000, seconds = 900 },
} :: { Debt }
Balance.DEBT_INTEREST = 0.1
Balance.DEBT_RETRY_SECONDS = 120
Balance.DEBT_WARN_SECONDS = 30

return table.freeze(Balance)
