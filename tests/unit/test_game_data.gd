extends TestCase


func _raw_minimal() -> Dictionary:
	return {
		"terrain": {"terrains": [{"id": "plains", "land": true}]},
		"eras": {"eras": [{"id": "e1", "years_per_tick": 10, "advance_tech": "a"}], "start_year": -100, "victory_tech": "b"},
		"jobs": {"jobs": [{"id": "gatherer", "produces": {"food": 1.0}, "terrains": ["plains"], "workers_per_tile": 2}], "start_jobs": ["gatherer"]},
		"buildings": {"buildings": [{"id": "hut", "cost": {"wood": 1}, "terrains": ["plains"], "effects": {"housing": 5}}]},
		"techs": {"techs": [
			{"id": "a", "era": "e1", "cost": 10, "requires": []},
			{"id": "b", "era": "e1", "cost": 10, "requires": ["a"], "effects": {"unlock_buildings": ["hut"]}},
		]},
		"events": {"events": []},
	}


func test_real_data_is_valid() -> void:
	var d := GameData.load_from_dir("res://data")
	assert_eq(d.errors.size(), 0, str(d.errors))
	assert_true(d.techs.size() >= 28, "expected >= 28 techs")
	assert_true(d.techs.has(d.victory_tech))
	assert_eq(d.eras.size(), 3)
	assert_eq(d.victory_tech, "bronze_city")
	assert_true(d.techs.has("bronze_city"))


func test_real_great_people_loaded() -> void:
	var d := GameData.load_from_dir("res://data")
	assert_eq(d.great_people.size(), 2)
	assert_eq(d.great_people_order, ["architect", "merchant"] as Array[String])
	assert_true(d.great_people["architect"]["unlock_tech"] == "great_people")
	assert_true(d.great_people["merchant"]["unlock_tech"] == "trade")


func test_minimal_raw_is_valid() -> void:
	var d := GameData.from_raw(_raw_minimal())
	assert_eq(d.errors.size(), 0, str(d.errors))
	assert_eq(d.terrain_index["plains"], 0)
	assert_eq(d.tech_order, ["a", "b"] as Array[String])
	assert_eq(d.great_people.size(), 0)


func test_unknown_prerequisite_detected() -> void:
	var raw := _raw_minimal()
	raw["techs"]["techs"][1]["requires"] = ["nope"]
	var d := GameData.from_raw(raw)
	assert_true(str(d.errors).contains("unknown prerequisite nope"), str(d.errors))


func test_cycle_detected() -> void:
	var raw := _raw_minimal()
	raw["techs"]["techs"][0]["requires"] = ["b"]
	var d := GameData.from_raw(raw)
	assert_true(str(d.errors).contains("cycle"), str(d.errors))


func test_unknown_unlock_detected() -> void:
	var raw := _raw_minimal()
	raw["techs"]["techs"][1]["effects"] = {"unlock_buildings": ["castle"]}
	var d := GameData.from_raw(raw)
	assert_true(str(d.errors).contains("unknown building castle"), str(d.errors))


func test_unknown_great_people_unlock_detected() -> void:
	var raw := _raw_minimal()
	raw["great_people"] = {"great_people": [
		{"id": "gp", "name": "gp", "unlock_tech": "nope", "effects": {}},
	]}
	var d := GameData.from_raw(raw)
	assert_true(str(d.errors).contains("unknown unlock_tech nope"), str(d.errors))


func test_unknown_great_people_job_bonus_detected() -> void:
	var raw := _raw_minimal()
	raw["great_people"] = {"great_people": [
		{"id": "gp", "name": "gp", "unlock_tech": "a", "effects": {"job_bonus": {"nope": 1}}},
	]}
	var d := GameData.from_raw(raw)
	assert_true(str(d.errors).contains("job_bonus for unknown job nope"), str(d.errors))


func test_invalid_settlement_cost_resource_detected() -> void:
	var raw := _raw_minimal()
	raw["techs"]["techs"][1]["effects"] = {"settlement_cost": {"gold": 1}}
	var d := GameData.from_raw(raw)
	assert_true(str(d.errors).contains("unknown resource gold"), str(d.errors))


func test_negative_trade_bonus_detected() -> void:
	var raw := _raw_minimal()
	raw["techs"]["techs"][1]["effects"] = {"trade_bonus": -0.5}
	var d := GameData.from_raw(raw)
	assert_true(str(d.errors).contains("trade_bonus must be >= 0"), str(d.errors))
