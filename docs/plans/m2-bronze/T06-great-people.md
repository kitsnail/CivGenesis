# T06 伟人

> 开始前先读 `AGENTS.md`。依赖：T05。分支：`task/T06-great-people`。

**目标：** 给 `Game` 增加 `great_people` 状态与存档往返；`Simulation._unlock_completed` 在科技解锁后加入伟人；`Rules.sum_effect`/`sum_effect_entry` 汇总伟人效果。

**为什么：** SPEC §4.4。伟人是全局独特人物，不占人口、不是可分配职业；旧存档缺失时默认为空。

**文件：**
- 修改：`src/core/game.gd`
- 修改：`src/core/rules.gd`
- 修改：`src/core/simulation.gd`
- 新建：`tests/unit/test_great_people.gd`
- 修改：`tests/unit/test_game.gd`

## 步骤

- [ ] **步骤 1：确认基线并建分支**

```bash
git status --short          # 预期：无输出
git switch main
bash scripts/test.sh | tail -1   # 预期：ALL TESTS PASSED
git switch -c task/T06-great-people
```

- [ ] **步骤 2：写测试**

文件 `tests/unit/test_great_people.gd`（完整内容，原样写入）：

```gdscript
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
```

文件 `tests/unit/test_game.gd`（完整内容，原样写入）：

```gdscript
extends TestCase

var data := GameData.load_from_dir("res://data")


func _find_settlement_site(g: Game) -> Vector2i:
	var home := Vector2i(int(g.settlements[0]["x"]), int(g.settlements[0]["y"]))
	for y in g.map.height:
		for x in g.map.width:
			var cell := Vector2i(x, y)
			if g.map.is_land(cell) and HexMath.distance(home, cell) == 4:
				var blocked := false
				for b in g.buildings:
					if b["x"] == cell.x and b["y"] == cell.y:
						blocked = true
						break
				if not blocked:
					return cell
	return Vector2i(-1, -1)


func test_new_game_initial_state() -> void:
	var g := Game.new_game(data, 1)
	assert_eq(g.population, 10)
	assert_eq(g.era, "primitive")
	assert_eq(g.year, -12000)
	assert_eq(g.jobs, {"gatherer": 10})
	assert_eq(g.idle_workers(), 0)
	assert_eq(g.territory_center, g.map.find_start_cell())
	assert_eq(g.log_lines.size(), 1)


func test_new_game_has_home_settlement() -> void:
	var g := Game.new_game(data, 1)
	assert_eq(g.settlements.size(), 1)
	assert_eq(g.settlements[0]["id"], "home")
	assert_eq(g.settlements[0]["x"], g.territory_center.x)
	assert_eq(g.settlements[0]["y"], g.territory_center.y)
	assert_eq(g.great_people.size(), 0)


func test_format_year() -> void:
	assert_eq(Game.format_year(-12000), "公元前 12000 年")
	assert_eq(Game.format_year(1900), "公元 1900 年")


func test_log_is_capped() -> void:
	var g := Game.new_game(data, 1)
	for i in 80:
		g.add_log("line %d" % i)
	assert_eq(g.log_lines.size(), Game.LOG_LIMIT)
	assert_true(g.log_lines[-1].ends_with("line 79"))


func test_dict_round_trip_in_memory() -> void:
	var g := Game.new_game(data, 3)
	g.techs.assign(["fire"])
	g.buildings.append({"id": "campfire", "x": 1, "y": 2})
	g.stats["hunt_total"] = 12.5
	g.rng.randf()
	var copy := Game.from_dict(data, g.to_dict())
	assert_eq(copy.to_dict(), g.to_dict())
	assert_eq(copy.map.tiles, g.map.tiles)
	assert_eq(copy.rng.randf(), g.rng.randf(), "rng state restored")


func test_round_trip_preserves_settlements_and_great_people() -> void:
	var g := Game.new_game(data, 3)
	g.techs.assign(["writing", "settlement"])
	g.resources["wood"] = 30.0
	g.resources["stone"] = 20.0
	var site := _find_settlement_site(g)
	assert_eq(Actions.found_settlement(g, site), "")
	g.great_people.append("architect")
	var copy := Game.from_dict(data, g.to_dict())
	assert_eq(copy.to_dict(), g.to_dict())
	assert_eq(copy.settlements.size(), 2)
	assert_eq(copy.great_people, ["architect"] as Array[String])


func test_from_dict_old_save_defaults_home() -> void:
	var g := Game.new_game(data, 3)
	var d := g.to_dict()
	d.erase("settlements")
	d.erase("great_people")
	var copy := Game.from_dict(data, d)
	assert_eq(copy.settlements.size(), 1)
	assert_eq(copy.settlements[0]["id"], "home")
	assert_eq(copy.settlements[0]["x"], copy.territory_center.x)
	assert_eq(copy.settlements[0]["y"], copy.territory_center.y)
	assert_eq(copy.great_people.size(), 0)
```

- [ ] **步骤 3：运行测试，确认失败（红）**

```bash
bash scripts/test.sh; echo "exit=$?"
```

预期：含 `SCRIPT ERROR`（`Game` 尚无 `great_people`）或 `FAIL ... test_architect_unlocks_with_great_people_tech`，`exit=1`。

- [ ] **步骤 4：写实现**

文件 `src/core/game.gd`（完整内容，原样写入）：

```gdscript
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
```

文件 `src/core/rules.gd`（完整内容，原样写入）：

```gdscript
class_name Rules
extends RefCounted
## Derived values computed from Game state + GameData. Read-only: never mutates the game.

const BASE_HOUSING := 12
const BASE_STORAGE := 200.0
const BASE_GROWTH := 0.03
const FOOD_PER_PERSON := 1.0
const KNOWLEDGE_PER_PERSON := 0.1
const UNLIMITED := 999999


## Sum of a numeric effect key over unlocked techs, built buildings and great people.
static func sum_effect(g: Game, key: String) -> float:
	var total := 0.0
	for t in g.techs:
		total += float(g.data.techs[t].get("effects", {}).get(key, 0.0))
	for b in g.buildings:
		total += float(g.data.buildings[b["id"]].get("effects", {}).get(key, 0.0))
	for gp in g.great_people:
		total += float(g.data.great_people[gp].get("effects", {}).get(key, 0.0))
	return total


## Sum of a nested effect, e.g. sum_effect_entry(g, "job_bonus", "hunter").
static func sum_effect_entry(g: Game, key: String, entry: String) -> float:
	var total := 0.0
	for t in g.techs:
		total += float(g.data.techs[t].get("effects", {}).get(key, {}).get(entry, 0.0))
	for b in g.buildings:
		total += float(g.data.buildings[b["id"]].get("effects", {}).get(key, {}).get(entry, 0.0))
	for gp in g.great_people:
		total += float(g.data.great_people[gp].get("effects", {}).get(key, {}).get(entry, 0.0))
	return total


static func housing(g: Game) -> int:
	return BASE_HOUSING + int(sum_effect(g, "housing"))


static func storage(g: Game, resource: String) -> float:
	return BASE_STORAGE + sum_effect_entry(g, "storage", resource)


static func growth_rate(g: Game) -> float:
	return BASE_GROWTH + sum_effect(g, "growth_bonus")


static func knowledge_multiplier(g: Game) -> float:
	return 1.0 + sum_effect(g, "knowledge_bonus")


static func job_multiplier(g: Game, job_id: String) -> float:
	return 1.0 + sum_effect_entry(g, "job_bonus", job_id)


static func event_resist(g: Game, event_id: String) -> float:
	return minf(0.9, sum_effect_entry(g, "event_resist", event_id))


static func territory_radius(g: Game) -> int:
	return Game.BASE_TERRITORY_RADIUS + int(sum_effect(g, "territory_radius"))


## Union of the territory around every settlement (deduplicated).
static func territory_cells(g: Game) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var seen := {}
	var radius := territory_radius(g)
	for s in g.settlements:
		var center := Vector2i(int(s["x"]), int(s["y"]))
		for c in g.map.cells_in_radius(center, radius):
			if not seen.has(c):
				seen[c] = true
				out.append(c)
	return out


static func settlement_limit(g: Game) -> int:
	return 1 + int(sum_effect(g, "settlement_limit"))


static func count_buildings(g: Game, building_id: String) -> int:
	var n := 0
	for b in g.buildings:
		if b["id"] == building_id:
			n += 1
	return n


## Cells occupied by buildings whose data field `road` is true.
static func road_cells(g: Game) -> Dictionary:
	var out := {}
	for b in g.buildings:
		if bool(g.data.buildings[b["id"]].get("road", false)):
			out[Vector2i(int(b["x"]), int(b["y"]))] = true
	return out


## True if settlement centres a and b are connected by a road path.
## The endpoints are passable; every intermediate cell must be a road.
static func road_connected(g: Game, a: Vector2i, b: Vector2i) -> bool:
	var roads := road_cells(g)
	var visited := {a: true}
	var queue: Array[Vector2i] = [a]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		for n in g.map.neighbors(cell):
			if n == b:
				return true
			if roads.has(n) and not visited.has(n):
				visited[n] = true
				queue.append(n)
	return false


static func connected_settlement_pairs(g: Game) -> int:
	var n := 0
	for i in g.settlements.size():
		for j in range(i + 1, g.settlements.size()):
			var a := Vector2i(int(g.settlements[i]["x"]), int(g.settlements[i]["y"]))
			var b := Vector2i(int(g.settlements[j]["x"]), int(g.settlements[j]["y"]))
			if road_connected(g, a, b):
				n += 1
	return n


## Shortest in-bounds hex path from a to b, including both endpoints; [] if none.
static func road_path(g: Game, a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var prev := {a: a}
	var queue: Array[Vector2i] = [a]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		if cell == b:
			break
		for n in g.map.neighbors(cell):
			if not prev.has(n):
				prev[n] = cell
				queue.append(n)
	if not prev.has(b):
		return []
	var path: Array[Vector2i] = []
	var cur := b
	while cur != a:
		path.append(cur)
		cur = prev[cur]
	path.append(a)
	path.reverse()
	return path


## Trade income per tick from every connected settlement pair.
static func trade_income(g: Game) -> Dictionary:
	var pairs := connected_settlement_pairs(g)
	var mult := 1.0 + sum_effect(g, "trade_bonus")
	return {"food": pairs * 2.0 * mult, "wood": pairs * 1.0 * mult}


## Max workers that can be productive in a job (limited by terrain tiles or buildings,
## plus any job_capacity_bonus from techs/buildings/great people).
static func job_capacity(g: Game, job_id: String) -> int:
	var job: Dictionary = g.data.jobs[job_id]
	var building: String = job.get("building", "")
	var base := 0
	if building != "":
		base = count_buildings(g, building) * int(job.get("workers_per_building", 0))
	else:
		var terrains: Array = job.get("terrains", [])
		if terrains.is_empty():
			base = UNLIMITED
		else:
			base = g.map.count_terrain(territory_cells(g), terrains) * int(job.get("workers_per_tile", 0))
	return base + int(sum_effect_entry(g, "job_capacity_bonus", job_id))


static func available_jobs(g: Game) -> Array[String]:
	var out: Array[String] = []
	for j in g.data.start_jobs:
		out.append(j)
	for t in g.techs:
		for j in g.data.techs[t].get("effects", {}).get("unlock_jobs", []):
			if not out.has(j):
				out.append(j)
	return out


static func available_buildings(g: Game) -> Array[String]:
	var out: Array[String] = []
	for t in g.techs:
		for b in g.data.techs[t].get("effects", {}).get("unlock_buildings", []):
			if not out.has(b):
				out.append(b)
	return out


## Techs not yet unlocked whose prerequisites are all unlocked.
static func researchable_techs(g: Game) -> Array[String]:
	var out: Array[String] = []
	for t in g.data.tech_order:
		if g.has_tech(t):
			continue
		var ok := true
		for r in g.data.techs[t].get("requires", []):
			if not g.has_tech(r):
				ok = false
		if ok:
			out.append(t)
	return out


## Expected per-tick production of each resource with current job assignment (for UI and bots).
static func production_per_tick(g: Game) -> Dictionary:
	var out := {"food": 0.0, "wood": 0.0, "stone": 0.0, "knowledge": 0.0}
	for job_id in g.jobs:
		var workers := mini(int(g.jobs[job_id]), job_capacity(g, job_id))
		var mult := job_multiplier(g, job_id)
		var produces: Dictionary = g.data.jobs[job_id].get("produces", {})
		for res in produces:
			out[res] += workers * float(produces[res]) * mult
	for b in g.buildings:
		var produce: Dictionary = g.data.buildings[b["id"]].get("effects", {}).get("produce", {})
		for res in produce:
			out[res] += float(produce[res])
	var trade := trade_income(g)
	out["food"] += float(trade["food"])
	out["wood"] += float(trade["wood"])
	out["knowledge"] = (out["knowledge"] + g.population * KNOWLEDGE_PER_PERSON) * knowledge_multiplier(g)
	return out


static func food_consumption(g: Game) -> float:
	return g.population * FOOD_PER_PERSON
```

文件 `src/core/simulation.gd`（完整内容，原样写入）：

```gdscript
class_name Simulation
extends RefCounted
## Advances a Game by one tick. The order of phases is part of the game rules:
## produce -> eat -> starve/grow -> research -> inspirations -> unlocks -> events -> clamp -> time.

## Food jobs are derived from data: any job whose `produces` has food > 0,
## ordered by food output descending (ties broken by id). No job ids are hardcoded here.
static func food_jobs(g: Game) -> Array[String]:
	var ids: Array[String] = []
	for job_id in g.data.jobs:
		var produces: Dictionary = g.data.jobs[job_id].get("produces", {})
		if float(produces.get("food", 0.0)) > 0.0:
			ids.append(str(job_id))
	ids.sort_custom(func(a: String, b: String) -> bool:
		var fa := float(g.data.jobs[a].get("produces", {}).get("food", 0.0))
		var fb := float(g.data.jobs[b].get("produces", {}).get("food", 0.0))
		if fa != fb:
			return fa > fb
		return a < b
	)
	return ids


static func tick(g: Game) -> void:
	if g.victory:
		return
	_produce(g)
	_eat_and_grow(g)
	_research(g)
	_inspirations(g)
	_unlock_completed(g)
	_events(g)
	_clamp_resources(g)
	g.year += int(g.era_data()["years_per_tick"])
	g.tick_count += 1


static func _produce(g: Game) -> void:
	var prod := Rules.production_per_tick(g)
	for res in prod:
		g.resources[res] = float(g.resources.get(res, 0.0)) + float(prod[res])
	# Stats count what each job actually produced (used by inspirations).
	for job_id in g.jobs:
		var job: Dictionary = g.data.jobs[job_id]
		var stat: String = job.get("stat", "")
		if stat == "":
			continue
		var workers := mini(int(g.jobs[job_id]), Rules.job_capacity(g, job_id))
		var amount := 0.0
		var produces: Dictionary = job.get("produces", {})
		for res in produces:
			amount += workers * float(produces[res]) * Rules.job_multiplier(g, job_id)
		g.stats[stat] = float(g.stats.get(stat, 0.0)) + amount


static func _eat_and_grow(g: Game) -> void:
	g.resources["food"] = float(g.resources["food"]) - Rules.food_consumption(g)
	if g.resources["food"] < 0.0:
		var lost := mini(g.population - 2, ceili(-g.resources["food"] / 2.0))
		g.resources["food"] = 0.0
		if lost > 0:
			remove_people(g, lost)
			g.add_log("饥荒！%d 名族人饿死了。" % lost)
		return
	var housing := Rules.housing(g)
	if g.resources["food"] >= g.population * 0.5 and g.population < housing:
		var births := mini(maxi(1, floori(g.population * Rules.growth_rate(g))), housing - g.population)
		g.population += births
		assign_new_people(g, births)


## Assign `n` new people to the first food job with spare capacity; if none, they stay idle.
static func assign_new_people(g: Game, n: int) -> void:
	var available := Rules.available_jobs(g)
	var food_ids := food_jobs(g)
	for i in n:
		var assigned := false
		for job in food_ids:
			if not available.has(job):
				continue
			if int(g.jobs.get(job, 0)) < Rules.job_capacity(g, job):
				g.jobs[job] = int(g.jobs.get(job, 0)) + 1
				assigned = true
				break
		if not assigned:
			pass


## Remove `n` people: idle first, then from jobs in reverse data order (specialists before gatherers).
static func remove_people(g: Game, n: int) -> void:
	n = mini(n, g.population)
	g.population -= n
	var excess := g.workers_assigned() - g.population
	var job_ids: Array = g.data.jobs.keys()
	job_ids.reverse()
	for job_id in job_ids:
		if excess <= 0:
			break
		var have := int(g.jobs.get(job_id, 0))
		var take := mini(have, excess)
		if take > 0:
			g.jobs[job_id] = have - take
			excess -= take


static func _research(g: Game) -> void:
	if g.current_research == "":
		return
	var pool := float(g.resources["knowledge"])
	g.research_progress[g.current_research] = float(g.research_progress.get(g.current_research, 0.0)) + pool
	g.resources["knowledge"] = 0.0


static func _inspirations(g: Game) -> void:
	for tech_id in g.data.tech_order:
		if g.has_tech(tech_id) or g.inspired.has(tech_id):
			continue
		var insp: Dictionary = g.data.techs[tech_id].get("inspiration", {})
		if insp.is_empty():
			continue
		if float(g.stats.get(insp["stat"], 0.0)) >= float(insp["threshold"]):
			var cost := float(g.data.techs[tech_id]["cost"])
			g.research_progress[tech_id] = float(g.research_progress.get(tech_id, 0.0)) + cost * float(insp["bonus"])
			g.inspired.append(tech_id)
			g.add_log("【灵感】族人对「%s」有了新的领悟！" % g.data.techs[tech_id]["name"])


static func _unlock_completed(g: Game) -> void:
	for tech_id in Rules.researchable_techs(g):
		var cost := float(g.data.techs[tech_id]["cost"])
		if float(g.research_progress.get(tech_id, 0.0)) < cost:
			continue
		g.techs.append(tech_id)
		if g.current_research == tech_id:
			g.current_research = ""
		g.add_log("【科技】掌握了「%s」。" % g.data.techs[tech_id]["name"])
		# Great people become available when their unlocking tech is learned.
		for gp_id in g.data.great_people_order:
			var gp: Dictionary = g.data.great_people[gp_id]
			if gp.get("unlock_tech", "") == tech_id and not g.great_people.has(gp_id):
				g.great_people.append(gp_id)
				g.add_log("【伟人】%s加入了文明。" % gp["name"])
		var era: Dictionary = g.era_data()
		var idx := g.data.era_index(g.era)
		if era["advance_tech"] == tech_id and idx + 1 < g.data.eras.size():
			g.era = g.data.eras[idx + 1]["id"]
			g.add_log("【时代】文明进入了%s！" % g.data.eras[idx + 1]["name"])
		if tech_id == g.data.victory_tech:
			g.victory = true
			g.add_log("【胜利】文字诞生，文明的曙光已经点亮！")


static func _events(g: Game) -> void:
	for e in g.data.events:
		var req: String = e.get("requires_tech", "")
		var forbid: String = e.get("forbids_tech", "")
		if req != "" and not g.has_tech(req):
			continue
		if forbid != "" and g.has_tech(forbid):
			continue
		if g.rng.randf() >= float(e["chance"]):
			continue
		apply_event(g, e)


static func apply_event(g: Game, e: Dictionary) -> void:
	var fx: Dictionary = e.get("effects", {})
	var resist := Rules.event_resist(g, e["id"])
	for res in fx.get("resources", {}):
		g.resources[res] = maxf(0.0, float(g.resources[res]) + float(fx["resources"][res]))
	for res in fx.get("resources_per_pop", {}):
		var delta := float(fx["resources_per_pop"][res]) * g.population * (1.0 - resist)
		g.resources[res] = maxf(0.0, float(g.resources[res]) + delta)
	if fx.has("population_fraction"):
		var lost := mini(g.population - 2, floori(g.population * -float(fx["population_fraction"]) * (1.0 - resist)))
		if lost > 0:
			remove_people(g, lost)
	if fx.has("population"):
		var added := int(fx["population"])
		g.population += added
		assign_new_people(g, added)
	for stat in fx.get("stats", {}):
		g.stats[stat] = float(g.stats.get(stat, 0.0)) + float(fx["stats"][stat])
	g.add_log("【事件】%s：%s" % [e["name"], e.get("text", "")])


static func _clamp_resources(g: Game) -> void:
	for res in g.resources:
		g.resources[res] = clampf(float(g.resources[res]), 0.0, Rules.storage(g, res))
```

- [ ] **步骤 5：运行测试，确认通过（绿）**

```bash
bash scripts/test.sh; echo "exit=$?"
```

预期最后两行：`RESULT passed=90 failed=0` / `ALL TESTS PASSED`，`exit=0`。输出中不得出现 `SCRIPT ERROR` 或 `ERROR:`。

- [ ] **步骤 6：额外验证**

```bash
bash scripts/test.sh test_great_people | tail -3   # 预期：RESULT passed=4 failed=0 / ALL TESTS PASSED
```

- [ ] **步骤 7：提交并合并**

```bash
git add -A
git status --short   # 核对：只有本任务的文件及其 .uid
git commit -m "<type>(<scope>): <描述>"
git switch main
git merge --no-ff task/T06-great-people -m "merge: T06 伟人"
bash scripts/test.sh | tail -2
```

## 完成标准

- [ ] `bash scripts/test.sh` 输出 `RESULT passed=90 failed=0` 与 `ALL TESTS PASSED`
- [ ] 本任务列出的验证命令输出与预期一致
- [ ] `git status` 干净，已合并，README 状态已更新
- [ ] 按 AGENTS.md §8 报告

## 常见错误

- 旧存档没有 `great_people`；`from_dict` 必须默认为空。
- 伟人不能重复加入；`_unlock_completed` 要检查 `g.great_people.has(gp_id)`。
- 伟人效果必须同时出现在 `sum_effect` 与 `sum_effect_entry` 中。
