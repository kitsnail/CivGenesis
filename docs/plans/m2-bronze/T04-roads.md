# T04 道路连通

> 开始前先读 `AGENTS.md`。依赖：T03。分支：`task/T04-roads`。

**目标：** 在 `Rules` 中加入 `road_cells`、`road_connected`、`connected_settlement_pairs`、`road_path`，用建筑字段 `road` 识别道路格。

**为什么：** SPEC §4.2。道路连通是贸易收入的前提；`road` 是建筑字段，不是效果键，不能硬编码建筑 id。

**文件：**
- 修改：`src/core/rules.gd`
- 新建：`tests/unit/test_roads.gd`

## 步骤

- [ ] **步骤 1：确认基线并建分支**

```bash
git status --short          # 预期：无输出
git switch main
bash scripts/test.sh | tail -1   # 预期：ALL TESTS PASSED
git switch -c task/T04-roads
```

- [ ] **步骤 2：写测试**

文件 `tests/unit/test_roads.gd`（完整内容，原样写入）：

```gdscript
extends TestCase

var data := GameData.load_from_dir("res://data")


func _game() -> Game:
	return Game.new_game(data, 1)


func _find_site(g: Game) -> Vector2i:
	var home := Vector2i(int(g.settlements[0]["x"]), int(g.settlements[0]["y"]))
	for y in g.map.height:
		for x in g.map.width:
			var cell := Vector2i(x, y)
			if g.map.is_land(cell) and HexMath.distance(home, cell) == 4:
				return cell
	return Vector2i(-1, -1)


func _add_second_settlement(g: Game, site: Vector2i) -> void:
	g.settlements.append({"id": "settlement_1", "x": site.x, "y": site.y})


func _pave(g: Game, path: Array[Vector2i]) -> void:
	for c in path:
		g.buildings.append({"id": "road", "x": c.x, "y": c.y})


func test_road_cells_uses_data_field() -> void:
	var g := _game()
	var home := g.territory_center
	g.buildings.append({"id": "road", "x": home.x, "y": home.y})
	g.buildings.append({"id": "campfire", "x": home.x + 1, "y": home.y})
	var roads := Rules.road_cells(g)
	assert_eq(roads.size(), 1)
	assert_true(roads.has(home))


func test_road_connected_requires_intermediate_roads() -> void:
	var g := _game()
	var home := Vector2i(int(g.settlements[0]["x"]), int(g.settlements[0]["y"]))
	var site := _find_site(g)
	_add_second_settlement(g, site)
	assert_true(not Rules.road_connected(g, home, site))
	var path := Rules.road_path(g, home, site)
	assert_eq(path.size(), 5)
	_pave(g, path)
	assert_true(Rules.road_connected(g, home, site))


func test_connected_settlement_pairs() -> void:
	var g := _game()
	var home := Vector2i(int(g.settlements[0]["x"]), int(g.settlements[0]["y"]))
	var site := _find_site(g)
	_add_second_settlement(g, site)
	assert_eq(Rules.connected_settlement_pairs(g), 0)
	_pave(g, Rules.road_path(g, home, site))
	assert_eq(Rules.connected_settlement_pairs(g), 1)


func test_road_path_is_shortest_and_adjacent() -> void:
	var g := _game()
	var home := Vector2i(int(g.settlements[0]["x"]), int(g.settlements[0]["y"]))
	var site := _find_site(g)
	var path := Rules.road_path(g, home, site)
	assert_eq(path.size(), 5)
	assert_eq(path[0], home)
	assert_eq(path[4], site)
	for i in range(1, path.size()):
		assert_eq(HexMath.distance(path[i - 1], path[i]), 1)
```

- [ ] **步骤 3：运行测试，确认失败（红）**

```bash
bash scripts/test.sh; echo "exit=$?"
```

预期：含 `SCRIPT ERROR`（`Rules` 尚无 `road_cells`/`road_connected`/`road_path`）或 `FAIL ... test_road_cells_uses_data_field`，`exit=1`。

- [ ] **步骤 4：写实现**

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

- [ ] **步骤 5：运行测试，确认通过（绿）**

```bash
bash scripts/test.sh; echo "exit=$?"
```

预期最后两行：`RESULT passed=83 failed=0` / `ALL TESTS PASSED`，`exit=0`。输出中不得出现 `SCRIPT ERROR` 或 `ERROR:`。

- [ ] **步骤 6：额外验证**

```bash
bash scripts/test.sh test_roads | tail -3   # 预期：RESULT passed=4 failed=0 / ALL TESTS PASSED
```

- [ ] **步骤 7：提交并合并**

```bash
git add -A
git status --short   # 核对：只有本任务的文件及其 .uid
git commit -m "<type>(<scope>): <描述>"
git switch main
git merge --no-ff task/T04-roads -m "merge: T04 道路连通"
bash scripts/test.sh | tail -2
```

## 完成标准

- [ ] `bash scripts/test.sh` 输出 `RESULT passed=83 failed=0` 与 `ALL TESTS PASSED`
- [ ] 本任务列出的验证命令输出与预期一致
- [ ] `git status` 干净，已合并，README 状态已更新
- [ ] 按 AGENTS.md §8 报告

## 常见错误

- `road_cells` 用 `g.data.buildings[b["id"]].get("road", false)`，不要写 `b["id"] == "road"`。
- `road_connected` 的起点与终点可通行，中间格必须是道路格。
- `road_path` 在界内格上 BFS，返回含两端的最短路径。
