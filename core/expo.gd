class_name Expo
extends RefCounted
## Mardi, l'exposition : 30 secondes pour promener les outils sur les toiles.
## Chaque défaut est un point de la toile qu'un seul outil révèle. Cliquer dessus
## avec cet outil pose le tampon FAUX. Ailleurs, ou avec un autre outil : rien.

const TEXT := {
	"signature": "Signature repeinte : le trait repasse deux fois.",
	"craquelures": "Craquelures trop régulières, cuites au four.",
	"toile_neuve": "Sous l'UV, la toile est d'un blanc trop vif : elle est neuve.",
	"retouche": "Une tache reste noire sous l'UV : on a repeint par-dessus.",
	"dessin_dessous": "La radio montre un autre tableau dessous.",
	"pigment": "Blanc de titane : ce pigment n'existait pas à cette date.",
}

static func apply(r: Rules, s: RunState, a: Dictionary) -> Array[Dictionary]:
	match a.type:
		"probe":
			return _probe(r, s, a)
		"expo_tick":
			s.expo_time = maxf(0.0, s.expo_time - float(a.get("dt", 0.0)))
			if s.expo_time <= 0.0:
				return close(r, s)
			return []
		"end_expo":
			return close(r, s)
	return r._no("action_inconnue")

static func _probe(r: Rules, s: RunState, a: Dictionary) -> Array[Dictionary]:
	var i: int = a.get("lot", -1)
	if i < 0 or i >= s.lots.size(): return r._no("pas_de_lot")
	var tool: String = a.get("tool", "")
	if not r.tool_allowed(s, tool): return r._no("outil_indisponible")
	var lot: Dictionary = s.lots[i]
	lot.looked = true
	var p := Vector2(float(a.get("x", -1.0)), float(a.get("y", -1.0)))
	var hr := r.hit_radius(s)
	for d in lot.defects:
		if d.tool == tool and not d.found and p.distance_to(Vector2(d.x, d.y)) <= hr:
			d.found = true
			var first: bool = not lot.marked
			lot.marked = true
			if first:
				s.stats.fakes_found += 1
			return [{"type": "fake_found", "lot": i, "kind": d.kind, "text": TEXT.get(d.kind, ""),
				"first": first, "x": d.x, "y": d.y}]
	return [{"type": "probe_miss", "lot": i}]

static func close(r: Rules, s: RunState) -> Array[Dictionary]:
	s.expo_time = 0.0
	s.phase = "vente"
	s.sale_index = 0
	var ev: Array[Dictionary] = [{"type": "expo_closed"}]
	ev.append_array(Sale.open_lot(r, s))
	return ev

## Ce que montre la lampe d'un outil (pour l'affichage) : les défauts de ce lot que l'outil révèle.
static func visible_defects(s: RunState, lot_index: int, tool: String) -> Array:
	if lot_index < 0 or lot_index >= s.lots.size():
		return []
	return s.lots[lot_index].defects.filter(func(d): return d.tool == tool)
