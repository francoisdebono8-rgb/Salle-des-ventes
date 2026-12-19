class_name Defects
extends RefCounted
## Le cœur anti-hasard : chaque défaut de faux se voit avec UN outil précis.
## Le joueur qui inspecte avec le bon outil sait. Celui qui n'inspecte pas parie.

const TOOL_FOR := {
	&"signature": &"loupe",
	&"craquelures": &"loupe",
	&"toile_neuve": &"uv",
	&"retouche": &"uv",
	&"dessin_dessous": &"radio",
	&"pigment": &"radio",
}

const TEXT := {
	&"signature": "La signature hésite : le trait repasse deux fois.",
	&"craquelures": "Les craquelures sont trop régulières, comme cuites au four.",
	&"toile_neuve": "Sous l'UV, la toile renvoie un blanc trop vif : elle est récente.",
	&"retouche": "L'UV révèle des taches sombres : on a repeint par-dessus.",
	&"dessin_dessous": "La radio montre un autre tableau dessous.",
	&"pigment": "Blanc de titane : ce pigment n'existait pas à cette date.",
}

const TOOLS: Array[StringName] = [&"loupe", &"uv", &"radio"]

static func tool_for(defect: StringName) -> StringName:
	return TOOL_FOR.get(defect, &"loupe")
