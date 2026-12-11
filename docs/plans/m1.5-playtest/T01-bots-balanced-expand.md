# T01 balanced 与 expand 机器人

> 开始前先读 `AGENTS.md`。依赖：无。分支：`task/T01-bots-balanced-expand`。
> 本文件代码已在 Godot 4.7.2 / M1 Max 的 `/tmp` 原型中按顺序验证（先红后绿）。**原样抄写，不要改进。**

**目标：** 在 `src/core/bots/` 加入 `BalancedBot`（包装现有 `AutoPlayer`）与 `ExpandBot`（优先人口与住房），只调用 `Actions.*`。

**为什么：** 对应 SPEC §4.2 与 AUTONOMOUS §5：试玩工具需要至少四种策略，`balanced` 是现有基线，`expand` 是“优先人口与住房”的对照策略。

**文件：**
- 新建：`src/core/bots/balanced_bot.gd`
- 新建：`src/core/bots/expand_bot.gd`
- 测试：`tests/unit/test_bots.gd`

## 步骤

- [ ] **步骤 1：确认基线并建分支**

```bash
git status --short          # 预期：无输出
git switch main
bash scripts/test.sh | tail -1   # 预期：ALL TESTS PASSED
git switch -c task/T01-bots-balanced-expand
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
```

- [ ] **步骤 3：运行测试，确认失败（红）**

```bash
bash scripts/test.sh; echo "exit=$?"
```

预期：输出中含有

```
SCRIPT ERROR: Parse Error: Identifier "BalancedBot" not declared in the current scope.
```

最后一行为 `TESTS FAILED: ...`，`exit=1`。若失败信息不同，先查明原因再继续。

- [ ] **步骤 4：写实现 `src/core/bots/balanced_bot.gd`**

文件 `src/core/bots/balanced_bot.gd`（完整内容，原样写入）：

```gdscript
class_name BalancedBot
extends RefCounted
## The existing AutoPlayer strategy, wrapped as a bot so playtest can name it.


func play_turn(g: Game) -> void:
	AutoPlayer.play_turn(g)
```

- [ ] **步骤 5：写实现 `src/core/bots/expand_bot.gd`**

文件 `src/core/bots/expand_bot.gd`（完整内容，原样写入）：

```gdscript
class_name ExpandBot
extends RefCounted
## Prioritises population and housing: a few specialists, food exactly covering
## the population, then housing/farm buildings. Only calls Actions.*.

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
	var need_food := float(g.population) * 1.0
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

- [ ] **步骤 6：运行测试，确认通过（绿）**

```bash
bash scripts/test.sh; echo "exit=$?"
```

预期最后两行：

```
RESULT passed=54 failed=0
ALL TESTS PASSED
```

`exit=0`。输出中**不得**出现任何 `SCRIPT ERROR` 或 `ERROR:` 行。

- [ ] **步骤 7：提交并合并**

```bash
git add -A
git status --short   # 核对：只应出现 src/core/bots/*.gd、tests/unit/test_bots.gd 及其 .uid（A 开头）
git commit -m "feat(bots): add balanced and expand strategies"
git switch main
git merge --no-ff task/T01-bots-balanced-expand -m "merge: T01 bots balanced expand"
bash scripts/test.sh | tail -2
```

预期：合并后最后一行仍为 `ALL TESTS PASSED`。然后按 AGENTS.md §3 第 8 步更新 `docs/plans/m1.5-playtest/README.md` 的任务状态并单独提交。

## 完成标准

- [ ] `bash scripts/test.sh` 输出 `RESULT passed=54 failed=0` 与 `ALL TESTS PASSED`
- [ ] `ExpandBot` 在 80 回合内保持人口 ≥2、工人 ≤人口、资源在仓储范围内
- [ ] `git status` 干净，任务已合并到 main，README 状态已更新
- [ ] 按 AGENTS.md §8 输出报告，贴出真实命令输出

## 常见错误

- `g.population / 3` 是整数除法；不要写成浮点。
- `Actions.assign_job` 在空闲工人为 0 时返回错误，循环条件必须先检查 `g.idle_workers() > 0`。
- `Rules.job_capacity` 可能为 0（例如没有农田时的 `farmer`），循环会自然跳过。
- 新建 `.gd` 后 Godot 会生成同名 `.uid`，提交时一并 `git add`。
