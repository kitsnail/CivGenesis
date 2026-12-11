extends TestCase


func test_neighbors_even_row() -> void:
	var n := HexMath.neighbors(Vector2i(2, 2))
	assert_eq(n.size(), 6)
	assert_true(n.has(Vector2i(1, 1)), "even row has up-left (-1,-1)")
	assert_true(n.has(Vector2i(2, 1)), "even row has up-right (0,-1)")


func test_neighbors_odd_row() -> void:
	var n := HexMath.neighbors(Vector2i(2, 3))
	assert_true(n.has(Vector2i(2, 2)), "odd row has up-left (0,-1)")
	assert_true(n.has(Vector2i(3, 2)), "odd row has up-right (+1,-1)")


func test_all_neighbors_have_distance_one() -> void:
	for cell in [Vector2i(5, 4), Vector2i(5, 5)]:
		for n in HexMath.neighbors(cell):
			assert_eq(HexMath.distance(cell, n), 1, "%s -> %s" % [cell, n])


func test_distance() -> void:
	assert_eq(HexMath.distance(Vector2i(0, 0), Vector2i(0, 0)), 0)
	assert_eq(HexMath.distance(Vector2i(0, 0), Vector2i(3, 0)), 3)
	assert_eq(HexMath.distance(Vector2i(0, 0), Vector2i(0, 4)), 4)


func test_pixel_round_trip() -> void:
	for row in range(0, 6):
		for col in range(0, 6):
			var c := Vector2i(col, row)
			var p := HexMath.cell_to_pixel(c, 32.0)
			assert_eq(HexMath.pixel_to_cell(p, 32.0), c)
			# A point slightly off-centre must still map to the same cell.
			assert_eq(HexMath.pixel_to_cell(p + Vector2(10, -8), 32.0), c)
