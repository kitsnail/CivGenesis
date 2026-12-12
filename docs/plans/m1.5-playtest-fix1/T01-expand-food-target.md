# T01 expand 机器人食物目标 0.9 与缺口测试

> 开始前先读 `AGENTS.md`。依赖：无。分支：`task/T01-expand-food-target`。
> 本文件代码已在 Godot 4.7.2 / M1 Max 的 `/tmp/civg-plan-m1.5-fix1` 原型中按顺序验证（先红后绿）。**原样抄写，不要改进。**

**目标：** 把 `ExpandBot` 的食物分配目标从 `population × 1.0` 改为 `population × 0.9`，并新增一个验证“食物产出低于消费”的单元测试。

**为什么：** 对应 SPEC §3.1/§3.2 与 ADR-0005：M1.5 第 1 轮试玩中 `expand` 饥荒种子比例为 0%，未达 Q5 ≥50%；留 10% 食物缺口使饥荒成为可测量的代价，同时不破坏其余指标。

**文件：**
- 修改：`src/core/bots/expand_bot.gd`（下面给出修改后的完整文件）
- 修改：`tests/unit/test_bots.gd`（下面给出修改后的完整文件）

## 步骤

- [ ] **步骤 1：确认基线并建分支**

```bash
git status --short          # 预期：无输出
git switch main
bash scripts/test.sh | tail -1   # 预期：ALL TESTS PASSED
git switch -c task/T01-expand-food-target
```

- [ ] **步骤 2：写测试 `tests/unit/test_bots.gd`**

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


func test_expand_bot_keeps_food_gap() -> void:
	var g := Game.new_game(data, 1)
	var bot := ExpandBot.new()
	bot.play_turn(g)
	assert_true(Rules.production_per_tick(g)["food"] < Rules.food_consumption(g))
```

- [ ] **步骤 3：运行测试，确认失败（红）**

```bash
bash scripts/test.sh; echo "exit=$?"
```

预期：输出中含有

```
FAIL res://tests/unit/test_bots.gd::test_expand_bot_keeps_food_gap -> expected true. 
RESULT passed=64 failed=1
TESTS FAILED: exit code 1
```

`exit=1`。若失败信息不同，先查明原因再继续。

- [ ] **步骤 4：写实现 `src/core/bots/expand_bot.gd`**

文件 `src/core/bots/expand_bot.gd`（完整内容，原样写入）：

```gdscript
class_name ExpandBot
extends RefCounted
## Prioritises population and housing: a few specialists, food covering 90% of
## the population (a deliberate gap), then housing/farm buildings. Only calls Actions.*.

const FOOD_JOBS := ["farmer", "hunter", "fisher", "gatherer"]
const SPECIALISTS := ["woodcutter", "stonecutter", "elder"]
const BUILD_ORDER := ["campfire", "hut", "hut", "brick_house", "farm", "granary"]
const RESEARCH_ORDER := ["thatch_hut", "cooking", "weaving", "mud_brick", "agriculture", "pottery"]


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
	var specialist_want := maxi(1, g.population / 3)
	for j in SPECIALISTS:
		if not available.has(j):
			continue
		var cap := Rules.job_capacity(g, j)
		while int(g.jobs.get(j, 0)) < mini(specialist_want, cap) and g.idle_workers() > 0:
			Actions.assign_job(g, j, 1)
	var need_food := float(g.population) * 0.9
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

- [ ] **步骤 5：运行测试，确认通过（绿）**

```bash
bash scripts/test.sh; echo "exit=$?"
```

预期最后两行：

```
RESULT passed=65 failed=0
ALL TESTS PASSED
```

`exit=0`。输出中**不得**出现任何 `SCRIPT ERROR` 或 `ERROR:` 行。

- [ ] **步骤 6：额外验证**

```bash
git diff --stat   # 预期：只列出 src/core/bots/expand_bot.gd 与 tests/unit/test_bots.gd
```

- [ ] **步骤 7：提交并合并**

```bash
git add -A
git status --short   # 核对：只应出现 src/core/bots/expand_bot.gd、tests/unit/test_bots.gd（M 开头）
git commit -m "fix(bots): expand food target 0.9 with gap test"
git switch main
git merge --no-ff task/T01-expand-food-target -m "merge: T01 expand food target"
bash scripts/test.sh | tail -2
```

预期：合并后最后一行仍为 `ALL TESTS PASSED`。然后按 AGENTS.md §3 第 8 步更新 `docs/plans/m1.5-playtest-fix1/README.md` 的任务状态并单独提交。

## 完成标准

- [ ] `bash scripts/test.sh` 输出 `RESULT passed=65 failed=0` 与 `ALL TESTS PASSED`
- [ ] `test_expand_bot_keeps_food_gap` 通过：初始 10 人时分配 6 名采集者，产出 9.0 < 消费 10
- [ ] `git status` 干净，任务已合并到 main，README 状态已更新
- [ ] 按 AGENTS.md §8 输出报告，贴出真实命令输出

## 常见错误

- 只改 `need_food` 一行，不要改动分配循环、`SPECIALISTS`、`BUILD_ORDER`、`RESEARCH_ORDER`。
- 文件头注释要改成两行新注释，不要保留旧注释。
- `Rules.production_per_tick(g)["food"]` 是 Dictionary 索引，返回 Variant；比较时不要用 `:=` 推断类型。
- 测试文件是**修改**已有文件，必须写完整内容，不能只追加片段。
- 新建/修改 `.gd` 后 Godot 会生成同名 `.uid`，提交时一并 `git add`。
