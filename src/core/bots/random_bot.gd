class_name RandomBot
extends RefCounted
## Picks one legal command per turn at random. Uses its own RandomNumberGenerator
## (seed * 1000 + 7), never game.rng, and only calls Actions.*.

var rng := RandomNumberGenerator.new()


func _init(seed: int) -> void:
	rng.seed = seed * 1000 + 7


func play_turn(g: Game) -> void:
	var commands: Array = []
	for j in Rules.available_jobs(g):
		if g.idle_workers() > 0:
			commands.append(["job", j, 1])
		if int(g.jobs.get(j, 0)) > 0:
			commands.append(["job", j, -1])
	for t in Rules.researchable_techs(g):
		commands.append(["research", t])
	for b in Rules.available_buildings(g):
		for cell in Rules.territory_cells(g):
			if Actions.can_build(g, b, cell) == "":
				commands.append(["build", b, cell])
	for cell in _legal_settlement_cells(g):
		commands.append(["settlement", cell])
	if commands.is_empty():
		return
	var cmd: Array = commands[rng.randi_range(0, commands.size() - 1)]
	if cmd[0] == "job":
		Actions.assign_job(g, cmd[1], cmd[2])
	elif cmd[0] == "research":
		Actions.set_research(g, cmd[1])
	elif cmd[0] == "settlement":
		Actions.found_settlement(g, cmd[1])
	else:
		Actions.build(g, cmd[1], cmd[2])


## Read-only scan of sites where Actions.found_settlement would succeed.
func _legal_settlement_cells(g: Game) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if g.settlements.size() >= Rules.settlement_limit(g):
		return out
	var wood := Rules.sum_effect_entry(g, "settlement_cost", "wood")
	var stone := Rules.sum_effect_entry(g, "settlement_cost", "stone")
	if float(g.resources.get("wood", 0.0)) < wood or float(g.resources.get("stone", 0.0)) < stone:
		return out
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
			if ok:
				out.append(cell)
	return out
