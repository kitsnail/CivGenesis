extends TestCase

var data := GameData.load_from_dir("res://data")


func _find_settlement_site(g: Game) -> Vector2i:
	var home := Vector2i(int(g.settlements[0]["x"]), int(g.settlements[0]["y"]))
	for y in g.map.height:
		for x in g.map.width:
			var cell := Vector2i(x, y)
			if g.map.is_land(cell) and HexMath.distance(home, cell) == 4:
				var blocked := false
				for b in g.buildings:
					if b["x"] == cell.x and b["y"] == cell.y:
						blocked = true
						break
				if not blocked:
					return cell
	return Vector2i(-1, -1)


func test_new_game_initial_state() -> void:
	var g := Game.new_game(data, 1)
	assert_eq(g.population, 10)
	assert_eq(g.era, "primitive")
	assert_eq(g.year, -12000)
	assert_eq(g.jobs, {"gatherer": 10})
	assert_eq(g.idle_workers(), 0)
	assert_eq(g.territory_center, g.map.find_start_cell())
	assert_eq(g.log_lines.size(), 1)


func test_new_game_has_home_settlement() -> void:
	var g := Game.new_game(data, 1)
	assert_eq(g.settlements.size(), 1)
	assert_eq(g.settlements[0]["id"], "home")
	assert_eq(g.settlements[0]["x"], g.territory_center.x)
	assert_eq(g.settlements[0]["y"], g.territory_center.y)
	assert_eq(g.great_people.size(), 0)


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


func test_round_trip_preserves_settlements_and_great_people() -> void:
	var g := Game.new_game(data, 3)
	g.techs.assign(["writing", "settlement"])
	g.resources["wood"] = 30.0
	g.resources["stone"] = 20.0
	var site := _find_settlement_site(g)
	assert_eq(Actions.found_settlement(g, site), "")
	g.great_people.append("architect")
	var copy := Game.from_dict(data, g.to_dict())
	assert_eq(copy.to_dict(), g.to_dict())
	assert_eq(copy.settlements.size(), 2)
	assert_eq(copy.great_people, ["architect"] as Array[String])


func test_from_dict_old_save_defaults_home() -> void:
	var g := Game.new_game(data, 3)
	var d := g.to_dict()
	d.erase("settlements")
	d.erase("great_people")
	var copy := Game.from_dict(data, d)
	assert_eq(copy.settlements.size(), 1)
	assert_eq(copy.settlements[0]["id"], "home")
	assert_eq(copy.settlements[0]["x"], copy.territory_center.x)
	assert_eq(copy.settlements[0]["y"], copy.territory_center.y)
	assert_eq(copy.great_people.size(), 0)
