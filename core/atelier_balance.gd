class_name AtelierBalance
extends Resource
## Les chiffres réglables de la boucle « L'atelier » (grenier, nettoyage, choix, vente, Vautrin).
## Repris du prototype validé en direction par jul (refonte/boucle-atelier.md).

@export_group("Départ")
@export var start_money: int = 200
@export var etal_size: int = 3
@export var crate_size: int = 3
@export var wall_size: int = 12

@export_group("Lieux où l'on chine")
## Une ligne par lieu : nom, prix de base d'un lot, prix d'entrée, chances [croûte, belle toile,
## chef-d'œuvre], multiplicateur de valeur.
@export var places: Array[Dictionary] = [
	{"id": "puces", "name": "Les puces", "sub": "Saint-Ouen, au petit matin", "base": 50, "unlock": 0, "p": [0.78, 0.19, 0.03], "mult": 1.0},
	{"id": "drouot", "name": "Drouot", "sub": "Les lots de la salle 9", "base": 350, "unlock": 1500, "p": [0.45, 0.46, 0.09], "mult": 1.9},
	{"id": "chateau", "name": "Un château", "sub": "Une succession en Sologne", "base": 2200, "unlock": 7000, "p": [0.12, 0.56, 0.32], "mult": 3.4},
]
@export var provenances: Array[PackedStringArray] = [
	PackedStringArray(["Fond de grenier", "Débarras", "Vendu au poids", "Brocante"]),
	PackedStringArray(["Succession Dr L.", "Ancien atelier", "Pension de famille"]),
	PackedStringArray(["Collection d'un amateur", "Succession d'un marchand", "Cachet de cire au dos"]),
]
## Peintres mineurs réels : les « belles toiles ».
@export var minors: PackedStringArray = PackedStringArray(["Jongkind", "Lépine", "Guillaumin", "Maufra", "Boudin", "Loiseau", "Lebourg", "Moret"])
## Cadres, du plus pauvre au plus riche (un indice, pas une preuve).
@export var frames: PackedStringArray = PackedStringArray(["nu", "bois", "dore", "baroque"])

@export_group("Nettoyage")
## La toile est découpée en cases ; elle est révélée quand cette part est propre.
@export var grid_w: int = 20
@export var grid_h: int = 16
@export var reveal_share: float = 0.85
## Force d'un passage selon la crasse (1, 2, 3 points) : plus c'est sale, plus c'est long.
@export var scrub_strength: Array[float] = [0.6, 0.42, 0.3]
## Au-delà de ce nombre de passages en trop sur une case, le solvant abîme la peinture.
@export var solvent_overscrub: int = 16
@export var damage_step: int = 5
@export var damage_max: int = 50

@export_group("Décider")
@export var dealer_share: float = 0.55
@export var wall_bonus: float = 0.06
@export var set_bonus: float = 0.2

@export_group("Vente (le joueur tient le marteau)")
@export var sale_tick_s: float = 0.56
@export var sale_open_share: float = 0.4
@export var sale_step_share: float = 0.07
@export var rival_min: float = 0.75
@export var rival_max: float = 2.3
## Un rival tremble quand le prix dépasse cette part de sa limite, puis lâche au-delà.
@export var tremble_at: float = 0.88
## Un lot que personne n'a pris revient dans la caisse, déprécié.
@export var bought_in_share: float = 0.7

@export_group("Vente (le joueur achète)")
## Après tes lots, la salle met en vente des toiles encrassées que tu peux acheter.
@export var buy_lots: int = 2
## Mise à prix et pas d'enchère, en part du prix qu'aurait le lot sur l'étal.
@export var buy_open_share: float = 0.6
@export var buy_step_share: float = 0.15
## Ce que ton pote est prêt à payer, en multiple du prix d'étal du lot (il a l'œil).
@export var pote_min: float = 0.9
@export var pote_max: float = 2.4
## Chance que ton pote relance quand il peut encore.
@export var pote_reply: float = 0.75
## Secondes entre deux « une fois… deux fois… ».
@export var buy_tick_s: float = 1.1
## Ton pote, ton rival le plus proche.
@export var pote: Dictionary = {"id": "marchand", "name": "Momo, ton pote", "number": 12}

@export_group("Vautrin")
## Chaque passage : montant réclamé et secondes avant que l'aiguille touche le rouge.
@export var debts: Array[Dictionary] = [
	{"amount": 300, "seconds": 75.0}, {"amount": 1500, "seconds": 110.0}, {"amount": 4000, "seconds": 140.0},
	{"amount": 9000, "seconds": 170.0}, {"amount": 16000, "seconds": 190.0},
]

@export_group("Outils (panneau perforé)")
@export var tools: Array[Dictionary] = [
	{"id": "eponge", "name": "L'éponge", "price": 120, "text": "Frotte plus large."},
	{"id": "loupe", "name": "La loupe", "price": 450, "text": "Estimation sur l'étal, et de meilleurs lots."},
	{"id": "solvant", "name": "Le solvant", "price": 900, "text": "Très rapide, mais abîme la peinture si tu insistes au même endroit."},
	{"id": "crieur", "name": "Le crieur", "price": 1200, "text": "Un quatrième enchérisseur dans la salle."},
]

@export_group("Brosse")
## Rayon de la brosse, en part de la largeur de la toile : à la main, éponge, solvant.
@export var brush_radius: Array[float] = [0.05, 0.085, 0.13]

@export_group("Séries du mur")
## Les séries de chefs-d'œuvre : compléter une série fait monter toutes les enchères.
@export var sets: Array[Dictionary] = [
	{"id": "vangogh", "name": "Van Gogh", "artists": ["vangogh"]},
	{"id": "monet", "name": "Monet", "artists": ["monet"]},
	{"id": "seurat", "name": "Seurat", "artists": ["seurat"]},
	{"id": "gauguin_cezanne", "name": "Gauguin et Cézanne", "artists": ["gauguin", "cezanne"]},
]
## Les rivaux de la salle : nom, numéro de palette.
@export var bidders: Array[Dictionary] = [
	{"id": "baronne", "name": "La Baronne", "number": 44},
	{"id": "americain", "name": "Mr. Whitcomb", "number": 63},
	{"id": "marchand", "name": "Le Grec", "number": 12},
	{"id": "jeune", "name": "Mme Duval", "number": 8},
]
