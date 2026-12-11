# T04 Q3 数据校准 + job_capacity_bonus

> 开始前先读 `AGENTS.md`。依赖：T03。分支：`task/T04-data-calibration-capacity`。
> 本文件代码已在 Godot 4.7.2 / M1 Max 的 `/tmp` 原型中按顺序验证（先红后绿）。**原样抄写，不要改进。**

**目标：** 按 SPEC §3 校准 `data/techs.json` 与 `data/buildings.json`，新增 `job_capacity_bonus` 效果键并在 `Rules`/`GameData` 中实现与校验。

**为什么：** Q3 要求相邻科技解锁间隔 ≤25 回合；`hunting_camp` 的 `job_capacity_bonus` 为 B2 提供猎人空位。所有数值只改 JSON，不硬编码 id。

**文件：**
- 修改：`data/techs.json`（下面给出修改后的完整文件）
- 修改：`data/buildings.json`（下面给出修改后的完整文件）
- 修改：`src/core/rules.gd`（下面给出修改后的完整文件）
- 修改：`src/core/game_data.gd`（下面给出修改后的完整文件）
- 修改：`tests/unit/test_simulation.gd`（下面给出修改后的完整文件）
- 修改：`tests/unit/test_rules_actions.gd`（下面给出修改后的完整文件）

## 步骤

- [ ] **步骤 1：确认基线并建分支**

```bash
git status --short          # 预期：无输出
git switch main
bash scripts/test.sh | tail -1   # 预期：ALL TESTS PASSED
git switch -c task/T04-data-calibration-capacity
```

- [ ] **步骤 2：先改测试（红）**

文件 `tests/unit/test_simulation.gd`（完整内容，原样写入）：

```gdscript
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


func test_victory_on_writing_stops_time() -> void:
	var g := _game()
	g.techs.assign(data.tech_order.filter(func(t): return t != "writing"))
	g.research_progress["writing"] = 1200.0
	Simulation._unlock_completed(g)
	assert_true(g.victory)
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
```

- [ ] **步骤 3：运行测试，确认失败（红）**

```bash
bash scripts/test.sh; echo "exit=$?"
```

预期：输出中含有

```
FAIL res://tests/unit/test_rules_actions.gd::test_job_capacity_bonus_from_hunting_camp -> expected <17> got <15>.
FAIL res://tests/unit/test_rules_actions.gd::test_unknown_job_capacity_bonus_detected -> expected true. []
FAIL res://tests/unit/test_simulation.gd::test_inspiration_grants_progress_once -> expected <40.0> got <60.0>.
RESULT passed=50 failed=3
```

最后一行为 `TESTS FAILED: ...`，`exit=1`。具体数值可能因种子地图不同略有差异，但上述三个测试必须失败。

- [ ] **步骤 4：写数据 `data/techs.json`**

文件 `data/techs.json`（完整内容，原样写入）：

```json
{
  "techs": [
    {"id": "fire", "name": "火", "era": "primitive", "cost": 40, "requires": [],
     "desc": "掌控火焰：取暖、驱兽、照明。", "inspiration": {"stat": "lightning_seen", "threshold": 1, "bonus": 1.0, "hint": "目睹一次雷击起火"},
     "effects": {"unlock_buildings": ["campfire"], "growth_bonus": 0.01}},
    {"id": "stone_tools", "name": "石器", "era": "primitive", "cost": 40, "requires": [],
     "desc": "打制石片，提高采集效率。", "inspiration": {"stat": "gather_total", "threshold": 60, "bonus": 0.5, "hint": "累计采集 60 份食物"},
     "effects": {"unlock_jobs": ["woodcutter"], "job_bonus": {"gatherer": 0.25}}},
    {"id": "foraging", "name": "采集知识", "era": "primitive", "cost": 50, "requires": [],
     "desc": "辨识可食用的植物与果实。", "inspiration": {"stat": "gather_total", "threshold": 120, "bonus": 0.5, "hint": "累计采集 120 份食物"},
     "effects": {"job_bonus": {"gatherer": 0.25}}},
    {"id": "hunting", "name": "狩猎", "era": "primitive", "cost": 80, "requires": ["stone_tools"],
     "desc": "集体围猎大型动物。", "inspiration": {"stat": "gather_total", "threshold": 100, "bonus": 0.7, "hint": "累计采集 100 份食物"},
     "effects": {"unlock_jobs": ["hunter"], "unlock_buildings": ["hunting_camp"]}},
    {"id": "spear", "name": "石矛", "era": "primitive", "cost": 120, "requires": ["hunting"],
     "desc": "带石尖的长矛，狩猎更安全。", "inspiration": {"stat": "hunt_total", "threshold": 50, "bonus": 0.5, "hint": "累计狩猎 50 份食物"},
     "effects": {"job_bonus": {"hunter": 0.5}}},
    {"id": "thatch_hut", "name": "茅草屋", "era": "primitive", "cost": 100, "requires": ["stone_tools"],
     "desc": "用树枝与茅草搭建居所。", "inspiration": {"stat": "wood_total", "threshold": 25, "bonus": 0.7, "hint": "累计伐木 25"},
     "effects": {"unlock_buildings": ["hut"]}},
    {"id": "cooking", "name": "烹饪", "era": "primitive", "cost": 120, "requires": ["fire"],
     "desc": "熟食更易消化，人口增长更快。", "inspiration": {},
     "effects": {"growth_bonus": 0.02, "job_bonus": {"gatherer": 0.1, "hunter": 0.1}}},
    {"id": "clothing", "name": "兽皮衣物", "era": "primitive", "cost": 140, "requires": ["hunting"],
     "desc": "抵御严寒。", "inspiration": {},
     "effects": {"event_resist": {"harsh_winter": 0.5}}},
    {"id": "oral_tradition", "name": "口述传统", "era": "primitive", "cost": 160, "requires": ["fire"],
     "desc": "围着篝火讲述经验与故事。", "inspiration": {"stat": "gather_total", "threshold": 150, "bonus": 0.6, "hint": "累计采集 150 份食物"},
     "effects": {"unlock_jobs": ["elder"], "knowledge_bonus": 0.25}},
    {"id": "quarrying", "name": "采石", "era": "primitive", "cost": 120, "requires": ["stone_tools"],
     "desc": "从山丘开采石料。", "inspiration": {},
     "effects": {"unlock_jobs": ["stonecutter"]}},
    {"id": "bow", "name": "弓箭", "era": "primitive", "cost": 300, "requires": ["spear"],
     "desc": "远程狩猎。", "inspiration": {"stat": "hunt_total", "threshold": 300, "bonus": 0.5, "hint": "累计狩猎 300 份食物"},
     "effects": {"job_bonus": {"hunter": 0.5}}},
    {"id": "tribal_council", "name": "部落议事", "era": "primitive", "cost": 240, "requires": ["oral_tradition"],
     "desc": "长老议事，部落可管理更大的领地。", "inspiration": {},
     "effects": {"territory_radius": 1}},
    {"id": "canoe", "name": "独木舟", "era": "primitive", "cost": 200, "requires": ["stone_tools"],
     "desc": "掏空树干做船，在水边捕鱼。", "inspiration": {},
     "effects": {"unlock_jobs": ["fisher"]}},
    {"id": "agriculture", "name": "农业", "era": "agricultural", "cost": 300, "requires": ["foraging", "fire"],
     "desc": "播种与收获，人类定居的开端。", "inspiration": {"stat": "gather_total", "threshold": 600, "bonus": 0.3, "hint": "累计采集 600 份食物"},
     "effects": {"unlock_jobs": ["farmer"], "unlock_buildings": ["farm"]}},
    {"id": "pottery", "name": "陶器", "era": "agricultural", "cost": 440, "requires": ["agriculture"],
     "desc": "烧制陶罐储存粮食。", "inspiration": {},
     "effects": {"unlock_buildings": ["granary"]}},
    {"id": "animal_husbandry", "name": "畜牧", "era": "agricultural", "cost": 500, "requires": ["agriculture", "hunting"],
     "desc": "驯养动物。", "inspiration": {"stat": "hunt_total", "threshold": 500, "bonus": 0.3, "hint": "累计狩猎 500 份食物"},
     "effects": {"unlock_buildings": ["pasture"]}},
    {"id": "irrigation", "name": "灌溉", "era": "agricultural", "cost": 600, "requires": ["agriculture"],
     "desc": "引河水灌溉农田。", "inspiration": {"stat": "farm_total", "threshold": 200, "bonus": 0.4, "hint": "累计耕种收获 200 份食物"},
     "effects": {"job_bonus": {"farmer": 0.5}}},
    {"id": "mud_brick", "name": "泥砖", "era": "agricultural", "cost": 540, "requires": ["pottery", "thatch_hut"],
     "desc": "晒制泥砖，建造更坚固的房屋。", "inspiration": {},
     "effects": {"unlock_buildings": ["brick_house"]}},
    {"id": "weaving", "name": "纺织", "era": "agricultural", "cost": 500, "requires": ["agriculture", "clothing"],
     "desc": "织布制衣。", "inspiration": {},
     "effects": {"growth_bonus": 0.01, "event_resist": {"harsh_winter": 0.25}}},
    {"id": "calendar", "name": "历法", "era": "agricultural", "cost": 700, "requires": ["agriculture", "oral_tradition"],
     "desc": "观察天象，把握农时。", "inspiration": {"stat": "elder_total", "threshold": 150, "bonus": 0.4, "hint": "长老累计产出 150 知识"},
     "effects": {"job_bonus": {"farmer": 0.25}}},
    {"id": "writing", "name": "文字", "era": "agricultural", "cost": 1200, "requires": ["calendar", "pottery", "tribal_council"],
     "desc": "刻画符号记录语言——文明的曙光。", "inspiration": {"stat": "elder_total", "threshold": 200, "bonus": 0.5, "hint": "长老累计产出 200 知识"},
     "effects": {"knowledge_bonus": 0.5}}
  ]
}
```

- [ ] **步骤 5：写数据 `data/buildings.json`**

文件 `data/buildings.json`（完整内容，原样写入）：

```json
{
  "buildings": [
    {"id": "campfire",      "name": "篝火",   "cost": {"wood": 10},              "terrains": ["plains", "grassland", "forest", "hills"], "limit": 1, "effects": {"growth_bonus": 0.02}},
    {"id": "hut",           "name": "茅草屋", "cost": {"wood": 20},              "terrains": ["plains", "grassland", "forest", "hills"], "limit": 0, "effects": {"housing": 5}},
    {"id": "hunting_camp",  "name": "狩猎营地", "cost": {"wood": 15},            "terrains": ["forest", "grassland"], "limit": 3, "effects": {"job_bonus": {"hunter": 0.2}, "job_capacity_bonus": {"hunter": 2}}},
    {"id": "granary",       "name": "粮仓",   "cost": {"wood": 20, "stone": 20}, "terrains": ["plains", "grassland", "hills"], "limit": 0, "effects": {"storage": {"food": 200}}},
    {"id": "farm",          "name": "农田",   "cost": {"wood": 10},              "terrains": ["plains", "grassland"], "limit": 0, "effects": {}},
    {"id": "pasture",       "name": "牧场",   "cost": {"wood": 20},              "terrains": ["plains", "grassland", "hills"], "limit": 0, "effects": {"produce": {"food": 3.0}}},
    {"id": "brick_house",   "name": "泥砖房", "cost": {"wood": 10, "stone": 15}, "terrains": ["plains", "grassland", "hills"], "limit": 0, "effects": {"housing": 10}}
  ]
}
```

- [ ] **步骤 6：写实现 `src/core/rules.gd`**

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


static func territory_cells(g: Game) -> Array[Vector2i]:
	return g.map.cells_in_radius(g.territory_center, territory_radius(g))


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

- [ ] **步骤 7：写实现 `src/core/game_data.gd`**

文件 `src/core/game_data.gd`（完整内容，原样写入）：

```gdscript
class_name GameData
extends RefCounted
## All static game content, loaded from res://data/*.json.
## Use GameData.load_from_dir("res://data") in the game; tests may use from_raw().
## After loading, check `errors` – it must be empty for valid content.

const FILES := ["terrain", "eras", "jobs", "buildings", "techs", "events"]

var terrains: Array = []          # Array of terrain dicts, index == terrain id byte in WorldMap
var terrain_index: Dictionary = {} # terrain id String -> int index
var eras: Array = []
var start_year: int = 0
var victory_tech: String = ""
var jobs: Dictionary = {}          # id -> dict
var start_jobs: Array = []
var buildings: Dictionary = {}     # id -> dict
var techs: Dictionary = {}         # id -> dict
var tech_order: Array[String] = [] # tech ids in file order (for UI)
var events: Array = []
var errors: Array[String] = []


static func load_from_dir(dir: String) -> GameData:
	var raw := {}
	var load_errors: Array[String] = []
	for name in FILES:
		var path := "%s/%s.json" % [dir, name]
		var text := FileAccess.get_file_as_string(path)
		if text == "":
			load_errors.append("cannot read %s" % path)
			continue
		var parsed = JSON.parse_string(text)
		if typeof(parsed) != TYPE_DICTIONARY:
			load_errors.append("invalid JSON in %s" % path)
			continue
		raw[name] = parsed
	var data := GameData.from_raw(raw)
	data.errors = load_errors + data.errors
	return data


## Build from already-parsed JSON dictionaries keyed by file name (see FILES).
static func from_raw(raw: Dictionary) -> GameData:
	var d := GameData.new()
	for name in FILES:
		if not raw.has(name):
			d.errors.append("missing data file: %s" % name)
			return d
	d.terrains = raw["terrain"].get("terrains", [])
	for i in d.terrains.size():
		d.terrain_index[d.terrains[i]["id"]] = i
	d.eras = raw["eras"].get("eras", [])
	d.start_year = int(raw["eras"].get("start_year", 0))
	d.victory_tech = raw["eras"].get("victory_tech", "")
	for j in raw["jobs"].get("jobs", []):
		d.jobs[j["id"]] = j
	d.start_jobs = raw["jobs"].get("start_jobs", [])
	for b in raw["buildings"].get("buildings", []):
		d.buildings[b["id"]] = b
	for t in raw["techs"].get("techs", []):
		d.techs[t["id"]] = t
		d.tech_order.append(t["id"])
	d.events = raw["events"].get("events", [])
	d._validate()
	return d


func era_index(era_id: String) -> int:
	for i in eras.size():
		if eras[i]["id"] == era_id:
			return i
	return -1


func _validate() -> void:
	for job_id in jobs:
		for t in jobs[job_id].get("terrains", []):
			if not terrain_index.has(t):
				errors.append("job %s: unknown terrain %s" % [job_id, t])
		var b: String = jobs[job_id].get("building", "")
		if b != "" and not buildings.has(b):
			errors.append("job %s: unknown building %s" % [job_id, b])
	for j in start_jobs:
		if not jobs.has(j):
			errors.append("start_jobs: unknown job %s" % j)
	for b_id in buildings:
		for t in buildings[b_id].get("terrains", []):
			if not terrain_index.has(t):
				errors.append("building %s: unknown terrain %s" % [b_id, t])
		for j in buildings[b_id].get("effects", {}).get("job_capacity_bonus", {}):
			if not jobs.has(j):
				errors.append("building %s: job_capacity_bonus for unknown job %s" % [b_id, j])
	for era in eras:
		if not techs.has(era.get("advance_tech", "")):
			errors.append("era %s: unknown advance_tech" % era.get("id", "?"))
	if not techs.has(victory_tech):
		errors.append("unknown victory_tech %s" % victory_tech)
	for tech_id in techs:
		var t: Dictionary = techs[tech_id]
		if era_index(t.get("era", "")) < 0:
			errors.append("tech %s: unknown era" % tech_id)
		if float(t.get("cost", 0)) <= 0:
			errors.append("tech %s: cost must be > 0" % tech_id)
		for r in t.get("requires", []):
			if not techs.has(r):
				errors.append("tech %s: unknown prerequisite %s" % [tech_id, r])
		var fx: Dictionary = t.get("effects", {})
		for j in fx.get("unlock_jobs", []):
			if not jobs.has(j):
				errors.append("tech %s: unlocks unknown job %s" % [tech_id, j])
		for b in fx.get("unlock_buildings", []):
			if not buildings.has(b):
				errors.append("tech %s: unlocks unknown building %s" % [tech_id, b])
		for j in fx.get("job_bonus", {}):
			if not jobs.has(j):
				errors.append("tech %s: job_bonus for unknown job %s" % [tech_id, j])
		for j in fx.get("job_capacity_bonus", {}):
			if not jobs.has(j):
				errors.append("tech %s: job_capacity_bonus for unknown job %s" % [tech_id, j])
	for e in events:
		for key in ["requires_tech", "forbids_tech"]:
			var ref: String = e.get(key, "")
			if ref != "" and not techs.has(ref):
				errors.append("event %s: %s unknown tech %s" % [e.get("id", "?"), key, ref])
	_check_cycles()


func _check_cycles() -> void:
	# 0 = unvisited, 1 = visiting, 2 = done
	var state := {}
	for tech_id in techs:
		if _visit(tech_id, state):
			errors.append("tech prerequisite cycle involving %s" % tech_id)
			return


func _visit(tech_id: String, state: Dictionary) -> bool:
	var s: int = state.get(tech_id, 0)
	if s == 1:
		return true
	if s == 2:
		return false
	state[tech_id] = 1
	for r in techs[tech_id].get("requires", []):
		if techs.has(r) and _visit(r, state):
			return true
	state[tech_id] = 2
	return false
```

- [ ] **步骤 8：写测试 `tests/unit/test_rules_actions.gd`（修改后的完整文件）**

文件 `tests/unit/test_rules_actions.gd`（完整内容，原样写入）：

```gdscript
extends TestCase

var data := GameData.load_from_dir("res://data")


func _game() -> Game:
	return Game.new_game(data, 1)


func test_base_values() -> void:
	var g := _game()
	assert_eq(Rules.housing(g), Rules.BASE_HOUSING)
	assert_eq(Rules.storage(g, "food"), Rules.BASE_STORAGE)
	assert_eq(Rules.territory_radius(g), 2)
	assert_eq(Rules.territory_cells(g).size(), 19)
	assert_eq(Rules.available_jobs(g), ["gatherer"] as Array[String])
	assert_eq(Rules.available_buildings(g).size(), 0)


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

- [ ] **步骤 9：运行测试，确认通过（绿）**

```bash
bash scripts/test.sh; echo "exit=$?"
```

预期最后两行：

```
RESULT passed=60 failed=0
ALL TESTS PASSED
```

`exit=0`。输出中**不得**出现任何 `SCRIPT ERROR` 或 `ERROR:` 行。

- [ ] **步骤 10：额外验证（平衡测试与试玩）**

```bash
bash scripts/test.sh test_balance | tail -8
```

预期：`balance seed=1 ticks=260` … `seed=5 ticks=288`，全部 ≥250；最后 `RESULT passed=1 failed=0` / `ALL TESTS PASSED`。

```bash
godot --headless --path . --script res://tools/playtest.gd -- --seeds=1-2 --out=/tmp/m1.5-q3.md
```

预期：`playtest wrote ... (8 records, 0 violations)`，报告中 Q3 实测 ≤25。

- [ ] **步骤 11：提交并合并**

```bash
git add -A
git status --short   # 核对：只应出现 data/techs.json、data/buildings.json、src/core/rules.gd、src/core/game_data.gd、tests/unit/test_simulation.gd、tests/unit/test_rules_actions.gd
git commit -m "feat(data): calibrate tech costs and add job_capacity_bonus"
git switch main
git merge --no-ff task/T04-data-calibration-capacity -m "merge: T04 data calibration capacity"
bash scripts/test.sh | tail -2
```

预期：合并后最后一行仍为 `ALL TESTS PASSED`。然后更新 README 状态并单独提交。

## 完成标准

- [ ] `bash scripts/test.sh` 输出 `RESULT passed=60 failed=0` 与 `ALL TESTS PASSED`
- [ ] `Rules.job_capacity(g, "hunter")` 在建成狩猎营地后增加 2
- [ ] `GameData` 对未知职业的 `job_capacity_bonus` 报错
- [ ] 平衡测试种子 1–5 全部 ≥250 回合且通关
- [ ] `git status` 干净，任务已合并到 main，README 状态已更新
- [ ] 按 AGENTS.md §8 输出报告，贴出真实命令输出

## 常见错误

- JSON 数字是 float；`int(...)` 转换后再与整数比较。
- `thatch_hut` 的 `inspiration` 必须保留 `hint`，否则 `TechPanel.refresh` 访问 `insp["hint"]` 会 `SCRIPT ERROR`。
- `job_capacity_bonus` 的值是整数；`sum_effect_entry` 返回 float，最后用 `int(...)`。
- 测试文件中的 `fire` 进度断言改为 40.0，`writing` 进度断言改为 1200.0；这是任务明确要求的测试修改。
- 不要修改 `tests/unit/test_balance.gd` 的 `MIN_TICKS`/`MAX_TICKS`。
