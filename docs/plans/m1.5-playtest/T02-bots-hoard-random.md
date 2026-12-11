# T02 hoard 与 random 机器人

> 开始前先读 `AGENTS.md`。依赖：T01。分支：`task/T02-bots-hoard-random`。
> 本文件代码已在 Godot 4.7.2 / M1 Max 的 `/tmp` 原型中按顺序验证（先红后绿）。**原样抄写，不要改进。**

**目标：** 加入 `HoardBot`（优先囤粮与仓储）与 `RandomBot`（每回合随机合法指令，使用独立 RNG），并扩展机器人测试。

**为什么：** 对应 SPEC §4.2：四种策略必须覆盖“囤粮”和“随机”两种玩法，且 `random` 不得使用 `game.rng`，否则会改变游戏确定性并影响 Q2。

**文件：**
- 新建：`src/core/bots/hoard_bot.gd`
- 新建：`src/core/bots/random_bot.gd`
- 修改：`tests/unit/test_bots.gd`（下面给出修改后的完整文件）

## 步骤

- [ ] **步骤 1：确认基线并建分支**

```bash
git status --short          # 预期：无输出
git switch main
bash scripts/test.sh | tail -1   # 预期：ALL TESTS PASSED
git switch -c task/T02-bots-hoard-random
```

- [ ] **步骤 2：写测试 `tests/unit/test_bots.gd`（修改后的完整文件）**

文件 `tests/unit/test_bots.gd`（完整内容，原样写入）：

```gdscript
extends TestCase

var data := GameData.load_from_dir("res://data")


func test_balanced_bot_wraps_auto_player() -> void:
	var g := Game.new_game(data, 1)
	var bot := BalancedBot.new()
	bot.play_turn(g)
	assert_true(g.current_research != "")
	assert_true(g.workers_assigned() <= g.population)


func test_expand_bot_respects_invariants() -> void:
	var g := Game.new_game(data, 1)
	var bot := ExpandBot.new()
	for i in 80:
		bot.play_turn(g)
		Simulation.tick(g)
	assert_true(g.population >= 2)
	assert_true(g.workers_assigned() <= g.population)
	for res in g.resources:
		assert_true(g.resources[res] >= 0.0 and g.resources[res] <= Rules.storage(g, res))


func test_expand_bot_prefers_housing() -> void:
	var g := Game.new_game(data, 1)
	g.techs.assign(["fire", "stone_tools", "thatch_hut"])
	g.resources["wood"] = 100.0
	var bot := ExpandBot.new()
	for i in 10:
		bot.play_turn(g)
	assert_true(Rules.count_buildings(g, "hut") > 0)


func test_hoard_bot_builds_granary() -> void:
	var g := Game.new_game(data, 1)
	g.techs.assign(["fire", "stone_tools", "agriculture", "pottery"])
	g.resources["wood"] = 100.0
	g.resources["stone"] = 100.0
	var bot := HoardBot.new()
	for i in 10:
		bot.play_turn(g)
	assert_true(Rules.count_buildings(g, "granary") > 0)


func test_random_bot_is_deterministic_and_independent() -> void:
	var a := Game.new_game(data, 1)
	var b := Game.new_game(data, 1)
	var ba := RandomBot.new(1)
	var bb := RandomBot.new(1)
	var rng_before := a.rng.state
	ba.play_turn(a)
	assert_eq(a.rng.state, rng_before, "random bot must not use game.rng")
	bb.play_turn(b)
	for i in 50:
		ba.play_turn(a)
		Simulation.tick(a)
		bb.play_turn(b)
		Simulation.tick(b)
	assert_eq(a.to_dict(), b.to_dict())
```

- [ ] **步骤 3：运行测试，确认失败（红）**

```bash
bash scripts/test.sh; echo "exit=$?"
```

预期：输出中含有

```
SCRIPT ERROR: Parse Error: Identifier "HoardBot" not declared in the current scope.
```

最后一行为 `TESTS FAILED: ...`，`exit=1`。

- [ ] **步骤 4：写实现 `src/core/bots/hoard_bot.gd`**

文件 `src/core/bots/hoard_bot.gd`（完整内容，原样写入）：

```gdscript
class_name HoardBot
extends RefCounted
## Prioritises food surplus and storage: few specialists, food covering 1.6x
## the population, then granaries/farms/pastures. Only calls Actions.*.

const FOOD_JOBS := ["farmer", "hunter", "fisher", "gatherer"]
const SPECIALISTS := ["woodcutter", "stonecutter", "elder"]
const BUILD_ORDER := ["campfire", "granary", "granary", "farm", "pasture", "hut"]
const RESEARCH_ORDER := ["pottery", "agriculture", "irrigation", "animal_husbandry", "cooking"]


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
	var specialist_want := maxi(1, g.population / 8)
	for j in SPECIALISTS:
		if not available.has(j):
			continue
		var cap := Rules.job_capacity(g, j)
		while int(g.jobs.get(j, 0)) < mini(specialist_want, cap) and g.idle_workers() > 0:
			Actions.assign_job(g, j, 1)
	var need_food := float(g.population) * 1.6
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
```

- [ ] **步骤 5：写实现 `src/core/bots/random_bot.gd`**

文件 `src/core/bots/random_bot.gd`（完整内容，原样写入）：

```gdscript
class_name RandomBot
extends RefCounted
## Picks one legal command per turn at random. Uses its own RandomNumberGenerator
## (seed * 1000 + 7), never game.rng, and only calls Actions.*.

var rng := RandomNumberGenerator.new()


func _init(seed: int) -> void:
	rng.seed = seed * 1000 + 7


func play_turn(g: Game) -> void:
	var commands: Array = []
	for j in Rules.available_jobs(g):
		if g.idle_workers() > 0:
			commands.append(["job", j, 1])
		if int(g.jobs.get(j, 0)) > 0:
			commands.append(["job", j, -1])
	for t in Rules.researchable_techs(g):
		commands.append(["research", t])
	for b in Rules.available_buildings(g):
		for cell in Rules.territory_cells(g):
			if Actions.can_build(g, b, cell) == "":
				commands.append(["build", b, cell])
	if commands.is_empty():
		return
	var cmd: Array = commands[rng.randi_range(0, commands.size() - 1)]
	if cmd[0] == "job":
		Actions.assign_job(g, cmd[1], cmd[2])
	elif cmd[0] == "research":
		Actions.set_research(g, cmd[1])
	else:
		Actions.build(g, cmd[1], cmd[2])
```

- [ ] **步骤 6：运行测试，确认通过（绿）**

```bash
bash scripts/test.sh; echo "exit=$?"
```

预期最后两行：

```
RESULT passed=56 failed=0
ALL TESTS PASSED
```

`exit=0`。输出中**不得**出现任何 `SCRIPT ERROR` 或 `ERROR:` 行。

- [ ] **步骤 7：提交并合并**

```bash
git add -A
git status --short   # 核对：只应出现 src/core/bots/hoard_bot.gd、random_bot.gd、tests/unit/test_bots.gd 及其 .uid
git commit -m "feat(bots): add hoard and random strategies"
git switch main
git merge --no-ff task/T02-bots-hoard-random -m "merge: T02 bots hoard random"
bash scripts/test.sh | tail -2
```

预期：合并后最后一行仍为 `ALL TESTS PASSED`。然后更新 README 状态并单独提交。

## 完成标准

- [ ] `bash scripts/test.sh` 输出 `RESULT passed=56 failed=0` 与 `ALL TESTS PASSED`
- [ ] `RandomBot` 不使用 `game.rng`，同种子两局状态一致
- [ ] `HoardBot` 在资源充足时能建成粮仓
- [ ] `git status` 干净，任务已合并到 main，README 状态已更新
- [ ] 按 AGENTS.md §8 输出报告，贴出真实命令输出

## 常见错误

- `RandomBot` 必须用 `RandomBot.new(seed)` 初始化；`_init` 中的 RNG 种子是 `seed * 1000 + 7`。
- 不要用 `g.rng`；测试 `test_random_bot_is_deterministic_and_independent` 会检查 `a.rng.state` 不变。
- `commands` 是普通 `Array`，元素是 `["job", id, delta]` 等；不要写成字典。
- `rng.randi_range(0, commands.size() - 1)` 在空列表时会出错，所以先 `if commands.is_empty(): return`。
- 新建 `.gd` 后 Godot 会生成同名 `.uid`，提交时一并 `git add`。
