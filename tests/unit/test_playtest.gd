extends TestCase

func _tool() -> GDScript:
	return load("res://tools/playtest.gd")


func test_parse_seeds_range_and_list() -> void:
	var tool := _tool()
	assert_eq(tool.call("parse_seeds", "1-3"), [1, 2, 3] as Array[int])
	assert_eq(tool.call("parse_seeds", "2,5,7"), [2, 5, 7] as Array[int])


func test_report_contains_threshold_table() -> void:
	var tool := _tool()
	var data := GameData.load_from_dir("res://data")
	var records: Array = []
	for seed in [1, 2]:
		records.append(tool.call("run_seed", data, seed, "balanced"))
	var strategies: Array[String] = ["balanced"]
	var report: String = tool.call("build_report", records, strategies)
	assert_true(report.contains("Q1"))
	assert_true(report.contains("Q3"))
	assert_true(report.contains("不变量违例明细"))
