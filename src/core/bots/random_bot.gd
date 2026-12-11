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
	if commands.is_empty():
		return
	var cmd: Array = commands[rng.randi_range(0, commands.size() - 1)]
	if cmd[0] == "job":
		Actions.assign_job(g, cmd[1], cmd[2])
	elif cmd[0] == "research":
		Actions.set_research(g, cmd[1])
	else:
		Actions.build(g, cmd[1], cmd[2])
