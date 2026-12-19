class_name Shop
extends RefCounted
## Samedi : les Puces de Saint-Ouen. On y achète de quoi mieux voir et mieux vendre.
## Chaque objet se vend une fois par samedi ; un outil ou un cadre se garde toute la partie.

## Pourquoi un objet n'est pas achetable maintenant ("" = achetable).
static func block_reason(s: RunState, bal: Balance, item: ShopItem) -> String:
	if s.shop_bought.has(item.id):
		return "deja_achete"
	match item.kind:
		ShopItem.Kind.TOOL:
			if s.tools.has(item.tool):
				return "deja_possede"
		ShopItem.Kind.FRAME:
			if s.frames >= bal.frames_max:
				return "galerie_pleine"
	if s.money < item.price:
		return "pas_assez_d_argent"
	return ""

static func buy(s: RunState, db: ContentDB, bal: Balance, id: StringName) -> Array[Dictionary]:
	var item: ShopItem = db.shop.get(id)
	if item == null:
		return [{"type": "rejected", "reason": "objet_inconnu"}]
	var why := block_reason(s, bal, item)
	if why != "":
		return [{"type": "rejected", "reason": why, "item": id}]
	s.money -= item.price
	s.shop_bought.append(id)
	match item.kind:
		ShopItem.Kind.TOOL:
			s.tools.append(item.tool)
		ShopItem.Kind.FRAME:
			s.frames += 1
			s.gallery.append(-1)
		ShopItem.Kind.INSPECTION:
			s.inspection_bonus += item.amount
	return [{"type": "bought", "item": id, "price": item.price},
		{"type": "money", "delta": -item.price, "total": s.money}]
