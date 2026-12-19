class_name Perks
extends RefCounted
## Les améliorations proposées entre deux soirées (1 au choix parmi 3).

const ALL := {
	&"loupe_plus": {"name": "Loupe de joaillier", "desc": "+2 charges de loupe par soirée."},
	&"uv_plus": {"name": "Lampe UV neuve", "desc": "+2 charges de lampe UV par soirée."},
	&"radio": {"name": "Ami radiologue", "desc": "+1 charge de radio par soirée. Seule la radio voit le Corbeau."},
	&"series": {"name": "Coup de chance", "desc": "La série monte deux fois plus vite."},
	&"charme": {"name": "Sourire du commissaire", "desc": "Les rivaux lâchent 10 % plus tôt."},
	&"assurance": {"name": "Assurance Lloyd's", "desc": "Le premier faux acheté chaque soir est remboursé."},
	&"reseau": {"name": "Carnet d'adresses", "desc": "+1 lot par soirée."},
	&"delai": {"name": "Délai de Vautrin", "desc": "La prochaine dette est réduite de 20 %."},
	&"flair": {"name": "Flair", "desc": "Un faux sans défaut visible fait trembler la toile quand tu l'examines."},
}

static func offer(rng: SeededRng, owned: Array[StringName]) -> Array[StringName]:
	var pool: Array = ALL.keys().filter(func(k): return not (k in [&"flair", &"assurance"] and owned.has(k)))
	rng.shuffle(pool)
	var out: Array[StringName] = []
	for k in pool.slice(0, 3):
		out.append(k)
	return out
