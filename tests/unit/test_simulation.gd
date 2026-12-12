extends TestCase

var data := GameData.load_from_dir("res://data")


func _game() -> Game:
	return Game.new_game(data, 1)


func test_tick_advances_year_by_era_rate() -> void:
	var g := _game()
	Simulation.tick(g)
	assert_eq(g.year, -12000 + 20)
	assert_eq(g.tick_count, 1)


func test_production_counts_job_stat() -> void:
	var g := _game()
	Simulation._produce(g)
	assert_true(float(g.stats.get("gather_total", 0.0)) > 0.0)


func test_starvation_kills_but_keeps_two() -> void:
	var g := _game()
	g.jobs = {"gatherer": 0}
	g.resources["food"] = 0.0
	for i in 30:
		Simulation._eat_and_grow(g)
	assert_eq(g.population, 2)
	assert_true(g.workers_assigned() <= g.population)


func test_growth_capped_by_housing() -> void:
	var g := _game()
	for i in 50:
		g.resources["food"] = 1000.0
		Simulation._eat_and_grow(g)
	assert_eq(g.population, Rules.housing(g))
	assert_eq(g.workers_assigned(), g.population)


func test_remove_people_takes_specialists_first() -> void:
	var g := _game()
	g.jobs = {"gatherer": 6, "woodcutter": 4}
	Simulation.remove_people(g, 3)
	assert_eq(g.population, 7)
	assert_eq(g.jobs["woodcutter"], 1)
	assert_eq(g.jobs["gatherer"], 6)


func test_research_completes_and_unlocks() -> void:
	var g := _game()
	assert_eq(Actions.set_research(g, "stone_tools"), "")
	g.resources["knowledge"] = 45.0
	Simulation._research(g)
	Simulation._unlock_completed(g)
	assert_true(g.has_tech("stone_tools"))
	assert_eq(g.current_research, "")
	assert_true(Rules.available_jobs(g).has("woodcutter"))


func test_inspiration_grants_progress_once() -> void:
	var g := _game()
	g.stats["lightning_seen"] = 1.0
	Simulation._inspirations(g)
	Simulation._inspirations(g)
	assert_eq(g.research_progress.get("fire", 0.0), 40.0)
	Simulation._unlock_completed(g)
	assert_true(g.has_tech("fire"), "full-bonus inspiration unlocks fire immediately")


func test_era_advances_on_agriculture() -> void:
	var g := _game()
	g.techs.assign(["fire", "foraging"])
	g.research_progress["agriculture"] = 300.0
	Simulation._unlock_completed(g)
	assert_eq(g.era, "agricultural")
	Simulation.tick(g)
	assert_eq(g.year, -12000 + 10, "agricultural era: 10 years per tick")


func test_victory_on_bronze_city_stops_time() -> void:
	var g := _game()
	g.techs.assign(data.tech_order.filter(func(t): return t != "bronze_city"))
	g.research_progress["bronze_city"] = 1000.0
	Simulation._unlock_completed(g)
	assert_true(g.victory)
	assert_true(g.log_lines[-1].contains("青铜城市"), g.log_lines[-1])
	var year := g.year
	Simulation.tick(g)
	assert_eq(g.year, year, "no ticks after victory")


func test_event_effects() -> void:
	var g := _game()
	g.resources["food"] = 100.0
	var winter := {"id": "harsh_winter", "name": "严冬", "effects": {"resources_per_pop": {"food": -2.0}}}
	Simulation.apply_event(g, winter)
	assert_eq(g.resources["food"], 80.0)
	g.techs.assign(["clothing"])  # resist 0.5
	Simulation.apply_event(g, winter)
	assert_eq(g.resources["food"], 70.0)
	Simulation.apply_event(g, {"id": "x", "name": "x", "effects": {"population": 3}})
	assert_eq(g.population, 13)
	assert_eq(g.workers_assigned(), 13)


func test_resources_clamped_to_storage() -> void:
	var g := _game()
	g.resources["wood"] = 9999.0
	Simulation._clamp_resources(g)
	assert_eq(g.resources["wood"], Rules.BASE_STORAGE)


func test_simulation_is_deterministic() -> void:
	var a := _game()
	var b := _game()
	for i in 100:
		Simulation.tick(a)
		Simulation.tick(b)
	assert_eq(a.to_dict(), b.to_dict())


func test_assign_new_people_prefers_hunter() -> void:
	var g := _game()
	g.techs.assign(["stone_tools", "hunting"])
	g.jobs = {"gatherer": 10}
	g.population = 13
	Simulation.assign_new_people(g, 3)
	assert_eq(g.jobs["hunter"], 3)
	assert_eq(g.jobs["gatherer"], 10)
	assert_eq(g.workers_assigned(), 13)
