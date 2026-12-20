--!strict
-- Les chefs-d'œuvre, tous dans le domaine public (sources : assets/paintings/SOURCES.md à la
-- racine du dépôt). `image` reçoit l'identifiant Roblox (rbxassetid://…) une fois l'image
-- importée dans Roblox Studio ; tant qu'il est vide, le jeu affiche un aplat de couleur.

export type Painting = {
	id: string,
	title: string,
	artist: string,
	year: number,
	image: string,
	tint: { number }, -- couleur dominante (R, V, B), pour l'aplat d'attente
}

local list: { Painting } = {
	{
		id = "cezanne_joueurs",
		title = "Les Joueurs de cartes",
		artist = "Paul Cézanne",
		year = 1894,
		image = "",
		tint = { 150, 110, 70 },
	},
	{
		id = "gauguin_femmes",
		title = "Femmes de Tahiti",
		artist = "Paul Gauguin",
		year = 1891,
		image = "",
		tint = { 200, 130, 80 },
	},
	{
		id = "monet_coquelicots",
		title = "Les Coquelicots",
		artist = "Claude Monet",
		year = 1873,
		image = "",
		tint = { 140, 170, 120 },
	},
	{
		id = "monet_impression",
		title = "Impression, soleil levant",
		artist = "Claude Monet",
		year = 1872,
		image = "",
		tint = { 90, 120, 140 },
	},
	{
		id = "monet_ombrelle",
		title = "La Femme à l'ombrelle",
		artist = "Claude Monet",
		year = 1875,
		image = "",
		tint = { 150, 190, 210 },
	},
	{
		id = "monet_pie",
		title = "La Pie",
		artist = "Claude Monet",
		year = 1869,
		image = "",
		tint = { 220, 215, 200 },
	},
	{
		id = "seurat_cirque",
		title = "Le Cirque",
		artist = "Georges Seurat",
		year = 1891,
		image = "",
		tint = { 210, 190, 140 },
	},
	{
		id = "seurat_jatte",
		title = "Un dimanche à la Grande Jatte",
		artist = "Georges Seurat",
		year = 1886,
		image = "",
		tint = { 110, 140, 90 },
	},
	{
		id = "vangogh_autoportrait",
		title = "Autoportrait",
		artist = "Vincent van Gogh",
		year = 1889,
		image = "",
		tint = { 110, 150, 170 },
	},
	{
		id = "vangogh_nuit",
		title = "La Nuit étoilée",
		artist = "Vincent van Gogh",
		year = 1889,
		image = "",
		tint = { 40, 70, 140 },
	},
	{
		id = "vangogh_terrasse",
		title = "Terrasse du café le soir",
		artist = "Vincent van Gogh",
		year = 1888,
		image = "",
		tint = { 220, 170, 60 },
	},
	{
		id = "vangogh_tournesols",
		title = "Les Tournesols",
		artist = "Vincent van Gogh",
		year = 1888,
		image = "",
		tint = { 230, 180, 50 },
	},
}

local byId: { [string]: Painting } = {}
local ids: { string } = {}
for _, p in list do
	byId[p.id] = p
	table.insert(ids, p.id)
end
table.sort(ids)

return table.freeze({
	list = list,
	byId = byId,
	ids = ids, -- triés : l'ordre ne dépend pas du moteur
})
