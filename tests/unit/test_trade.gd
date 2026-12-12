extends TestCase

var data := GameData.load_from_dir("res://data")


func _game() -> Game:
	return Game.new_game(data, 1)


func _find_site(g: Game) -> Vector2i:
	var home := Vector2i(int(g.settlements[0]["x"]), int(g.settlements[0]["y"]))
	for y in g.map.height:
		for x in g.map.width:
			var cell := Vector2i(x, y)
			if g.map.is_land(cell) and HexMath.distance(home, cell) == 4:
				return cell
	return Vector2i(-1, -1)


func _two_connected_settlements(g: Game) -> void:
	var home := Vector2i(int(g.settlements[0]["x"]), int(g.settlements[0]["y"]))
	var site := _find_site(g)
	g.settlements.append({"id": "settlement_1", "x": site.x, "y": site.y})
	for c in Rules.road_path(g, home, site):
		g.buildings.append({"id": "road", "x": c.x, "y": c.y})


func test_trade_income_zero_without_roads() -> void:
	var g := _game()
	var home := Vector2i(int(g.settlements[0]["x"]), int(g.settlements[0]["y"]))
	var site := _find_site(g)
	g.settlements.append({"id": "settlement_1", "x": site.x, "y": site.y})
	var income := Rules.trade_income(g)
	assert_eq(income["food"], 0.0)
	assert_eq(income["wood"], 0.0)


func test_trade_income_bonus_stack() -> void:
	var g := _game()
	_two_connected_settlements(g)
	g.techs.assign(["trade"])
	g.buildings.append({"id": "market", "x": 0, "y": 0})
	var income := Rules.trade_income(g)
	assert_eq(income["food"], 3.5)
	assert_eq(income["wood"], 1.75)


func test_production_includes_trade() -> void:
	var g := _game()
	g.jobs = {}
	_two_connected_settlements(g)
	var prod := Rules.production_per_tick(g)
	assert_eq(prod["food"], 2.0)
	assert_eq(prod["wood"], 1.0)
	g.techs.assign(["trade"])
	prod = Rules.production_per_tick(g)
	assert_eq(prod["food"], 3.0)
	assert_eq(prod["wood"], 1.5)
