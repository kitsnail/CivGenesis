# T03 内容数据与加载校验 GameData

> 开始前先读 `AGENTS.md`。依赖：T01。分支：`task/T03-game-data`。
> 本文件中的代码已于 2026-12-12 在 Godot 4.7.2 / M1 Max 上按任务顺序逐个验证（先红后绿）。**原样抄写，不要改进。**

**目标：** 写入 MVP 的全部内容数据（8 种地形、2 个时代、7 种职业、7 种建筑、21 项科技、5 个事件），并实现加载与引用完整性校验。

**为什么：** GDD §6：游戏是数据驱动的。校验器让任何拼错的 id、前置环都在测试阶段暴露，而不是在玩家面前崩溃。

**文件：**
- 新建：`data/terrain.json`
- 新建：`data/eras.json`
- 新建：`data/jobs.json`
- 新建：`data/buildings.json`
- 新建：`data/techs.json`
- 新建：`data/events.json`
- 新建：`src/core/game_data.gd`
- 测试：`tests/unit/test_game_data.gd`

## 步骤

- [ ] **步骤 1：确认基线并建分支**

```bash
git status --short          # 预期：无输出
git switch main
bash scripts/test.sh | tail -1   # 预期：ALL TESTS PASSED
git switch -c task/T03-game-data
```

- [ ] **步骤 2：写测试 `tests/unit/test_game_data.gd`**

文件 `tests/unit/test_game_data.gd`（完整内容，原样写入）：

```gdscript
extends TestCase


func _raw_minimal() -> Dictionary:
	return {
		"terrain": {"terrains": [{"id": "plains", "land": true}]},
		"eras": {"eras": [{"id": "e1", "years_per_tick": 10, "advance_tech": "a"}], "start_year": -100, "victory_tech": "b"},
		"jobs": {"jobs": [{"id": "gatherer", "produces": {"food": 1.0}, "terrains": ["plains"], "workers_per_tile": 2}], "start_jobs": ["gatherer"]},
		"buildings": {"buildings": [{"id": "hut", "cost": {"wood": 1}, "terrains": ["plains"], "effects": {"housing": 5}}]},
		"techs": {"techs": [
			{"id": "a", "era": "e1", "cost": 10, "requires": []},
			{"id": "b", "era": "e1", "cost": 10, "requires": ["a"], "effects": {"unlock_buildings": ["hut"]}},
		]},
		"events": {"events": []},
	}


func test_real_data_is_valid() -> void:
	var d := GameData.load_from_dir("res://data")
	assert_eq(d.errors.size(), 0, str(d.errors))
	assert_true(d.techs.size() >= 20, "expected >= 20 techs")
	assert_true(d.techs.has(d.victory_tech))


func test_minimal_raw_is_valid() -> void:
	var d := GameData.from_raw(_raw_minimal())
	assert_eq(d.errors.size(), 0, str(d.errors))
	assert_eq(d.terrain_index["plains"], 0)
	assert_eq(d.tech_order, ["a", "b"] as Array[String])


func test_unknown_prerequisite_detected() -> void:
	var raw := _raw_minimal()
	raw["techs"]["techs"][1]["requires"] = ["nope"]
	var d := GameData.from_raw(raw)
	assert_true(str(d.errors).contains("unknown prerequisite nope"), str(d.errors))


func test_cycle_detected() -> void:
	var raw := _raw_minimal()
	raw["techs"]["techs"][0]["requires"] = ["b"]
	var d := GameData.from_raw(raw)
	assert_true(str(d.errors).contains("cycle"), str(d.errors))


func test_unknown_unlock_detected() -> void:
	var raw := _raw_minimal()
	raw["techs"]["techs"][1]["effects"] = {"unlock_buildings": ["castle"]}
	var d := GameData.from_raw(raw)
	assert_true(str(d.errors).contains("unknown building castle"), str(d.errors))
```


- [ ] **步骤 3：运行测试，确认失败（红）**

```bash
bash scripts/test.sh; echo "exit=$?"
```
预期：输出中含有

```
SCRIPT ERROR: Parse Error: Identifier "GameData" not declared in the current scope.
```
最后一行为 `TESTS FAILED: ...`，`exit=1`。这证明测试确实在检查尚不存在的代码。若失败信息不同，先查明原因再继续。

- [ ] **步骤 4：写实现 `data/terrain.json`**

文件 `data/terrain.json`（完整内容，原样写入）：

```json
{
  "terrains": [
    {"id": "ocean",     "name": "深海", "color": "#1d4e89", "land": false},
    {"id": "coast",     "name": "浅海", "color": "#3f7fbf", "land": false},
    {"id": "plains",    "name": "平原", "color": "#c9c27a", "land": true},
    {"id": "grassland", "name": "草原", "color": "#8dbf5a", "land": true},
    {"id": "forest",    "name": "森林", "color": "#2f6b34", "land": true},
    {"id": "hills",     "name": "丘陵", "color": "#9a8259", "land": true},
    {"id": "mountain",  "name": "高山", "color": "#6f6a66", "land": true},
    {"id": "river",     "name": "河流", "color": "#5aa9e6", "land": true}
  ]
}
```


- [ ] **步骤 5：写实现 `data/eras.json`**

文件 `data/eras.json`（完整内容，原样写入）：

```json
{
  "eras": [
    {"id": "primitive",    "name": "原始时代", "years_per_tick": 20, "advance_tech": "agriculture"},
    {"id": "agricultural", "name": "农业时代", "years_per_tick": 10, "advance_tech": "writing"}
  ],
  "start_year": -12000,
  "victory_tech": "writing"
}
```


- [ ] **步骤 6：写实现 `data/jobs.json`**

文件 `data/jobs.json`（完整内容，原样写入）：

```json
{
  "jobs": [
    {"id": "gatherer",    "name": "采集者", "produces": {"food": 1.5},      "terrains": ["plains", "grassland", "forest", "river"], "workers_per_tile": 2, "stat": "gather_total"},
    {"id": "hunter",      "name": "猎人",   "produces": {"food": 2.5},      "terrains": ["forest", "grassland"], "workers_per_tile": 1, "stat": "hunt_total"},
    {"id": "woodcutter",  "name": "伐木工", "produces": {"wood": 1.0},      "terrains": ["forest"], "workers_per_tile": 2, "stat": "wood_total"},
    {"id": "stonecutter", "name": "采石工", "produces": {"stone": 0.8},     "terrains": ["hills", "mountain"], "workers_per_tile": 2, "stat": "stone_total"},
    {"id": "fisher",      "name": "渔民",   "produces": {"food": 2.0},      "terrains": ["coast", "river"], "workers_per_tile": 2, "stat": "fish_total"},
    {"id": "elder",       "name": "长老",   "produces": {"knowledge": 1.0}, "terrains": [], "workers_per_tile": 0, "stat": "elder_total"},
    {"id": "farmer",      "name": "农民",   "produces": {"food": 3.0},      "terrains": [], "workers_per_tile": 0, "building": "farm", "workers_per_building": 3, "stat": "farm_total"}
  ],
  "start_jobs": ["gatherer"]
}
```


- [ ] **步骤 7：写实现 `data/buildings.json`**

文件 `data/buildings.json`（完整内容，原样写入）：

```json
{
  "buildings": [
    {"id": "campfire",      "name": "篝火",   "cost": {"wood": 10},              "terrains": ["plains", "grassland", "forest", "hills"], "limit": 1, "effects": {"growth_bonus": 0.02}},
    {"id": "hut",           "name": "茅草屋", "cost": {"wood": 20},              "terrains": ["plains", "grassland", "forest", "hills"], "limit": 0, "effects": {"housing": 5}},
    {"id": "hunting_camp",  "name": "狩猎营地", "cost": {"wood": 15},            "terrains": ["forest", "grassland"], "limit": 3, "effects": {"job_bonus": {"hunter": 0.2}}},
    {"id": "granary",       "name": "粮仓",   "cost": {"wood": 20, "stone": 20}, "terrains": ["plains", "grassland", "hills"], "limit": 0, "effects": {"storage": {"food": 200}}},
    {"id": "farm",          "name": "农田",   "cost": {"wood": 10},              "terrains": ["plains", "grassland"], "limit": 0, "effects": {}},
    {"id": "pasture",       "name": "牧场",   "cost": {"wood": 20},              "terrains": ["plains", "grassland", "hills"], "limit": 0, "effects": {"produce": {"food": 3.0}}},
    {"id": "brick_house",   "name": "泥砖房", "cost": {"wood": 10, "stone": 15}, "terrains": ["plains", "grassland", "hills"], "limit": 0, "effects": {"housing": 10}}
  ]
}
```


- [ ] **步骤 8：写实现 `data/techs.json`**

文件 `data/techs.json`（完整内容，原样写入）：

```json
{
  "techs": [
    {"id": "fire", "name": "火", "era": "primitive", "cost": 60, "requires": [],
     "desc": "掌控火焰：取暖、驱兽、照明。", "inspiration": {"stat": "lightning_seen", "threshold": 1, "bonus": 1.0, "hint": "目睹一次雷击起火"},
     "effects": {"unlock_buildings": ["campfire"], "growth_bonus": 0.01}},
    {"id": "stone_tools", "name": "石器", "era": "primitive", "cost": 40, "requires": [],
     "desc": "打制石片，提高采集效率。", "inspiration": {"stat": "gather_total", "threshold": 60, "bonus": 0.5, "hint": "累计采集 60 份食物"},
     "effects": {"unlock_jobs": ["woodcutter"], "job_bonus": {"gatherer": 0.25}}},
    {"id": "foraging", "name": "采集知识", "era": "primitive", "cost": 50, "requires": [],
     "desc": "辨识可食用的植物与果实。", "inspiration": {"stat": "gather_total", "threshold": 120, "bonus": 0.5, "hint": "累计采集 120 份食物"},
     "effects": {"job_bonus": {"gatherer": 0.25}}},
    {"id": "hunting", "name": "狩猎", "era": "primitive", "cost": 80, "requires": ["stone_tools"],
     "desc": "集体围猎大型动物。", "inspiration": {},
     "effects": {"unlock_jobs": ["hunter"], "unlock_buildings": ["hunting_camp"]}},
    {"id": "spear", "name": "石矛", "era": "primitive", "cost": 120, "requires": ["hunting"],
     "desc": "带石尖的长矛，狩猎更安全。", "inspiration": {"stat": "hunt_total", "threshold": 50, "bonus": 0.5, "hint": "累计狩猎 50 份食物"},
     "effects": {"job_bonus": {"hunter": 0.5}}},
    {"id": "thatch_hut", "name": "茅草屋", "era": "primitive", "cost": 100, "requires": ["stone_tools"],
     "desc": "用树枝与茅草搭建居所。", "inspiration": {"stat": "wood_total", "threshold": 40, "bonus": 0.5, "hint": "累计伐木 40"},
     "effects": {"unlock_buildings": ["hut"]}},
    {"id": "cooking", "name": "烹饪", "era": "primitive", "cost": 120, "requires": ["fire"],
     "desc": "熟食更易消化，人口增长更快。", "inspiration": {},
     "effects": {"growth_bonus": 0.02, "job_bonus": {"gatherer": 0.1, "hunter": 0.1}}},
    {"id": "clothing", "name": "兽皮衣物", "era": "primitive", "cost": 140, "requires": ["hunting"],
     "desc": "抵御严寒。", "inspiration": {},
     "effects": {"event_resist": {"harsh_winter": 0.5}}},
    {"id": "oral_tradition", "name": "口述传统", "era": "primitive", "cost": 160, "requires": ["fire"],
     "desc": "围着篝火讲述经验与故事。", "inspiration": {},
     "effects": {"unlock_jobs": ["elder"], "knowledge_bonus": 0.25}},
    {"id": "quarrying", "name": "采石", "era": "primitive", "cost": 120, "requires": ["stone_tools"],
     "desc": "从山丘开采石料。", "inspiration": {},
     "effects": {"unlock_jobs": ["stonecutter"]}},
    {"id": "bow", "name": "弓箭", "era": "primitive", "cost": 240, "requires": ["spear"],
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
    {"id": "pottery", "name": "陶器", "era": "agricultural", "cost": 300, "requires": ["agriculture"],
     "desc": "烧制陶罐储存粮食。", "inspiration": {},
     "effects": {"unlock_buildings": ["granary"]}},
    {"id": "animal_husbandry", "name": "畜牧", "era": "agricultural", "cost": 360, "requires": ["agriculture", "hunting"],
     "desc": "驯养动物。", "inspiration": {"stat": "hunt_total", "threshold": 500, "bonus": 0.3, "hint": "累计狩猎 500 份食物"},
     "effects": {"unlock_buildings": ["pasture"]}},
    {"id": "irrigation", "name": "灌溉", "era": "agricultural", "cost": 440, "requires": ["agriculture"],
     "desc": "引河水灌溉农田。", "inspiration": {"stat": "farm_total", "threshold": 200, "bonus": 0.4, "hint": "累计耕种收获 200 份食物"},
     "effects": {"job_bonus": {"farmer": 0.5}}},
    {"id": "mud_brick", "name": "泥砖", "era": "agricultural", "cost": 400, "requires": ["pottery", "thatch_hut"],
     "desc": "晒制泥砖，建造更坚固的房屋。", "inspiration": {},
     "effects": {"unlock_buildings": ["brick_house"]}},
    {"id": "weaving", "name": "纺织", "era": "agricultural", "cost": 360, "requires": ["agriculture", "clothing"],
     "desc": "织布制衣。", "inspiration": {},
     "effects": {"growth_bonus": 0.01, "event_resist": {"harsh_winter": 0.25}}},
    {"id": "calendar", "name": "历法", "era": "agricultural", "cost": 520, "requires": ["agriculture", "oral_tradition"],
     "desc": "观察天象，把握农时。", "inspiration": {"stat": "elder_total", "threshold": 150, "bonus": 0.4, "hint": "长老累计产出 150 知识"},
     "effects": {"job_bonus": {"farmer": 0.25}}},
    {"id": "writing", "name": "文字", "era": "agricultural", "cost": 800, "requires": ["calendar", "pottery", "tribal_council"],
     "desc": "刻画符号记录语言——文明的曙光。", "inspiration": {},
     "effects": {"knowledge_bonus": 0.5}}
  ]
}
```


- [ ] **步骤 9：写实现 `data/events.json`**

文件 `data/events.json`（完整内容，原样写入）：

```json
{
  "events": [
    {"id": "lightning_fire", "name": "雷击森林起火", "chance": 0.06, "requires_tech": "", "forbids_tech": "fire",
     "text": "雷电劈中了森林，族人第一次近距离看到了火焰。", "effects": {"stats": {"lightning_seen": 1}}},
    {"id": "harsh_winter", "name": "严冬", "chance": 0.04, "requires_tech": "", "forbids_tech": "",
     "text": "严冬来袭，食物储备大量消耗。", "effects": {"resources_per_pop": {"food": -2.0}}},
    {"id": "bountiful_season", "name": "丰饶之季", "chance": 0.05, "requires_tech": "", "forbids_tech": "",
     "text": "果实累累，猎物丰盛。", "effects": {"resources": {"food": 30}}},
    {"id": "sickness", "name": "疾病", "chance": 0.02, "requires_tech": "", "forbids_tech": "",
     "text": "一场疾病在部落中蔓延。", "effects": {"population_fraction": -0.1}},
    {"id": "wandering_family", "name": "流浪的家族", "chance": 0.03, "requires_tech": "fire", "forbids_tech": "",
     "text": "被篝火吸引，一个流浪家族加入了部落。", "effects": {"population": 3}}
  ]
}
```


- [ ] **步骤 10：写实现 `src/core/game_data.gd`**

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


- [ ] **步骤 11：运行测试，确认通过（绿）**

```bash
bash scripts/test.sh; echo "exit=$?"
```
预期最后两行：

```
RESULT passed=12 failed=0
ALL TESTS PASSED
```
`exit=0`。输出中**不得**出现任何 `SCRIPT ERROR` 或 `ERROR:` 行。

- [ ] **额外验证：JSON 语法。**

```bash
for f in data/*.json; do python3 -c "import json,sys; json.load(open(sys.argv[1]))" "$f" && echo "ok $f"; done
```
预期：6 行 `ok data/xxx.json`。

- [ ] **步骤 12：提交并合并**

```bash
git add -A
git status --short   # 核对：只应出现本任务的文件 data/terrain.json data/eras.json data/jobs.json data/buildings.json data/techs.json data/events.json src/core/game_data.gd tests/unit/test_game_data.gd 及其 .uid（A 开头）
git commit -m "feat(data): add MVP content data and GameData loader with validation"
git switch main
git merge --no-ff task/T03-game-data -m "merge: T03 game-data"
bash scripts/test.sh | tail -2
```
预期：合并后最后一行仍为 `ALL TESTS PASSED`。然后按 AGENTS.md §3 第 8 步更新 `docs/plans/mvp/README.md` 的任务状态并单独提交。

## 完成标准

- [ ] `bash scripts/test.sh` 输出 `RESULT passed=12 failed=0` 与 `ALL TESTS PASSED`
- [ ] 上方「额外验证」各项的实际输出与预期一致
- [ ] `git status` 干净，任务已合并到 main，README 状态已更新
- [ ] 按 AGENTS.md §8 输出报告，贴出真实命令输出

## 常见错误

- JSON 中的中文要保存为 UTF-8。
- `terrain.json` 中地形的**顺序就是地图字节值**，之后不可随意调换顺序（会让旧存档的地图变化——虽然地图由种子重建，但 `WorldMap.tiles` 的比较会受影响）。
- 科技的 `cost` 已经是平衡后的数值（2026-12-12 调整为最初设计的 2 倍），不要改。

- 任何问题先看第一个 `SCRIPT ERROR` 的文件与行号；再与本文件代码逐行比对（Tab 缩进、漏行、拼写）。
- 同一问题 3 次未解决 → 按 AGENTS.md §7 写 `docs/blocked/T03.md` 并停止。
