class_name TestCase
extends RefCounted
## Mini-framework de test sans dépendance (en attendant GdUnit4).
## Chaque méthode qui commence par test_ est un test.

var failures: Array[String] = []
var _current := ""

func check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append("%s : %s" % [_current, msg])

func eq(a, b, msg := "") -> void:
	check(a == b, "%s (attendu %s, obtenu %s)" % [msg, str(b), str(a)])

func make_rules() -> Rules:
	return Rules.new(ContentDB.load_from("res://data"), Balance.new())
