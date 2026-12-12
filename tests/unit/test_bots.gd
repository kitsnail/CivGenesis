extends TestCase

var data := GameData.load_from_dir("res://data")


func _find_road_site(g: Game) -> Vector2i:
	var home := Vector2i(int(g.settlements[0]["x"]), int(g.settlements[0]["y"]))
	for y in g.map.height:
		for x in g.map.width:
			var cell := Vector2i(x, y)
			if not g.map.is_land(cell) or HexMath.distance(home, cell) != 4:
				continue
			var path := Rules.road_path(g, home, cell)
			var ok := true
			for c in path:
				if not ["plains", "grassland", "hills"].has(g.map.get_terrain(c)):
					ok = false
					break
			if ok:
				return cell
	return Vector2i(-1, -1)


func test_balanced_bot_wraps_auto_player() -> void:
	var g := Game.new_game(data, 1)
	var bot := BalancedBot.new()
	bot.play_turn(g)
	assert_true(g.current_research != "")
	assert_true(g.workers_assigned() <= g.population)


func test_expand_bot_respects_invariants() -> void:
	var g := Game.new_game(data, 1)
	var bot := ExpandBot.new()
	for i in 80:
		bot.play_turn(g)
		Simulation.tick(g)
	assert_true(g.population >= 2)
	assert_true(g.workers_assigned() <= g.population)
	for res in g.resources:
		assert_true(g.resources[res] >= 0.0 and g.resources[res] <= Rules.storage(g, res))


func test_expand_bot_prefers_housing() -> void:
	var g := Game.new_game(data, 1)
	g.techs.assign(["fire", "stone_tools", "thatch_hut"])
	g.resources["wood"] = 100.0
	var bot := ExpandBot.new()
	for i in 10:
		bot.play_turn(g)
	assert_true(Rules.count_buildings(g, "hut") > 0)


func test_hoard_bot_builds_granary() -> void:
	var g := Game.new_game(data, 1)
	g.techs.assign(["fire", "stone_tools", "agriculture", "pottery"])
	g.resources["wood"] = 100.0
	g.resources["stone"] = 100.0
	var bot := HoardBot.new()
	for i in 10:
		bot.play_turn(g)
	assert_true(Rules.count_buildings(g, "granary") > 0)


func test_random_bot_is_deterministic_and_independent() -> void:
	var a := Game.new_game(data, 1)
	var b := Game.new_game(data, 1)
	var ba := RandomBot.new(1)
	var bb := RandomBot.new(1)
	var rng_before := a.rng.state
	ba.play_turn(a)
	assert_eq(a.rng.state, rng_before, "random bot must not use game.rng")
	bb.play_turn(b)
	for i in 50:
		ba.play_turn(a)
		Simulation.tick(a)
		bb.play_turn(b)
		Simulation.tick(b)
	assert_eq(a.to_dict(), b.to_dict())


func test_expand_bot_keeps_food_gap() -> void:
	var g := Game.new_game(data, 1)
	var bot := ExpandBot.new()
	bot.play_turn(g)
	assert_true(Rules.production_per_tick(g)["food"] < Rules.food_consumption(g))


func test_auto_player_founds_settlement() -> void:
	var g := Game.new_game(data, 1)
	g.techs.assign(["writing", "settlement"])
	g.resources["wood"] = 30.0
	g.resources["stone"] = 20.0
	AutoPlayer.play_turn(g)
	assert_eq(g.settlements.size(), 2)


func test_auto_player_builds_road_between_settlements() -> void:
	var g := Game.new_game(data, 2)
	g.techs.assign(["writing", "settlement", "roads"])
	g.resources["wood"] = 100.0
	g.resources["stone"] = 100.0
	var site := _find_road_site(g)
	assert_true(site.x >= 0, "no suitable road site")
	g.settlements.append({"id": "settlement_1", "x": site.x, "y": site.y})
	for i in 10:
		AutoPlayer.play_turn(g)
		Simulation.tick(g)
	assert_true(Rules.connected_settlement_pairs(g) >= 1)


func test_expand_bot_research_order_includes_settlement() -> void:
	var g := Game.new_game(data, 1)
	g.techs.assign(["writing", "quarrying", "bronze_working"])
	var bot := ExpandBot.new()
	bot.play_turn(g)
	assert_eq(g.current_research, "settlement")


func test_hoard_bot_research_order_includes_trade() -> void:
	var g := Game.new_game(data, 1)
	g.techs.assign(["writing", "quarrying", "settlement", "bronze_working", "roads", "city"])
	var bot := HoardBot.new()
	bot.play_turn(g)
	assert_eq(g.current_research, "trade")


func test_random_bot_keeps_settlements_invariant() -> void:
	var g := Game.new_game(data, 1)
	var bot := RandomBot.new(1)
	for i in 100:
		bot.play_turn(g)
		Simulation.tick(g)
		assert_true(g.settlements.size() >= 1)
		var seen := {}
		for gp in g.great_people:
			assert_true(not seen.has(gp))
			seen[gp] = true
