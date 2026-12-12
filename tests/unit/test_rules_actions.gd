extends TestCase

var data := GameData.load_from_dir("res://data")


func _game() -> Game:
	return Game.new_game(data, 1)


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


func test_base_values() -> void:
	var g := _game()
	assert_eq(Rules.housing(g), Rules.BASE_HOUSING)
	assert_eq(Rules.storage(g, "food"), Rules.BASE_STORAGE)
	assert_eq(Rules.territory_radius(g), 2)
	assert_eq(Rules.territory_cells(g).size(), 19)
	assert_eq(Rules.available_jobs(g), ["gatherer"] as Array[String])
	assert_eq(Rules.available_buildings(g).size(), 0)
	assert_eq(Rules.settlement_limit(g), 1)


func test_effects_from_techs_and_buildings() -> void:
	var g := _game()
	g.techs.assign(["stone_tools", "foraging", "tribal_council"])
	assert_eq(Rules.job_multiplier(g, "gatherer"), 1.5)
	assert_eq(Rules.territory_radius(g), 3)
	g.buildings.append({"id": "granary", "x": 0, "y": 0})
	assert_eq(Rules.storage(g, "food"), Rules.BASE_STORAGE + 200.0)
	assert_eq(Rules.storage(g, "wood"), Rules.BASE_STORAGE)


func test_job_capacity_terrain_building_unlimited() -> void:
	var g := _game()
	var cells := Rules.territory_cells(g)
	var forest := g.map.count_terrain(cells, ["forest"])
	assert_eq(Rules.job_capacity(g, "woodcutter"), forest * 2)
	assert_eq(Rules.job_capacity(g, "elder"), Rules.UNLIMITED)
	assert_eq(Rules.job_capacity(g, "farmer"), 0)
	g.buildings.append({"id": "farm", "x": 0, "y": 0})
	assert_eq(Rules.job_capacity(g, "farmer"), 3)


func test_job_capacity_bonus_from_hunting_camp() -> void:
	var g := _game()
	g.techs.assign(["stone_tools", "hunting"])
	var base := Rules.job_capacity(g, "hunter")
	g.buildings.append({"id": "hunting_camp", "x": 0, "y": 0})
	assert_eq(Rules.job_capacity(g, "hunter"), base + 2)


func test_researchable_respects_prerequisites() -> void:
	var g := _game()
	var r := Rules.researchable_techs(g)
	assert_true(r.has("fire"))
	assert_true(not r.has("hunting"))
	g.techs.assign(["stone_tools"])
	assert_true(Rules.researchable_techs(g).has("hunting"))
	assert_true(not Rules.researchable_techs(g).has("stone_tools"), "unlocked techs are not researchable")


func test_production_includes_base_knowledge() -> void:
	var g := _game()
	var prod := Rules.production_per_tick(g)
	assert_eq(prod["knowledge"], 10 * Rules.KNOWLEDGE_PER_PERSON)
	assert_true(prod["food"] > 0.0)


func test_assign_job_requires_idle_workers() -> void:
	var g := _game()
	g.techs.assign(["stone_tools"])
	assert_eq(Actions.assign_job(g, "woodcutter", 1), "没有空闲的族人")
	assert_eq(Actions.assign_job(g, "gatherer", -2), "")
	assert_eq(Actions.assign_job(g, "woodcutter", 2), "")
	assert_eq(g.jobs["woodcutter"], 2)
	assert_eq(Actions.assign_job(g, "hunter", 1), "尚未掌握该职业")
	assert_eq(Actions.assign_job(g, "woodcutter", -5), "该职业人数不足")


func test_set_research() -> void:
	var g := _game()
	assert_eq(Actions.set_research(g, "hunting"), "无法研究该科技")
	assert_eq(Actions.set_research(g, "fire"), "")
	assert_eq(g.current_research, "fire")


func test_build_checks_and_pays_cost() -> void:
	var g := _game()
	var cell := g.territory_center
	assert_eq(Actions.build(g, "hut", cell), "尚未解锁该建筑")
	g.techs.assign(["stone_tools", "thatch_hut"])
	g.resources["wood"] = 5.0
	assert_eq(Actions.build(g, "hut", cell), "资源不足")
	g.resources["wood"] = 50.0
	assert_eq(Actions.build(g, "hut", cell), "")
	assert_eq(g.resources["wood"], 30.0)
	assert_eq(Rules.housing(g), Rules.BASE_HOUSING + 5)
	assert_eq(Actions.build(g, "hut", cell), "该地块已有建筑")


func test_build_outside_territory_and_limit() -> void:
	var g := _game()
	g.techs.assign(["fire"])
	g.resources["wood"] = 100.0
	assert_eq(Actions.build(g, "campfire", g.territory_center + Vector2i(10, 0)), "只能建在领地内")
	assert_eq(Actions.build(g, "campfire", g.territory_center), "")
	for c in Rules.territory_cells(g):
		if c != g.territory_center and Actions.can_build(g, "campfire", c) != "地形不适合":
			assert_eq(Actions.build(g, "campfire", c), "已达到数量上限")
			return


func test_settlement_limit_from_techs() -> void:
	var g := _game()
	assert_eq(Rules.settlement_limit(g), 1)
	g.techs.assign(["writing", "settlement"])
	assert_eq(Rules.settlement_limit(g), 2)
	g.techs.assign(["writing", "settlement", "city"])
	assert_eq(Rules.settlement_limit(g), 3)


func test_territory_union_of_settlements() -> void:
	var g := _game()
	g.techs.assign(["writing", "settlement"])
	g.resources["wood"] = 30.0
	g.resources["stone"] = 20.0
	var site := _find_settlement_site(g)
	assert_eq(Actions.found_settlement(g, site), "")
	var cells := Rules.territory_cells(g)
	assert_true(cells.size() > 19)
	assert_true(cells.has(g.territory_center))
	assert_true(cells.has(site))


func test_found_settlement_success_and_cost() -> void:
	var g := _game()
	g.techs.assign(["writing", "settlement"])
	g.resources["wood"] = 30.0
	g.resources["stone"] = 20.0
	assert_eq(Rules.sum_effect_entry(g, "settlement_cost", "wood"), 30.0)
	assert_eq(Rules.sum_effect_entry(g, "settlement_cost", "stone"), 20.0)
	var site := _find_settlement_site(g)
	assert_eq(Actions.found_settlement(g, site), "")
	assert_eq(g.settlements.size(), 2)
	assert_eq(g.settlements[1]["id"], "settlement_1")
	assert_eq(g.resources["wood"], 0.0)
	assert_eq(g.resources["stone"], 0.0)


func test_found_settlement_limit() -> void:
	var g := _game()
	assert_eq(Actions.found_settlement(g, g.territory_center), "聚落数量已达上限")


func test_found_settlement_requires_distance_four() -> void:
	var g := _game()
	g.techs.assign(["writing", "settlement"])
	g.resources["wood"] = 30.0
	g.resources["stone"] = 20.0
	assert_eq(Actions.found_settlement(g, g.territory_center), "新聚落必须距已有聚落恰好 4 格")


func test_found_settlement_land_and_building_checks() -> void:
	var g := _game()
	g.techs.assign(["writing", "settlement"])
	g.resources["wood"] = 30.0
	g.resources["stone"] = 20.0
	var water := Vector2i(-1, -1)
	for y in g.map.height:
		for x in g.map.width:
			var c := Vector2i(x, y)
			if not g.map.is_land(c):
				water = c
				break
		if water.x >= 0:
			break
	assert_eq(Actions.found_settlement(g, water), "只能在陆地上建立聚落")
	g.buildings.append({"id": "campfire", "x": g.territory_center.x, "y": g.territory_center.y})
	assert_eq(Actions.found_settlement(g, g.territory_center), "该地块已有建筑")


func test_unknown_job_capacity_bonus_detected() -> void:
	var raw := {
		"terrain": {"terrains": [{"id": "plains", "land": true}]},
		"eras": {"eras": [{"id": "e1", "years_per_tick": 10, "advance_tech": "a"}], "start_year": -100, "victory_tech": "b"},
		"jobs": {"jobs": [{"id": "gatherer", "produces": {"food": 1.0}, "terrains": ["plains"], "workers_per_tile": 2}], "start_jobs": ["gatherer"]},
		"buildings": {"buildings": [{"id": "hut", "cost": {"wood": 1}, "terrains": ["plains"], "effects": {"housing": 5}}]},
		"techs": {"techs": [
			{"id": "a", "era": "e1", "cost": 10, "requires": []},
			{"id": "b", "era": "e1", "cost": 10, "requires": ["a"], "effects": {"unlock_buildings": ["hut"], "job_capacity_bonus": {"nope": 2}}},
		]},
		"events": {"events": []},
	}
	var d := GameData.from_raw(raw)
	assert_true(str(d.errors).contains("job_capacity_bonus for unknown job nope"), str(d.errors))
