extends TestCase

var data := GameData.load_from_dir("res://data")


func _make(seed: int) -> WorldMap:
	var m := WorldMap.new(data, 64, 40, seed)
	m.generate()
	return m


func test_same_seed_same_map() -> void:
	assert_eq(_make(42).tiles, _make(42).tiles)


func test_different_seed_different_map() -> void:
	assert_true(_make(1).tiles != _make(2).tiles)


func test_map_has_all_major_terrains() -> void:
	for seed in [1, 2, 3, 4, 5]:
		var m := _make(seed)
		var all := m.cells_in_radius(Vector2i(32, 20), 100)
		for t in ["ocean", "plains", "forest", "hills", "mountain", "river"]:
			assert_true(m.count_terrain(all, [t]) > 0, "seed %d missing %s" % [seed, t])


func test_map_edges_are_water() -> void:
	var m := _make(3)
	for x in m.width:
		assert_true(not m.is_land(Vector2i(x, 0)), "top edge %d" % x)


func test_cells_in_radius_count() -> void:
	var m := _make(1)
	assert_eq(m.cells_in_radius(Vector2i(30, 20), 1).size(), 7)
	assert_eq(m.cells_in_radius(Vector2i(30, 20), 2).size(), 19)


func test_start_cell_is_land_near_water() -> void:
	for seed in [1, 2, 3, 4, 5]:
		var m := _make(seed)
		var s := m.find_start_cell()
		assert_true(["plains", "grassland"].has(m.get_terrain(s)), "seed %d start %s" % [seed, m.get_terrain(s)])
