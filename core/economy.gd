class_name Economy
extends RefCounted
## Dimanche : Vautrin passe. La traite grossit chaque semaine.
## Ce qui reste après paiement rapporte un intérêt (récompense de l'épargne).

static func due(s: RunState, bal: Balance) -> int:
	return bal.payment_for_week(s.week)

static func pay(s: RunState, bal: Balance) -> Array[Dictionary]:
	var amount := due(s, bal)
	if s.money < amount:
		s.day = RunState.Day.BANKRUPT
		return [{"type": "bankrupt", "week": s.week, "money": s.money, "due": amount,
			"carnet_points": carnet_points(s)}]
	s.money -= amount
	var ev: Array[Dictionary] = [{"type": "debt_paid", "amount": amount, "money": s.money}]
	var interest := bal.interest_for(s.money)
	if interest > 0:
		s.money += interest
		ev.append({"type": "interest", "amount": interest, "money": s.money})
	return ev

## Monnaie permanente gagnée en fin de partie (méta-progression).
static func carnet_points(s: RunState) -> int:
	return (s.week - 1) * 2 + s.fakes_spotted + int(s.best_sale / 5000)
