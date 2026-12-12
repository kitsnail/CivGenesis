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
	var report: String = tool.call("build_report", records, strategies, data.eras.size())
	assert_true(report.contains("Q1"))
	assert_true(report.contains("Q3"))
	assert_true(report.contains("不变量违例明细"))


func test_report_contains_m2_fields() -> void:
	var tool := _tool()
	var data := GameData.load_from_dir("res://data")
	var records: Array = []
	for seed in [1, 2]:
		records.append(tool.call("run_seed", data, seed, "balanced"))
	var strategies: Array[String] = ["balanced"]
	var report: String = tool.call("build_report", records, strategies, data.eras.size())
	assert_true(report.contains("聚落"), report)
	assert_true(report.contains("道路"), report)
	assert_true(report.contains("连通对"), report)
	assert_true(report.contains("伟人"), report)
	assert_true(report.contains("Q9"))
	assert_true(report.contains("15–30 分钟"), report)
	assert_true(report.contains("≤0.67"), report)


func test_run_seed_records_settlements_and_great_people() -> void:
	var tool := _tool()
	var data := GameData.load_from_dir("res://data")
	var rec: Dictionary = tool.call("run_seed", data, 1, "balanced")
	assert_true(int(rec["settlements"]) >= 1)
	assert_true(int(rec["road_cells"]) >= 0)
	assert_true(int(rec["connected_pairs"]) >= 0)
	assert_true(rec["great_people"] is Array)
	assert_true(rec["violations"].is_empty(), str(rec["violations"]))
