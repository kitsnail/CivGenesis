extends SceneTree

func _initialize() -> void:
	var filter := ""
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		filter = args[0]
	var passed := 0
	var failed := 0
	for path in _find_tests("res://tests/unit"):
		var script = load(path)
		if script == null or not script.can_instantiate():
			print("FAIL ", path, " -> script failed to load")
			failed += 1
			continue
		for m in script.get_script_method_list():
			var test_name: String = m["name"]
			if not test_name.begins_with("test_"):
				continue
			var full := "%s::%s" % [path, test_name]
			if filter != "" and not full.contains(filter):
				continue
			var inst = script.new()
			inst.run_test(test_name)
			if inst.failures.is_empty() and inst.assertions > 0:
				passed += 1
				print("PASS ", full)
			else:
				failed += 1
				if inst.assertions == 0:
					print("FAIL ", full, " -> no assertions ran")
				for f in inst.failures:
					print("FAIL ", full, " -> ", f)
	if passed + failed == 0:
		print("FAIL no tests matched filter <%s>" % filter)
		failed = 1
	print("RESULT passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)

func _find_tests(dir_path: String) -> Array[String]:
	var out: Array[String] = []
	for f in DirAccess.get_files_at(dir_path):
		if f.begins_with("test_") and f.ends_with(".gd"):
			out.append(dir_path + "/" + f)
	out.sort()
	return out
