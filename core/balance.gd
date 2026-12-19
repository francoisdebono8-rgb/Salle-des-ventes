class_name Balance
extends Resource
## Tous les chiffres réglables du jeu. L'équilibrage se fait ici (ou dans data/balance.tres),
## jamais dans le code. Cahier des charges de la refonte, sections 3 et 5.

@export_group("Partie")
@export var weeks: int = 8
@export var start_money: int = 9000
@export var start_reputation: int = 3
@export var first_debt: int = 1500
@export var debt_growth: float = 1.4
@export var debt_rounding: int = 100
@export var grand_sale_weeks: Array[int] = [4, 8]

@export_group("Exposition (mardi)")
@export var lots_per_week: int = 4
@export var grand_sale_lots: int = 5
@export var expo_seconds: float = 30.0
@export var fake_share_start: float = 0.3
@export var fake_share_per_week: float = 0.03
@export var fake_share_max: float = 0.5
## Rayon de la lampe et tolérance du clic, en fraction de la largeur de la toile.
@export var lens_radius: float = 0.12
@export var hit_radius: float = 0.09
@export var starting_tools: Array[StringName] = [&"uv", &"loupe"]
@export var radio_price: int = 1200

@export_group("Vente (mercredi)")
@export var opening_ratio: float = 0.4
@export var step_ratio: float = 0.05
@export var step_rounding: int = 50
@export var tick_seconds: float = 0.42
## Tics sans relance avant « adjugé » (une fois, deux fois, trois fois, adjugé).
@export var going_ticks: int = 4
@export var rivals_per_lot: int = 2
@export var rival_ratio_per_week: float = 0.04
@export var rival_purse_start: int = 9000
@export var rival_purse_per_week: int = 2500
@export var cigarette_noise: float = 0.10

@export_group("Vernissage (samedi)")
@export var frames: int = 5
## Cote d'une toile au vernissage = sa valeur / cote_divisor (recette des entrées).
@export var cote_divisor: int = 4
@export var pair_bonus: float = 1.0
@export var school_bonus: float = 2.0
@export var retro_bonus: float = 2.0
@export var theme_bonus: float = 1.0

@export_group("Semaine et collection")
## Chance qu'une semaine (à partir de la 2e) ait un événement à la une.
@export var event_chance: float = 0.85
## Un collectionneur rachète une toile à cette part de sa valeur ; un faux connu, au receleur.
@export var sell_ratio: float = 0.7
@export var fake_sell_ratio: float = 0.15

@export_group("Atelier de l'oncle (entre deux parties)")
@export var carnets_per_week: int = 2
@export var carnets_per_fake: int = 1
@export var carnets_victory: int = 10

@export_group("Café")
@export var cafe_offers: int = 3
@export var relation_slots: int = 5

@export_group("Retours (valeurs de départ)")
@export var hitstop_ms_small: int = 60
@export var hitstop_ms_big: int = 120
@export var counter_roll_s: float = 1.3

func debt_for_week(week: int) -> int:
	var raw := first_debt * pow(debt_growth, week - 1)
	return int(round(raw / debt_rounding)) * debt_rounding

func fake_share_for_week(week: int) -> float:
	return minf(fake_share_start + fake_share_per_week * (week - 1), fake_share_max)

func is_grand_sale(week: int) -> bool:
	return grand_sale_weeks.has(week)

func step_for(estimate: int) -> int:
	return maxi(step_rounding, int(round(estimate * step_ratio / step_rounding)) * step_rounding)

func opening_for(estimate: int) -> int:
	return int(round(estimate * opening_ratio / step_rounding)) * step_rounding

func cote_of(value: int) -> int:
	return int(round(float(value) / cote_divisor / 10.0)) * 10
