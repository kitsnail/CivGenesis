# T03 多聚落状态与领地

> 开始前先读 `AGENTS.md`。依赖：T02。分支：`task/T03-settlements-territory`。

**目标：** 给 `Game` 增加 `settlements` 状态与存档往返；`Rules.territory_cells` 改为所有聚落领地的并集；新增 `Rules.settlement_limit` 与 `Actions.found_settlement`。

**为什么：** SPEC §4.1。聚落是地理与行政中心，人口/职业/仓储仍是全局；领地并集让职业工作上限按所有聚落地形合计。

**文件：**
- 修改：`src/core/game.gd`
- 修改：`src/core/rules.gd`
- 修改：`src/core/actions.gd`
- 修改：`tests/unit/test_game.gd`
- 修改：`tests/unit/test_rules_actions.gd`

## 步骤

- [ ] **步骤 1：确认基线并建分支**

```bash
git status --short          # 预期：无输出
git switch main
bash scripts/test.sh | tail -1   # 预期：ALL TESTS PASSED
git switch -c task/T03-settlements-territory
```

- [ ] **步骤 2：写测试**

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


func test_round_trip_preserves_settlements() -> void:
	var g := Game.new_game(data, 3)
	g.techs.assign(["writing", "settlement"])
	g.resources["wood"] = 30.0
	g.resources["stone"] = 20.0
	var site := _find_settlement_site(g)
	assert_eq(Actions.found_settlement(g, site), "")
	var copy := Game.from_dict(data, g.to_dict())
	assert_eq(copy.to_dict(), g.to_dict())
	assert_eq(copy.settlements.size(), 2)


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
```

文件 `tests/unit/test_rules_actions.gd`（完整内容，原样写入）：

```gdscript
extends TestCase

var data := GameData.load_from_dir("res://data")


func _game() -> Game:
	return Game.new_game(data, 1)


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


func test_base_values() -> void:
	var g := _game()
	assert_eq(Rules.housing(g), Rules.BASE_HOUSING)
	assert_eq(Rules.storage(g, "food"), Rules.BASE_STORAGE)
	assert_eq(Rules.territory_radius(g), 2)
	assert_eq(Rules.territory_cells(g).size(), 19)
	assert_eq(Rules.available_jobs(g), ["gatherer"] as Array[String])
	assert_eq(Rules.available_buildings(g).size(), 0)
	assert_eq(Rules.settlement_limit(g), 1)


func test_effects_from_techs_and_buildings() -> void:
	var g := _game()
	g.techs.assign(["stone_tools", "foraging", "tribal_council"])
	assert_eq(Rules.job_multiplier(g, "gatherer"), 1.5)
	assert_eq(Rules.territory_radius(g), 3)
	g.buildings.append({"id": "granary", "x": 0, "y": 0})
	assert_eq(Rules.storage(g, "food"), Rules.BASE_STORAGE + 200.0)
	assert_eq(Rules.storage(g, "wood"), Rules.BASE_STORAGE)


func test_job_capacity_terrain_building_unlimited() -> void:
	var g := _game()
	var cells := Rules.territory_cells(g)
	var forest := g.map.count_terrain(cells, ["forest"])
	assert_eq(Rules.job_capacity(g, "woodcutter"), forest * 2)
	assert_eq(Rules.job_capacity(g, "elder"), Rules.UNLIMITED)
	assert_eq(Rules.job_capacity(g, "farmer"), 0)
	g.buildings.append({"id": "farm", "x": 0, "y": 0})
	assert_eq(Rules.job_capacity(g, "farmer"), 3)


func test_job_capacity_bonus_from_hunting_camp() -> void:
	var g := _game()
	g.techs.assign(["stone_tools", "hunting"])
	var base := Rules.job_capacity(g, "hunter")
	g.buildings.append({"id": "hunting_camp", "x": 0, "y": 0})
	assert_eq(Rules.job_capacity(g, "hunter"), base + 2)


func test_researchable_respects_prerequisites() -> void:
	var g := _game()
	var r := Rules.researchable_techs(g)
	assert_true(r.has("fire"))
	assert_true(not r.has("hunting"))
	g.techs.assign(["stone_tools"])
	assert_true(Rules.researchable_techs(g).has("hunting"))
	assert_true(not Rules.researchable_techs(g).has("stone_tools"), "unlocked techs are not researchable")


func test_production_includes_base_knowledge() -> void:
	var g := _game()
	var prod := Rules.production_per_tick(g)
	assert_eq(prod["knowledge"], 10 * Rules.KNOWLEDGE_PER_PERSON)
	assert_true(prod["food"] > 0.0)


func test_assign_job_requires_idle_workers() -> void:
	var g := _game()
	g.techs.assign(["stone_tools"])
	assert_eq(Actions.assign_job(g, "woodcutter", 1), "没有空闲的族人")
	assert_eq(Actions.assign_job(g, "gatherer", -2), "")
	assert_eq(Actions.assign_job(g, "woodcutter", 2), "")
	assert_eq(g.jobs["woodcutter"], 2)
	assert_eq(Actions.assign_job(g, "hunter", 1), "尚未掌握该职业")
	assert_eq(Actions.assign_job(g, "woodcutter", -5), "该职业人数不足")


func test_set_research() -> void:
	var g := _game()
	assert_eq(Actions.set_research(g, "hunting"), "无法研究该科技")
	assert_eq(Actions.set_research(g, "fire"), "")
	assert_eq(g.current_research, "fire")


func test_build_checks_and_pays_cost() -> void:
	var g := _game()
	var cell := g.territory_center
	assert_eq(Actions.build(g, "hut", cell), "尚未解锁该建筑")
	g.techs.assign(["stone_tools", "thatch_hut"])
	g.resources["wood"] = 5.0
	assert_eq(Actions.build(g, "hut", cell), "资源不足")
	g.resources["wood"] = 50.0
	assert_eq(Actions.build(g, "hut", cell), "")
	assert_eq(g.resources["wood"], 30.0)
	assert_eq(Rules.housing(g), Rules.BASE_HOUSING + 5)
	assert_eq(Actions.build(g, "hut", cell), "该地块已有建筑")


func test_build_outside_territory_and_limit() -> void:
	var g := _game()
	g.techs.assign(["fire"])
	g.resources["wood"] = 100.0
	assert_eq(Actions.build(g, "campfire", g.territory_center + Vector2i(10, 0)), "只能建在领地内")
	assert_eq(Actions.build(g, "campfire", g.territory_center), "")
	for c in Rules.territory_cells(g):
		if c != g.territory_center and Actions.can_build(g, "campfire", c) != "地形不适合":
			assert_eq(Actions.build(g, "campfire", c), "已达到数量上限")
			return


func test_settlement_limit_from_techs() -> void:
	var g := _game()
	assert_eq(Rules.settlement_limit(g), 1)
	g.techs.assign(["writing", "settlement"])
	assert_eq(Rules.settlement_limit(g), 2)
	g.techs.assign(["writing", "settlement", "city"])
	assert_eq(Rules.settlement_limit(g), 3)


func test_territory_union_of_settlements() -> void:
	var g := _game()
	g.techs.assign(["writing", "settlement"])
	g.resources["wood"] = 30.0
	g.resources["stone"] = 20.0
	var site := _find_settlement_site(g)
	assert_eq(Actions.found_settlement(g, site), "")
	var cells := Rules.territory_cells(g)
	assert_true(cells.size() > 19)
	assert_true(cells.has(g.territory_center))
	assert_true(cells.has(site))


func test_found_settlement_success_and_cost() -> void:
	var g := _game()
	g.techs.assign(["writing", "settlement"])
	g.resources["wood"] = 30.0
	g.resources["stone"] = 20.0
	assert_eq(Rules.sum_effect_entry(g, "settlement_cost", "wood"), 30.0)
	assert_eq(Rules.sum_effect_entry(g, "settlement_cost", "stone"), 20.0)
	var site := _find_settlement_site(g)
	assert_eq(Actions.found_settlement(g, site), "")
	assert_eq(g.settlements.size(), 2)
	assert_eq(g.settlements[1]["id"], "settlement_1")
	assert_eq(g.resources["wood"], 0.0)
	assert_eq(g.resources["stone"], 0.0)


func test_found_settlement_limit() -> void:
	var g := _game()
	assert_eq(Actions.found_settlement(g, g.territory_center), "聚落数量已达上限")


func test_found_settlement_requires_distance_four() -> void:
	var g := _game()
	g.techs.assign(["writing", "settlement"])
	g.resources["wood"] = 30.0
	g.resources["stone"] = 20.0
	assert_eq(Actions.found_settlement(g, g.territory_center), "新聚落必须距已有聚落恰好 4 格")


func test_found_settlement_land_and_building_checks() -> void:
	var g := _game()
	g.techs.assign(["writing", "settlement"])
	g.resources["wood"] = 30.0
	g.resources["stone"] = 20.0
	var water := Vector2i(-1, -1)
	for y in g.map.height:
		for x in g.map.width:
			var c := Vector2i(x, y)
			if not g.map.is_land(c):
				water = c
				break
		if water.x >= 0:
			break
	assert_eq(Actions.found_settlement(g, water), "只能在陆地上建立聚落")
	g.buildings.append({"id": "campfire", "x": g.territory_center.x, "y": g.territory_center.y})
	assert_eq(Actions.found_settlement(g, g.territory_center), "该地块已有建筑")


func test_unknown_job_capacity_bonus_detected() -> void:
	var raw := {
		"terrain": {"terrains": [{"id": "plains", "land": true}]},
		"eras": {"eras": [{"id": "e1", "years_per_tick": 10, "advance_tech": "a"}], "start_year": -100, "victory_tech": "b"},
		"jobs": {"jobs": [{"id": "gatherer", "produces": {"food": 1.0}, "terrains": ["plains"], "workers_per_tile": 2}], "start_jobs": ["gatherer"]},
		"buildings": {"buildings": [{"id": "hut", "cost": {"wood": 1}, "terrains": ["plains"], "effects": {"housing": 5}}]},
		"techs": {"techs": [
			{"id": "a", "era": "e1", "cost": 10, "requires": []},
			{"id": "b", "era": "e1", "cost": 10, "requires": ["a"], "effects": {"unlock_buildings": ["hut"], "job_capacity_bonus": {"nope": 2}}},
		]},
		"events": {"events": []},
	}
	var d := GameData.from_raw(raw)
	assert_true(str(d.errors).contains("job_capacity_bonus for unknown job nope"), str(d.errors))
```

- [ ] **步骤 3：运行测试，确认失败（红）**

```bash
bash scripts/test.sh; echo "exit=$?"
```

预期：含 `SCRIPT ERROR`（`Game` 尚无 `settlements`，`Rules` 尚无 `settlement_limit`）或 `FAIL ... test_new_game_has_home_settlement`，`exit=1`。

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
		"settlements": settlements.duplicate(true),
		"victory": victory, "log_lines": log_lines.duplicate(),
		"rng_state": str(rng.state),  # string: JSON numbers lose 64-bit precision
	}


## Inverse of to_dict(). JSON turns ints into floats, so convert back explicitly.
## Old saves without settlements get a home settlement.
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


## Sum of a numeric effect key over unlocked techs and built buildings.
static func sum_effect(g: Game, key: String) -> float:
	var total := 0.0
	for t in g.techs:
		total += float(g.data.techs[t].get("effects", {}).get(key, 0.0))
	for b in g.buildings:
		total += float(g.data.buildings[b["id"]].get("effects", {}).get(key, 0.0))
	return total


## Sum of a nested effect, e.g. sum_effect_entry(g, "job_bonus", "hunter").
static func sum_effect_entry(g: Game, key: String, entry: String) -> float:
	var total := 0.0
	for t in g.techs:
		total += float(g.data.techs[t].get("effects", {}).get(key, {}).get(entry, 0.0))
	for b in g.buildings:
		total += float(g.data.buildings[b["id"]].get("effects", {}).get(key, {}).get(entry, 0.0))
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


## Max workers that can be productive in a job (limited by terrain tiles or buildings,
## plus any job_capacity_bonus from techs/buildings).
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
	out["knowledge"] = (out["knowledge"] + g.population * KNOWLEDGE_PER_PERSON) * knowledge_multiplier(g)
	return out


static func food_consumption(g: Game) -> float:
	return g.population * FOOD_PER_PERSON
```

文件 `src/core/actions.gd`（完整内容，原样写入）：

```gdscript
class_name Actions
extends RefCounted
## Player commands. Each returns "" on success or a Chinese error message for the UI.
## Commands validate first and only mutate the game when valid.


static func assign_job(g: Game, job_id: String, delta: int) -> String:
	if not Rules.available_jobs(g).has(job_id):
		return "尚未掌握该职业"
	var current := int(g.jobs.get(job_id, 0))
	if delta > 0 and g.idle_workers() < delta:
		return "没有空闲的族人"
	if delta < 0 and current < -delta:
		return "该职业人数不足"
	g.jobs[job_id] = current + delta
	return ""


static func set_research(g: Game, tech_id: String) -> String:
	if not Rules.researchable_techs(g).has(tech_id):
		return "无法研究该科技"
	g.current_research = tech_id
	return ""


static func can_build(g: Game, building_id: String, cell: Vector2i) -> String:
	if not Rules.available_buildings(g).has(building_id):
		return "尚未解锁该建筑"
	var b: Dictionary = g.data.buildings[building_id]
	if not Rules.territory_cells(g).has(cell):
		return "只能建在领地内"
	if not b.get("terrains", []).has(g.map.get_terrain(cell)):
		return "地形不适合"
	for existing in g.buildings:
		if existing["x"] == cell.x and existing["y"] == cell.y:
			return "该地块已有建筑"
	var limit := int(b.get("limit", 0))
	if limit > 0 and Rules.count_buildings(g, building_id) >= limit:
		return "已达到数量上限"
	var cost: Dictionary = b.get("cost", {})
	for res in cost:
		if float(g.resources.get(res, 0.0)) < float(cost[res]):
			return "资源不足"
	return ""


static func build(g: Game, building_id: String, cell: Vector2i) -> String:
	var err := can_build(g, building_id, cell)
	if err != "":
		return err
	var cost: Dictionary = g.data.buildings[building_id].get("cost", {})
	for res in cost:
		g.resources[res] = float(g.resources[res]) - float(cost[res])
	g.buildings.append({"id": building_id, "x": cell.x, "y": cell.y})
	g.add_log("建成了%s。" % g.data.buildings[building_id]["name"])
	return ""


static func found_settlement(g: Game, cell: Vector2i) -> String:
	if g.settlements.size() >= Rules.settlement_limit(g):
		return "聚落数量已达上限"
	if not g.map.in_bounds(cell) or not g.map.is_land(cell):
		return "只能在陆地上建立聚落"
	for existing in g.buildings:
		if existing["x"] == cell.x and existing["y"] == cell.y:
			return "该地块已有建筑"
	for s in g.settlements:
		var center := Vector2i(int(s["x"]), int(s["y"]))
		if HexMath.distance(center, cell) != 4:
			return "新聚落必须距已有聚落恰好 4 格"
	var wood := Rules.sum_effect_entry(g, "settlement_cost", "wood")
	var stone := Rules.sum_effect_entry(g, "settlement_cost", "stone")
	if float(g.resources.get("wood", 0.0)) < wood or float(g.resources.get("stone", 0.0)) < stone:
		return "资源不足"
	g.resources["wood"] = float(g.resources["wood"]) - wood
	g.resources["stone"] = float(g.resources["stone"]) - stone
	g.settlements.append({"id": "settlement_%d" % g.settlements.size(), "x": cell.x, "y": cell.y})
	g.add_log("建立了新的聚落。")
	return ""
```

- [ ] **步骤 5：运行测试，确认通过（绿）**

```bash
bash scripts/test.sh; echo "exit=$?"
```

预期最后两行：`RESULT passed=79 failed=0` / `ALL TESTS PASSED`，`exit=0`。输出中不得出现 `SCRIPT ERROR` 或 `ERROR:`。

- [ ] **步骤 6：额外验证**

```bash
bash scripts/test.sh test_game | tail -3   # 预期：RESULT passed=7 failed=0 / ALL TESTS PASSED
bash scripts/test.sh test_rules_actions | tail -3   # 预期：RESULT passed=16 failed=0 / ALL TESTS PASSED
```

- [ ] **步骤 7：提交并合并**

```bash
git add -A
git status --short   # 核对：只有本任务的文件及其 .uid
git commit -m "<type>(<scope>): <描述>"
git switch main
git merge --no-ff task/T03-settlements-territory -m "merge: T03 多聚落状态与领地"
bash scripts/test.sh | tail -2
```

## 完成标准

- [ ] `bash scripts/test.sh` 输出 `RESULT passed=79 failed=0` 与 `ALL TESTS PASSED`
- [ ] 本任务列出的验证命令输出与预期一致
- [ ] `git status` 干净，已合并，README 状态已更新
- [ ] 按 AGENTS.md §8 报告

## 常见错误

- 旧存档没有 `settlements`；`from_dict` 必须默认生成 `home` 聚落。
- 新聚落必须距每个已有聚落恰好 4 格；否则领地不重叠，道路无法连通。
- `territory_cells` 必须去重，不能把重叠格重复计入。
