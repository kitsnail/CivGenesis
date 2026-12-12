class_name ExpandBot
extends RefCounted
## Prioritises population and housing: a few specialists, food covering 90% of
## the population (a deliberate gap), then housing/farm buildings. Only calls Actions.*.

const FOOD_JOBS := ["farmer", "hunter", "fisher", "gatherer"]
const SPECIALISTS := ["woodcutter", "stonecutter", "elder"]
const BUILD_ORDER := ["campfire", "hut", "hut", "brick_house", "farm", "granary", "road", "market", "city"]
const RESEARCH_ORDER := ["thatch_hut", "cooking", "weaving", "mud_brick", "agriculture", "pottery",
	"settlement", "roads", "city", "trade", "great_people", "bronze_city"]


func play_turn(g: Game) -> void:
	_choose_research(g)
	_assign_jobs(g)
	_build(g)


func _choose_research(g: Game) -> void:
	if g.current_research != "":
		return
	for t in RESEARCH_ORDER:
		if Rules.researchable_techs(g).has(t):
			Actions.set_research(g, t)
			return
	var best := ""
	var best_remaining := INF
	for t in Rules.researchable_techs(g):
		var remaining := float(g.data.techs[t]["cost"]) - float(g.research_progress.get(t, 0.0))
		if remaining < best_remaining:
			best_remaining = remaining
			best = t
	if best != "":
		Actions.set_research(g, best)


func _assign_jobs(g: Game) -> void:
	for j in g.jobs.keys():
		g.jobs[j] = 0
	var available := Rules.available_jobs(g)
	var specialist_want := maxi(1, g.population / 3)
	for j in SPECIALISTS:
		if not available.has(j):
			continue
		var cap := Rules.job_capacity(g, j)
		while int(g.jobs.get(j, 0)) < mini(specialist_want, cap) and g.idle_workers() > 0:
			Actions.assign_job(g, j, 1)
	var need_food := float(g.population) * 0.9
	var food := 0.0
	for j in FOOD_JOBS:
		if not available.has(j):
			continue
		var per_worker := float(g.data.jobs[j]["produces"]["food"]) * Rules.job_multiplier(g, j)
		var cap := Rules.job_capacity(g, j)
		while food < need_food and g.idle_workers() > 0 and int(g.jobs.get(j, 0)) < cap:
			Actions.assign_job(g, j, 1)
			food += per_worker


func _build(g: Game) -> void:
	for b in BUILD_ORDER:
		for cell in Rules.territory_cells(g):
			if Actions.build(g, b, cell) == "":
				return
