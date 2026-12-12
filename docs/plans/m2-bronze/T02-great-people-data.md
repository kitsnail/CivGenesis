# T02 GameData 伟人加载与校验

> 开始前先读 `AGENTS.md`。依赖：T01。分支：`task/T02-great-people-data`。

**目标：** 让 `GameData` 加载 `data/great_people.json`，并校验 `unlock_tech`、`job_bonus`/`job_capacity_bonus` 职业以及新效果键 `settlement_limit`、`settlement_cost`、`trade_bonus`。

**为什么：** SPEC §4.4、§4.9。伟人是全局独特人物，必须由数据驱动；新效果键若不在 `GameData` 校验，未知引用会静默通过。

**文件：**
- 修改：`src/core/game_data.gd`
- 修改：`tests/unit/test_game_data.gd`

## 步骤

- [ ] **步骤 1：确认基线并建分支**

```bash
git status --short          # 预期：无输出
git switch main
bash scripts/test.sh | tail -1   # 预期：ALL TESTS PASSED
git switch -c task/T02-great-people-data
```

- [ ] **步骤 2：写测试**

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
	assert_true(d.techs.size() >= 28, "expected >= 28 techs")
	assert_true(d.techs.has(d.victory_tech))
	assert_eq(d.eras.size(), 3)
	assert_eq(d.victory_tech, "bronze_city")
	assert_true(d.techs.has("bronze_city"))


func test_real_great_people_loaded() -> void:
	var d := GameData.load_from_dir("res://data")
	assert_eq(d.great_people.size(), 2)
	assert_eq(d.great_people_order, ["architect", "merchant"] as Array[String])
	assert_true(d.great_people["architect"]["unlock_tech"] == "great_people")
	assert_true(d.great_people["merchant"]["unlock_tech"] == "trade")


func test_minimal_raw_is_valid() -> void:
	var d := GameData.from_raw(_raw_minimal())
	assert_eq(d.errors.size(), 0, str(d.errors))
	assert_eq(d.terrain_index["plains"], 0)
	assert_eq(d.tech_order, ["a", "b"] as Array[String])
	assert_eq(d.great_people.size(), 0)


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


func test_unknown_great_people_unlock_detected() -> void:
	var raw := _raw_minimal()
	raw["great_people"] = {"great_people": [
		{"id": "gp", "name": "gp", "unlock_tech": "nope", "effects": {}},
	]}
	var d := GameData.from_raw(raw)
	assert_true(str(d.errors).contains("unknown unlock_tech nope"), str(d.errors))


func test_unknown_great_people_job_bonus_detected() -> void:
	var raw := _raw_minimal()
	raw["great_people"] = {"great_people": [
		{"id": "gp", "name": "gp", "unlock_tech": "a", "effects": {"job_bonus": {"nope": 1}}},
	]}
	var d := GameData.from_raw(raw)
	assert_true(str(d.errors).contains("job_bonus for unknown job nope"), str(d.errors))


func test_invalid_settlement_cost_resource_detected() -> void:
	var raw := _raw_minimal()
	raw["techs"]["techs"][1]["effects"] = {"settlement_cost": {"gold": 1}}
	var d := GameData.from_raw(raw)
	assert_true(str(d.errors).contains("unknown resource gold"), str(d.errors))


func test_negative_trade_bonus_detected() -> void:
	var raw := _raw_minimal()
	raw["techs"]["techs"][1]["effects"] = {"trade_bonus": -0.5}
	var d := GameData.from_raw(raw)
	assert_true(str(d.errors).contains("trade_bonus must be >= 0"), str(d.errors))
```

- [ ] **步骤 3：运行测试，确认失败（红）**

```bash
bash scripts/test.sh; echo "exit=$?"
```

预期：含 `SCRIPT ERROR`（`GameData` 尚无 `great_people` 属性）或 `FAIL ... test_real_great_people_loaded`，`exit=1`。

- [ ] **步骤 4：写实现**

文件 `src/core/game_data.gd`（完整内容，原样写入）：

```gdscript
class_name GameData
extends RefCounted
## All static game content, loaded from res://data/*.json.
## Use GameData.load_from_dir("res://data") in the game; tests may use from_raw().
## After loading, check `errors` – it must be empty for valid content.

const FILES := ["terrain", "eras", "jobs", "buildings", "techs", "events", "great_people"]
const RESOURCES := ["food", "wood", "stone", "knowledge"]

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
var great_people: Dictionary = {}  # id -> dict
var great_people_order: Array[String] = [] # ids in file order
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
## `great_people` is optional here so minimal test fixtures stay valid.
static func from_raw(raw: Dictionary) -> GameData:
	var d := GameData.new()
	for name in FILES:
		if name == "great_people":
			continue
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
	if raw.has("great_people"):
		for gp in raw["great_people"].get("great_people", []):
			d.great_people[gp["id"]] = gp
			d.great_people_order.append(gp["id"])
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
		_validate_effects(buildings[b_id].get("effects", {}), "building %s" % b_id)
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
		_validate_effects(fx, "tech %s" % tech_id)
	for gp_id in great_people_order:
		var gp: Dictionary = great_people[gp_id]
		var unlock: String = gp.get("unlock_tech", "")
		if not techs.has(unlock):
			errors.append("great person %s: unknown unlock_tech %s" % [gp_id, unlock])
		var fx: Dictionary = gp.get("effects", {})
		for j in fx.get("job_bonus", {}):
			if not jobs.has(j):
				errors.append("great person %s: job_bonus for unknown job %s" % [gp_id, j])
		for j in fx.get("job_capacity_bonus", {}):
			if not jobs.has(j):
				errors.append("great person %s: job_capacity_bonus for unknown job %s" % [gp_id, j])
		_validate_effects(fx, "great person %s" % gp_id)
	for e in events:
		for key in ["requires_tech", "forbids_tech"]:
			var ref: String = e.get(key, "")
			if ref != "" and not techs.has(ref):
				errors.append("event %s: %s unknown tech %s" % [e.get("id", "?"), key, ref])
	_check_cycles()


## Validate the new M2 effect keys: settlement_limit, settlement_cost, trade_bonus.
func _validate_effects(fx: Dictionary, owner: String) -> void:
	if fx.has("settlement_limit") and float(fx["settlement_limit"]) < 0.0:
		errors.append("%s: settlement_limit must be >= 0" % owner)
	if fx.has("settlement_cost"):
		var cost: Dictionary = fx["settlement_cost"]
		for res in cost:
			if not RESOURCES.has(res):
				errors.append("%s: settlement_cost unknown resource %s" % [owner, res])
			if float(cost[res]) < 0.0:
				errors.append("%s: settlement_cost for %s must be >= 0" % [owner, res])
	if fx.has("trade_bonus") and float(fx["trade_bonus"]) < 0.0:
		errors.append("%s: trade_bonus must be >= 0" % owner)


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

- [ ] **步骤 5：运行测试，确认通过（绿）**

```bash
bash scripts/test.sh; echo "exit=$?"
```

预期最后两行：`RESULT passed=70 failed=0` / `ALL TESTS PASSED`，`exit=0`。输出中不得出现 `SCRIPT ERROR` 或 `ERROR:`。

- [ ] **步骤 6：额外验证**

```bash
bash scripts/test.sh test_game_data | tail -3   # 预期：RESULT passed=10 failed=0 / ALL TESTS PASSED
```

- [ ] **步骤 7：提交并合并**

```bash
git add -A
git status --short   # 核对：只有本任务的文件及其 .uid
git commit -m "<type>(<scope>): <描述>"
git switch main
git merge --no-ff task/T02-great-people-data -m "merge: T02 GameData 伟人加载与校验"
bash scripts/test.sh | tail -2
```

## 完成标准

- [ ] `bash scripts/test.sh` 输出 `RESULT passed=70 failed=0` 与 `ALL TESTS PASSED`
- [ ] 本任务列出的验证命令输出与预期一致
- [ ] `git status` 干净，已合并，README 状态已更新
- [ ] 按 AGENTS.md §8 报告

## 常见错误

- `from_raw` 中 `great_people` 是可选文件，最小测试夹具不写它也能通过。
- JSON 数字是 float；`int()` 转换后再比较。
- `RESOURCES` 只允许 `food/wood/stone/knowledge`。
