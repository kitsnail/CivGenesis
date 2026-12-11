extends TestCase

var data := GameData.load_from_dir("res://data")
const PATH := "user://test_saves/roundtrip.save"


func test_round_trip_preserves_state_and_future() -> void:
	var g := Game.new_game(data, 7)
	for i in 60:
		AutoPlayer.play_turn(g)
		Simulation.tick(g)
	assert_eq(SaveSystem.save_to_path(g, PATH), "")
	var loaded := SaveSystem.load_from_path(data, PATH)
	assert_true(loaded != null, "load returned null")
	assert_eq(loaded.to_dict(), g.to_dict())
	assert_eq(loaded.map.tiles, g.map.tiles)
	# Same future: RNG state was restored, so 50 more ticks stay identical.
	for i in 50:
		AutoPlayer.play_turn(g)
		Simulation.tick(g)
		AutoPlayer.play_turn(loaded)
		Simulation.tick(loaded)
	assert_eq(loaded.to_dict(), g.to_dict())


func test_load_missing_returns_null() -> void:
	assert_eq(SaveSystem.load_from_path(data, "user://nope/none.save"), null)


func test_corrupt_file_returns_null() -> void:
	var path := "user://test_saves/corrupt.save"
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("this is not a save file")
	f.close()
	assert_eq(SaveSystem.load_from_path(data, path), null)
