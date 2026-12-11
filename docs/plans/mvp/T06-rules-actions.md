# T06 规则计算 Rules 与玩家指令 Actions

> 开始前先读 `AGENTS.md`。依赖：T05。分支：`task/T06-rules-actions`。
> 本文件中的代码已于 2026-12-12 在 Godot 4.7.2 / M1 Max 上按任务顺序逐个验证（先红后绿）。**原样抄写，不要改进。**

**目标：** 实现 `Rules`（只读的派生数值：住房、仓储、增长率、职业上限、产出预估、可研究科技等）和 `Actions`（玩家指令：分配职业、选择研究、建造），指令失败时返回中文错误信息。

**为什么：** 规则与指令分离：UI 和自动玩家都只能通过 `Actions` 改变游戏，保证人类与机器人遵守同一套规则。

**文件：**
- 新建：`src/core/rules.gd`
- 新建：`src/core/actions.gd`
- 测试：`tests/unit/test_rules_actions.gd`

## 步骤

- [ ] **步骤 1：确认基线并建分支**

```bash
git status --short          # 预期：无输出
git switch main
bash scripts/test.sh | tail -1   # 预期：ALL TESTS PASSED
git switch -c task/T06-rules-actions
```

- [ ] **步骤 2：写测试 `tests/unit/test_rules_actions.gd`**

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
```


- [ ] **步骤 3：运行测试，确认失败（红）**

```bash
bash scripts/test.sh; echo "exit=$?"
```
预期：输出中含有

```
SCRIPT ERROR: Parse Error: Identifier "Rules" not declared in the current scope.
```
最后一行为 `TESTS FAILED: ...`，`exit=1`。这证明测试确实在检查尚不存在的代码。若失败信息不同，先查明原因再继续。

- [ ] **步骤 4：写实现 `src/core/rules.gd`**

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


## Max workers that can be productive in a job (limited by terrain tiles or buildings).
static func job_capacity(g: Game, job_id: String) -> int:
	var job: Dictionary = g.data.jobs[job_id]
	var building: String = job.get("building", "")
	if building != "":
		return count_buildings(g, building) * int(job.get("workers_per_building", 0))
	var terrains: Array = job.get("terrains", [])
	if terrains.is_empty():
		return UNLIMITED
	return g.map.count_terrain(territory_cells(g), terrains) * int(job.get("workers_per_tile", 0))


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


- [ ] **步骤 5：写实现 `src/core/actions.gd`**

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
```


- [ ] **步骤 6：运行测试，确认通过（绿）**

```bash
bash scripts/test.sh; echo "exit=$?"
```
预期最后两行：

```
RESULT passed=31 failed=0
ALL TESTS PASSED
```
`exit=0`。输出中**不得**出现任何 `SCRIPT ERROR` 或 `ERROR:` 行。

- [ ] **步骤 7：提交并合并**

```bash
git add -A
git status --short   # 核对：只应出现本任务的文件 src/core/rules.gd src/core/actions.gd tests/unit/test_rules_actions.gd 及其 .uid（A 开头）
git commit -m "feat(core): add Rules derived values and player Actions"
git switch main
git merge --no-ff task/T06-rules-actions -m "merge: T06 rules-actions"
bash scripts/test.sh | tail -2
```
预期：合并后最后一行仍为 `ALL TESTS PASSED`。然后按 AGENTS.md §3 第 8 步更新 `docs/plans/mvp/README.md` 的任务状态并单独提交。

## 完成标准

- [ ] `bash scripts/test.sh` 输出 `RESULT passed=31 failed=0` 与 `ALL TESTS PASSED`
- [ ] `git status` 干净，任务已合并到 main，README 状态已更新
- [ ] 按 AGENTS.md §8 输出报告，贴出真实命令输出

## 常见错误

- `Rules` 不得修改 `Game`（只读）。所有修改都在 `Actions` 和 `Simulation` 中。
- 错误信息字符串被测试逐字比较（如 `"没有空闲的族人"`），不要改措辞。

- 任何问题先看第一个 `SCRIPT ERROR` 的文件与行号；再与本文件代码逐行比对（Tab 缩进、漏行、拼写）。
- 同一问题 3 次未解决 → 按 AGENTS.md §7 写 `docs/blocked/T06.md` 并停止。
