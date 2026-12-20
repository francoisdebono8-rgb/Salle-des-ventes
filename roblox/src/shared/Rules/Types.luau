--!strict
-- Les formes de données partagées entre les règles, le serveur et le client.
-- L'état `State` est exactement ce qui est sauvegardé pour chaque joueur.

export type Lot = {
	tier: number, -- 0 croûte, 1 belle toile, 2 chef-d'œuvre
	frame: string,
	prov: string,
	layers: number, -- couches de crasse : 1 poussière, 2 + vernis, 3 + repeint
	price: number,
	pid: string, -- chef-d'œuvre : identifiant dans Content/Paintings
	minor: string, -- belle toile : nom du peintre
	val: number, -- valeur réelle, cachée tant que la toile n'est pas révélée
	est: { number }, -- fourchette d'estimation (visible avec la loupe)
	artSeed: number,
	landscape: boolean,
}

export type Easel = {
	lot: Lot,
	layer: { number }, -- couches déjà enlevées, par case
	pass: { number }, -- passages dans la couche en cours (ou en trop, une fois propre)
	clean: number, -- cases entièrement propres
	dmg: number, -- dégâts du solvant, en pour cent
	revealed: boolean,
}

export type Framed = {
	tier: number,
	pid: string,
	minor: string,
	val: number,
	frame: string,
	artSeed: number,
	landscape: boolean,
}

export type Debt = {
	index: number, -- passage de Vautrin en cours (1, 2, …)
	amount: number, -- ce qu'il réclame (intérêts compris)
	left: number, -- secondes de jeu avant son passage
	started: boolean,
	free: boolean, -- toutes les dettes payées
}

export type Stats = {
	cleaned: number,
	masterpieces: number,
	sold: number,
	bestSale: number,
	seized: number,
	earned: number,
}

export type State = {
	version: number,
	money: number,
	rng: { state: number },
	place: number,
	unlocked: { boolean },
	tools: { [string]: boolean },
	etal: { Lot },
	easel: Easel?,
	wall: { Framed },
	wallSlots: number,
	lastRefresh: number,
	debt: Debt,
	stats: Stats,
	lastSeen: number,
}

-- Un événement rendu par les règles : { type = "lot_bought", … }.
export type Event = { [string]: any }

-- Une action envoyée aux règles : { type = "buy_lot", i = 2 }.
export type Action = { [string]: any }

-- Ce que le monde fournit aux règles : l'heure (en secondes) et les avantages achetés.
export type Context = {
	now: number,
	perks: { [string]: boolean }?,
}

return nil
