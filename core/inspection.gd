class_name Inspection
extends RefCounted
## Mardi : chaque outil utilisé sur un lot coûte une action et révèle les défauts
## qu'il sait voir. Aucun hasard ici : l'outil voit ou ne voit pas.

static func use_tool(s: RunState, uid: int, tool: StringName) -> Array[Dictionary]:
	var lot := s.find_lot(uid)
	if lot == null or not lot.selected:
		return [{"type": "rejected", "reason": "lot_inconnu"}]
	if not s.tools.has(tool):
		return [{"type": "rejected", "reason": "outil_manquant", "tool": tool}]
	if lot.used_tool(tool):
		return [{"type": "rejected", "reason": "deja_inspecte"}]
	if s.inspection_left <= 0:
		return [{"type": "rejected", "reason": "plus_de_temps"}]
	s.inspection_left -= 1
	lot.inspected_tools.append(tool)
	var found: Array[StringName] = []
	for d in lot.defects:
		if Defects.tool_for(d) == tool:
			found.append(d)
			if not lot.found_defects.has(d):
				lot.found_defects.append(d)
	var ev: Array[Dictionary] = [{"type": "tool_used", "uid": uid, "tool": tool, "left": s.inspection_left}]
	if found.is_empty():
		ev.append({"type": "clue_none", "uid": uid, "tool": tool})
	else:
		for d in found:
			ev.append({"type": "clue_found", "uid": uid, "tool": tool, "defect": d, "text": Defects.TEXT[d]})
	return ev
