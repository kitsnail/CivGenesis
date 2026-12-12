class_name Game
extends RefCounted
## One play session: static content + generated map + all mutable state.
## Pure logic (no Nodes) so it runs in headless tests.
## The map is NOT saved: it is regenerated from map_seed (WorldMap is deterministic).

const MAP_WIDTH := 64
const MAP_HEIGHT := 40
const START_POPULATION := 10
const BASE_TERRITORY_RADIUS := 2
const LOG_LIMIT := 50

var data: GameData
var map: WorldMap
var rng := RandomNumberGenerator.new()

# ---- mutable state (everything below is saved) ----
var map_seed: int = 0
var year: int = 0
var era: String = ""
var tick_count: int = 0
var resources: Dictionary = {"food": 0.0, "wood": 0.0, "stone": 0.0, "knowledge": 0.0}
var population: int = 0
var jobs: Dictionary = {}               # job id -> worker count
var buildings: Array = []               # Array of {"id": String, "x": int, "y": int}
var techs: Array[String] = []           # unlocked tech ids, in unlock order
var current_research: String = ""
var research_progress: Dictionary = {}  # tech id -> float
var stats: Dictionary = {}              # counters used by inspirations, e.g. "hunt_total"
var inspired: Array[String] = []        # tech ids whose inspiration already fired
var territory_center := Vector2i.ZERO
var settlements: Array = []             # Array of {"id": String, "x": int, "y": int}
var great_people: Array[String] = []    # unlocked great person ids
var victory: bool = false
var log_lines: Array[String] = []


static func new_game(p_data: GameData, p_seed: int) -> Game:
	var g := Game.new()
	g.data = p_data
	g.map_seed = p_seed
	g.map = WorldMap.new(p_data, MAP_WIDTH, MAP_HEIGHT, p_seed)
	g.map.generate()
	g.rng.seed = p_seed
	g.year = p_data.start_year
	g.era = p_data.eras[0]["id"]
	g.resources = {"food": 30.0, "wood": 0.0, "stone": 0.0, "knowledge": 0.0}
	g.population = START_POPULATION
	g.jobs = {p_data.start_jobs[0]: START_POPULATION}
	g.territory_center = g.map.find_start_cell()
	g.settlements = [{"id": "home", "x": g.territory_center.x, "y": g.territory_center.y}]
	g.great_people = []
	g.add_log("一个十人的部落在这片土地上落脚。")
	return g


func has_tech(tech_id: String) -> bool:
	return techs.has(tech_id)


func workers_assigned() -> int:
	var total := 0
	for j in jobs:
		total += int(jobs[j])
	return total


func idle_workers() -> int:
	return population - workers_assigned()


func era_data() -> Dictionary:
	return data.eras[data.era_index(era)]


func add_log(text: String) -> void:
	log_lines.append("[%s] %s" % [format_year(year), text])
	while log_lines.size() > LOG_LIMIT:
		log_lines.pop_front()


static func format_year(y: int) -> String:
	return "公元前 %d 年" % -y if y < 0 else "公元 %d 年" % y


## Serialize all mutable state to a JSON-safe Dictionary.
func to_dict() -> Dictionary:
	return {
		"version": 1,
		"map_seed": map_seed, "year": year, "era": era, "tick_count": tick_count,
		"resources": resources.duplicate(), "population": population, "jobs": jobs.duplicate(),
		"buildings": buildings.duplicate(true), "techs": techs.duplicate(),
		"current_research": current_research, "research_progress": research_progress.duplicate(),
		"stats": stats.duplicate(), "inspired": inspired.duplicate(),
		"territory_center": [territory_center.x, territory_center.y],
		"settlements": settlements.duplicate(true), "great_people": great_people.duplicate(),
		"victory": victory, "log_lines": log_lines.duplicate(),
		"rng_state": str(rng.state),  # string: JSON numbers lose 64-bit precision
	}


## Inverse of to_dict(). JSON turns ints into floats, so convert back explicitly.
## Old saves without settlements/great_people get a home settlement and empty list.
static func from_dict(p_data: GameData, d: Dictionary) -> Game:
	var g := Game.new()
	g.data = p_data
	g.map_seed = int(d["map_seed"])
	g.map = WorldMap.new(p_data, MAP_WIDTH, MAP_HEIGHT, g.map_seed)
	g.map.generate()
	g.year = int(d["year"])
	g.era = d["era"]
	g.tick_count = int(d["tick_count"])
	g.resources = {}
	for k in d["resources"]:
		g.resources[k] = float(d["resources"][k])
	g.population = int(d["population"])
	g.jobs = {}
	for k in d["jobs"]:
		g.jobs[k] = int(d["jobs"][k])
	g.buildings = []
	for b in d["buildings"]:
		g.buildings.append({"id": b["id"], "x": int(b["x"]), "y": int(b["y"])})
	g.techs.assign(d["techs"])
	g.current_research = d["current_research"]
	g.research_progress = {}
	for k in d["research_progress"]:
		g.research_progress[k] = float(d["research_progress"][k])
	g.stats = {}
	for k in d["stats"]:
		g.stats[k] = float(d["stats"][k])
	g.inspired.assign(d["inspired"])
	g.territory_center = Vector2i(int(d["territory_center"][0]), int(d["territory_center"][1]))
	g.settlements = []
	if d.has("settlements"):
		for s in d["settlements"]:
			g.settlements.append({"id": s["id"], "x": int(s["x"]), "y": int(s["y"])})
	else:
		g.settlements.append({"id": "home", "x": g.territory_center.x, "y": g.territory_center.y})
	g.great_people = []
	if d.has("great_people"):
		g.great_people.assign(d["great_people"])
	g.victory = bool(d["victory"])
	g.log_lines.assign(d["log_lines"])
	g.rng.state = int(d["rng_state"])
	return g
