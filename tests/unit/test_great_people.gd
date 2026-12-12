extends TestCase

var data := GameData.load_from_dir("res://data")


func _game() -> Game:
	return Game.new_game(data, 1)


func test_architect_unlocks_with_great_people_tech() -> void:
	var g := _game()
	g.techs.assign(["writing", "quarrying", "settlement", "bronze_working", "roads", "city", "trade"])
	g.research_progress["great_people"] = float(data.techs["great_people"]["cost"])
	Simulation._unlock_completed(g)
	assert_true(g.has_tech("great_people"))
	assert_eq(g.great_people, ["architect"] as Array[String])


func test_merchant_unlocks_with_trade_tech() -> void:
	var g := _game()
	g.techs.assign(["writing", "quarrying", "settlement", "bronze_working", "roads", "city"])
	g.research_progress["trade"] = float(data.techs["trade"]["cost"])
	Simulation._unlock_completed(g)
	assert_true(g.has_tech("trade"))
	assert_eq(g.great_people, ["merchant"] as Array[String])


func test_great_people_effects_are_summed() -> void:
	var g := _game()
	g.great_people.assign(["architect", "merchant"])
	assert_eq(Rules.housing(g), Rules.BASE_HOUSING + 5)
	assert_eq(Rules.growth_rate(g), Rules.BASE_GROWTH + 0.01)
	assert_eq(Rules.sum_effect(g, "trade_bonus"), 0.5)


func test_great_people_are_not_duplicated() -> void:
	var g := _game()
	g.techs.assign(["writing", "quarrying", "settlement", "bronze_working", "roads", "city", "trade"])
	g.research_progress["great_people"] = float(data.techs["great_people"]["cost"])
	Simulation._unlock_completed(g)
	Simulation._unlock_completed(g)
	assert_eq(g.great_people.size(), 1)
	assert_eq(g.great_people[0], "architect")
