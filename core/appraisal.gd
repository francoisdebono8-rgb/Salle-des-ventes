class_name Appraisal
extends RefCounted
## Jeudi : l'expert tranche. Vrai ou faux, et la valeur réelle.

static func run(s: RunState) -> Array[Dictionary]:
	var ev: Array[Dictionary] = []
	# Faux repérés : lots inspectés où un défaut a été trouvé, et que le joueur n'a pas achetés.
	for l in s.lots:
		if l.is_fake and not l.found_defects.is_empty() and l.sold_to != &"player":
			s.fakes_spotted += 1
			ev.append({"type": "fake_avoided", "uid": l.uid})
	for l in s.collection:
		if l.appraised:
			continue
		l.appraised = true
		if l.is_fake:
			s.fakes_bought += 1
		ev.append({"type": "appraised", "uid": l.uid, "is_fake": l.is_fake,
			"true_value": l.true_value, "price_paid": l.price_paid,
			"delta": l.true_value - l.price_paid})
	s.lots.clear()
	return ev
