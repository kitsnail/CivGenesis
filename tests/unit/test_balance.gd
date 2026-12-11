extends TestCase
## Balance guard: a simple bot must win the MVP within MAX_TICKS on several seeds.
## If you change numbers in data/*.json and this fails, the game got harder/broken.

const MAX_TICKS := 1500
const MIN_TICKS := 250  # winning faster than this means the game is too easy

var data := GameData.load_from_dir("res://data")


func _run(seed: int) -> Game:
	var g := Game.new_game(data, seed)
	while not g.victory and g.tick_count < MAX_TICKS:
		AutoPlayer.play_turn(g)
		Simulation.tick(g)
	print("  balance seed=%d ticks=%d year=%d pop=%d techs=%d" % [seed, g.tick_count, g.year, g.population, g.techs.size()])
	return g


func test_bot_wins_on_several_seeds() -> void:
	for seed in [1, 2, 3, 4, 5]:
		var g := _run(seed)
		assert_true(g.victory, "seed %d not won after %d ticks, techs=%s" % [seed, g.tick_count, g.techs])
		assert_true(g.tick_count >= MIN_TICKS, "seed %d won too fast: %d ticks" % [seed, g.tick_count])
		assert_true(g.population >= 2)
		assert_true(g.workers_assigned() <= g.population)
