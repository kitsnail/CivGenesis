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


func _add_second_settlement(g: Game, site: Vector2i) -> void:
	g.settlements.append({"id": "settlement_1", "x": site.x, "y": site.y})


func _pave(g: Game, path: Array[Vector2i]) -> void:
	for c in path:
		g.buildings.append({"id": "road", "x": c.x, "y": c.y})


func test_road_cells_uses_data_field() -> void:
	var g := _game()
	var home := g.territory_center
	g.buildings.append({"id": "road", "x": home.x, "y": home.y})
	g.buildings.append({"id": "campfire", "x": home.x + 1, "y": home.y})
	var roads := Rules.road_cells(g)
	assert_eq(roads.size(), 1)
	assert_true(roads.has(home))


func test_road_connected_requires_intermediate_roads() -> void:
	var g := _game()
	var home := Vector2i(int(g.settlements[0]["x"]), int(g.settlements[0]["y"]))
	var site := _find_site(g)
	_add_second_settlement(g, site)
	assert_true(not Rules.road_connected(g, home, site))
	var path := Rules.road_path(g, home, site)
	assert_eq(path.size(), 5)
	_pave(g, path)
	assert_true(Rules.road_connected(g, home, site))


func test_connected_settlement_pairs() -> void:
	var g := _game()
	var home := Vector2i(int(g.settlements[0]["x"]), int(g.settlements[0]["y"]))
	var site := _find_site(g)
	_add_second_settlement(g, site)
	assert_eq(Rules.connected_settlement_pairs(g), 0)
	_pave(g, Rules.road_path(g, home, site))
	assert_eq(Rules.connected_settlement_pairs(g), 1)


func test_road_path_is_shortest_and_adjacent() -> void:
	var g := _game()
	var home := Vector2i(int(g.settlements[0]["x"]), int(g.settlements[0]["y"]))
	var site := _find_site(g)
	var path := Rules.road_path(g, home, site)
	assert_eq(path.size(), 5)
	assert_eq(path[0], home)
	assert_eq(path[4], site)
	for i in range(1, path.size()):
		assert_eq(HexMath.distance(path[i - 1], path[i]), 1)
