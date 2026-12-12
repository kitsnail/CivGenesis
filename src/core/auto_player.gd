class_name AutoPlayer
extends RefCounted
## A simple rule-based player. Used by the balance test (tests/unit/test_balance.gd)
## to prove the game is winnable, and later reusable as an in-game "advisor".
## It only uses Actions.* — the same commands available to a human.

const FOOD_JOBS := ["farmer", "hunter", "fisher", "gatherer"]


## Take one turn of decisions. Call once before each Simulation.tick().
static func play_turn(g: Game) -> void:
	_choose_research(g)
	_balance_jobs(g)
	_found_settlements(g)
	_build(g)


static func _choose_research(g: Game) -> void:
	if g.current_research != "":
		return
	var best := ""
	var best_cost := INF
	for t in Rules.researchable_techs(g):
		var remaining := float(g.data.techs[t]["cost"]) - float(g.research_progress.get(t, 0.0))
		if remaining < best_cost:
			best_cost = remaining
			best = t
	if best != "":
		Actions.set_research(g, best)


static func _balance_jobs(g: Game) -> void:
	# Free everyone, then assign: food first (with margin), then a few specialists.
	for j in g.jobs.keys():
		g.jobs[j] = 0
	var available := Rules.available_jobs(g)
	var need_food := Rules.food_consumption(g) * 1.2 + 1.0
	var food := 0.0
	for j in FOOD_JOBS:
		if not available.has(j):
			continue
		var per_worker := float(g.data.jobs[j]["produces"]["food"]) * Rules.job_multiplier(g, j)
		var cap := Rules.job_capacity(g, j)
		while food < need_food and g.idle_workers() > 0 and int(g.jobs.get(j, 0)) < cap:
			Actions.assign_job(g, j, 1)
			food += per_worker
	for j in ["woodcutter", "stonecutter", "elder"]:
		if not available.has(j):
			continue
		var want := maxi(1, g.population / 6)
		var cap := Rules.job_capacity(g, j)
		while int(g.jobs.get(j, 0)) < mini(want, cap) and g.idle_workers() > 0:
			Actions.assign_job(g, j, 1)
	# Anyone left gathers (capped workers still eat but produce nothing).
	if g.idle_workers() > 0:
		Actions.assign_job(g, "gatherer", g.idle_workers())


## Found one new settlement if the limit allows and a legal site exists.
static func _found_settlements(g: Game) -> void:
	if Rules.settlement_limit(g) <= g.settlements.size():
		return
	var seen := {}
	for s in g.settlements:
		var center := Vector2i(int(s["x"]), int(s["y"]))
		for cell in g.map.cells_in_radius(center, 4):
			if HexMath.distance(center, cell) != 4 or seen.has(cell):
				continue
			seen[cell] = true
			if not g.map.is_land(cell):
				continue
			var blocked := false
			for b in g.buildings:
				if b["x"] == cell.x and b["y"] == cell.y:
					blocked = true
					break
			if blocked:
				continue
			var ok := true
			for other in g.settlements:
				var other_center := Vector2i(int(other["x"]), int(other["y"]))
				if HexMath.distance(other_center, cell) != 4:
					ok = false
					break
			if not ok:
				continue
			if Actions.found_settlement(g, cell) == "":
				return


## Build one thing per turn. Roads between unconnected settlements come first.
static func _build(g: Game) -> void:
	if _build_road(g):
		return
	var order := ["campfire", "farm", "farm", "hut", "brick_house", "granary", "pasture", "hunting_camp",
		"road", "market", "city", "bronze_workshop"]
	for b in order:
		if b in ["hut", "brick_house"] and g.population < Rules.housing(g) - 2:
			continue
		if b == "farm" and int(g.jobs.get("farmer", 0)) < Rules.job_capacity(g, "farmer"):
			continue
		for cell in Rules.territory_cells(g):
			if Actions.build(g, b, cell) == "":
				return


## Lay one road cell on the shortest path of the first unconnected settlement pair.
static func _build_road(g: Game) -> bool:
	for i in g.settlements.size():
		for j in range(i + 1, g.settlements.size()):
			var a := Vector2i(int(g.settlements[i]["x"]), int(g.settlements[i]["y"]))
			var b := Vector2i(int(g.settlements[j]["x"]), int(g.settlements[j]["y"]))
			if Rules.road_connected(g, a, b):
				continue
			var path := Rules.road_path(g, a, b)
			for cell in path:
				if Actions.can_build(g, "road", cell) == "":
					Actions.build(g, "road", cell)
					return true
	return false
