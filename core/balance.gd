class_name Balance
extends Resource
## Tous les chiffres réglables du jeu. L'équilibrage se fait ici, jamais dans le code.

@export_group("Économie")
@export var start_money: int = 5000
@export var first_payment: int = 1000
@export var payment_growth: float = 1.3
@export var payment_rounding: int = 100
## Intérêt du dimanche : +interest_step_gain par tranche de interest_step d'épargne, plafonné.
@export var interest_step: int = 5000
@export var interest_step_gain: int = 1000
@export var interest_cap: int = 5000

@export_group("Catalogue")
@export var lots_per_week: int = 7
@export var max_selected_lots: int = 4
## Aide aux enchères : plafond conseillé = estimation × ce ratio (inspecté / pas inspecté).
@export var advice_ratio_inspected: float = 1.0
@export var advice_ratio_blind: float = 0.6
@export var reroll_base_cost: int = 300
@export var reroll_cost_growth: int = 300
@export var fake_share_start: float = 0.25
@export var fake_share_per_week: float = 0.02
@export var fake_share_max: float = 0.45
## Écart entre l'estimation du catalogue et la vraie valeur (±).
@export var estimate_noise: float = 0.25

@export_group("Inspection")
@export var inspection_actions: int = 8
@export var starting_tools: Array[StringName] = [&"loupe", &"uv"]

@export_group("Enchères")
@export var opening_ratio: float = 0.5
@export var bid_step: float = 0.10
@export var rivals_per_lot: int = 2

@export_group("Galerie")
@export var frames_start: int = 4
@export var frames_max: int = 8
@export var fake_sale_ratio: float = 0.05
@export var reputation_loss_per_fake: int = 1
@export var demand_multi_bonus: float = 1.0

@export_group("Juice (valeurs de départ, recherche UI)")
@export var hover_lift_px: float = 12.0
@export var hover_scale: float = 1.05
@export var select_lift_px: float = 24.0
@export var select_scale: float = 1.08
@export var hitstop_ms_small: int = 40
@export var hitstop_ms_big: int = 90
@export var counter_roll_s: float = 0.4
@export var counter_digit_stagger_ms: int = 50

func payment_for_week(week: int) -> int:
	var raw := first_payment * pow(payment_growth, week - 1)
	return int(round(raw / payment_rounding)) * payment_rounding

func fake_share_for_week(week: int) -> float:
	return minf(fake_share_start + fake_share_per_week * (week - 1), fake_share_max)

func interest_for(savings: int) -> int:
	if savings <= 0:
		return 0
	return mini(int(savings / interest_step) * interest_step_gain, interest_cap)
