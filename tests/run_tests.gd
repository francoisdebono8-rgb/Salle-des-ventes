extends SceneTree
## Lance tous les tests de tests/unit. Sortie non nulle si un test échoue (pour la CI).
## godot --headless --path . -s tests/run_tests.gd

func _init() -> void:
	var total := 0
	var failed: Array[String] = []
	var files := Array(DirAccess.get_files_at("res://tests/unit"))
	files.sort()
	for f in files:
		if not (f.begins_with("test_") and f.ends_with(".gd")):
			continue
		var tc: TestCase = load("res://tests/unit/" + f).new()
		for m in tc.get_method_list():
			if String(m.name).begins_with("test_"):
				total += 1
				tc._current = "%s.%s" % [f.get_basename(), m.name]
				tc.call(m.name)
		failed.append_array(tc.failures)
	for msg in failed:
		printerr("ÉCHEC  " + msg)
	print("%d tests, %d échec(s)." % [total, failed.size()])
	quit(1 if failed.size() > 0 else 0)
