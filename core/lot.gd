class_name Lot
extends RefCounted
## Un lot de la vente : une toile, vraie ou fausse. Le joueur ne voit que ce que
## ses outils lui ont révélé.

var uid: int = 0
var painting: PaintingData
var is_fake: bool = false
var forger_id: StringName = &""
var forger_quality: int = 0
var defects: Array[StringName] = []
var estimate: int = 0          ## ce qu'annonce le catalogue
var true_value: int = 0        ## ce que vaut réellement le lot (connu à l'expertise)
var selected: bool = false     ## coché au catalogue
var inspected_tools: Array[StringName] = []
var found_defects: Array[StringName] = []
var sold_to: StringName = &""  ## "player", id du rival, ou "" (invendu)
var price_paid: int = 0
var appraised: bool = false

func used_tool(tool: StringName) -> bool:
	return inspected_tools.has(tool)

func to_dict() -> Dictionary:
	return {
		"uid": uid, "painting": String(painting.id) if painting else "",
		"is_fake": is_fake, "forger_id": String(forger_id), "forger_quality": forger_quality,
		"defects": defects.map(func(d): return String(d)),
		"estimate": estimate, "true_value": true_value, "selected": selected,
		"inspected_tools": inspected_tools.map(func(d): return String(d)),
		"found_defects": found_defects.map(func(d): return String(d)),
		"sold_to": String(sold_to), "price_paid": price_paid, "appraised": appraised,
	}

static func from_dict(d: Dictionary, db: ContentDB) -> Lot:
	var l := Lot.new()
	l.uid = int(d.uid)
	l.painting = db.painting(StringName(d.painting))
	l.is_fake = d.is_fake
	l.forger_id = StringName(d.forger_id)
	l.forger_quality = int(d.forger_quality)
	for x in d.defects: l.defects.append(StringName(x))
	l.estimate = int(d.estimate)
	l.true_value = int(d.true_value)
	l.selected = d.selected
	for x in d.inspected_tools: l.inspected_tools.append(StringName(x))
	for x in d.found_defects: l.found_defects.append(StringName(x))
	l.sold_to = StringName(d.sold_to)
	l.price_paid = int(d.price_paid)
	l.appraised = d.appraised
	return l
