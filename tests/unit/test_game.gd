extends TestCase

var data := GameData.load_from_dir("res://data")


func test_new_game_initial_state() -> void:
	var g := Game.new_game(data, 1)
	assert_eq(g.population, 10)
	assert_eq(g.era, "primitive")
	assert_eq(g.year, -12000)
	assert_eq(g.jobs, {"gatherer": 10})
	assert_eq(g.idle_workers(), 0)
	assert_eq(g.territory_center, g.map.find_start_cell())
	assert_eq(g.log_lines.size(), 1)


func test_format_year() -> void:
	assert_eq(Game.format_year(-12000), "公元前 12000 年")
	assert_eq(Game.format_year(1900), "公元 1900 年")


func test_log_is_capped() -> void:
	var g := Game.new_game(data, 1)
	for i in 80:
		g.add_log("line %d" % i)
	assert_eq(g.log_lines.size(), Game.LOG_LIMIT)
	assert_true(g.log_lines[-1].ends_with("line 79"))


func test_dict_round_trip_in_memory() -> void:
	var g := Game.new_game(data, 3)
	g.techs.assign(["fire"])
	g.buildings.append({"id": "campfire", "x": 1, "y": 2})
	g.stats["hunt_total"] = 12.5
	g.rng.randf()
	var copy := Game.from_dict(data, g.to_dict())
	assert_eq(copy.to_dict(), g.to_dict())
	assert_eq(copy.map.tiles, g.map.tiles)
	assert_eq(copy.rng.randf(), g.rng.randf(), "rng state restored")
