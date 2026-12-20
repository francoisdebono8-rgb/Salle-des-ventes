--!strict
-- Réglages techniques partagés. Lu aussi par le client : rien de secret ici, et le serveur ne
-- fait jamais confiance à une valeur envoyée par le client.

return table.freeze({
	-- Nom du magasin de sauvegarde. Le changer repart de sauvegardes vides : ne jamais y toucher
	-- après la publication.
	STORE_NAME = "Atelier_v1",

	-- Les pass (Game Pass). Mettre ici l'identifiant donné par Roblox une fois le pass créé ;
	-- 0 = pas encore en vente.
	PASSES = table.freeze({
		x2 = 0, -- gains ×2 (ventes et mur)
		galerie = 0, -- 4 places de plus au mur
		lampe = 0, -- la lampe dorée : qualité devinée et estimation sur l'étal
	}),

	-- Le serveur fait avancer l'horloge et les revenus à ce rythme (secondes).
	TICK = 1,
	-- Débit maximum accepté d'un joueur.
	MAX_ACTIONS_PER_SECOND = 20,
	MAX_SCRUB_CELLS_PER_SECOND = 640,
})
