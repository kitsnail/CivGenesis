# T05 游戏状态 Game

> 开始前先读 `AGENTS.md`。依赖：T04。分支：`task/T05-game-state`。
> 本文件中的代码已于 2026-12-12 在 Godot 4.7.2 / M1 Max 上按任务顺序逐个验证（先红后绿）。**原样抄写，不要改进。**

**目标：** 实现 `Game`：一局游戏的全部可变状态（年份、时代、资源、人口、职业、建筑、科技、统计、日志、随机数状态），以及新开局和字典序列化。

**为什么：** 把所有状态集中到一个对象中，规则（Rules/Actions/Simulation）都是作用于它的静态函数，便于测试和存档。地图不进字典，由 `map_seed` 重建。

**文件：**
- 新建：`src/core/game.gd`
- 测试：`tests/unit/test_game.gd`

## 步骤

- [ ] **步骤 1：确认基线并建分支**

```bash
git status --short          # 预期：无输出
git switch main
bash scripts/test.sh | tail -1   # 预期：ALL TESTS PASSED
git switch -c task/T05-game-state
```

- [ ] **步骤 2：写测试 `tests/unit/test_game.gd`**

文件 `tests/unit/test_game.gd`（完整内容，原样写入）：

```gdscript
extends TestCase

var data := GameData.load_from_dir("res://data")


func test_new_game_initial_state() -> void:
	var g := Game.new_game(data, 1)
	assert_eq(g.population, 10)
	assert_eq(g.era, "primitive")
	assert_eq(g.year, -12000)
	assert_eq(g.jobs, {"gatherer": 10})
	assert_eq(g.idle_workers(), 0)
	assert_eq(g.territory_center, g.map.find_start_cell())
	assert_eq(g.log_lines.size(), 1)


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
```


- [ ] **步骤 3：运行测试，确认失败（红）**

```bash
bash scripts/test.sh; echo "exit=$?"
```
预期：输出中含有

```
SCRIPT ERROR: Parse Error: Identifier "Game" not declared in the current scope.
```
最后一行为 `TESTS FAILED: ...`，`exit=1`。这证明测试确实在检查尚不存在的代码。若失败信息不同，先查明原因再继续。

- [ ] **步骤 4：写实现 `src/core/game.gd`**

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
		"victory": victory, "log_lines": log_lines.duplicate(),
		"rng_state": str(rng.state),  # string: JSON numbers lose 64-bit precision
	}


## Inverse of to_dict(). JSON turns ints into floats, so convert back explicitly.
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
	g.victory = bool(d["victory"])
	g.log_lines.assign(d["log_lines"])
	g.rng.state = int(d["rng_state"])
	return g
```


- [ ] **步骤 5：运行测试，确认通过（绿）**

```bash
bash scripts/test.sh; echo "exit=$?"
```
预期最后两行：

```
RESULT passed=22 failed=0
ALL TESTS PASSED
```
`exit=0`。输出中**不得**出现任何 `SCRIPT ERROR` 或 `ERROR:` 行。

- [ ] **步骤 6：提交并合并**

```bash
git add -A
git status --short   # 核对：只应出现本任务的文件 src/core/game.gd tests/unit/test_game.gd 及其 .uid（A 开头）
git commit -m "feat(core): add Game state with new_game and dict serialization"
git switch main
git merge --no-ff task/T05-game-state -m "merge: T05 game-state"
bash scripts/test.sh | tail -2
```
预期：合并后最后一行仍为 `ALL TESTS PASSED`。然后按 AGENTS.md §3 第 8 步更新 `docs/plans/mvp/README.md` 的任务状态并单独提交。

## 完成标准

- [ ] `bash scripts/test.sh` 输出 `RESULT passed=22 failed=0` 与 `ALL TESTS PASSED`
- [ ] `git status` 干净，任务已合并到 main，README 状态已更新
- [ ] 按 AGENTS.md §8 输出报告，贴出真实命令输出

## 常见错误

- `rng_state` 以**字符串**保存：它是 64 位整数，转换为其它格式时可能丢精度。
- `from_dict` 中对每个数值都显式 `int()`/`float()`，因为数据可能来自 JSON（数字一律为 float）。不要删掉这些转换。
- `techs`、`inspired`、`log_lines` 是类型化数组，用 `.assign()` 赋值。

- 任何问题先看第一个 `SCRIPT ERROR` 的文件与行号；再与本文件代码逐行比对（Tab 缩进、漏行、拼写）。
- 同一问题 3 次未解决 → 按 AGENTS.md §7 写 `docs/blocked/T05.md` 并停止。
