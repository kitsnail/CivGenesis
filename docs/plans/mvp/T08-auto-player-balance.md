# T08 自动玩家 AutoPlayer 与平衡测试

> 开始前先读 `AGENTS.md`。依赖：T07。分支：`task/T08-auto-player-balance`。
> 本文件中的代码已于 2026-12-12 在 Godot 4.7.2 / M1 Max 上按任务顺序逐个验证（先红后绿）。**原样抄写，不要改进。**

**目标：** 实现规则型自动玩家 `AutoPlayer`，并用它写平衡测试：在种子 1–5 上都必须在 250–1500 回合之间通关。

**为什么：** Agent 无法亲自玩游戏。平衡测试是唯一的"可玩性"自动守护：以后任何数值改动若让游戏不可通关或过于简单，这个测试会失败（GDD §7）。

**文件：**
- 新建：`src/core/auto_player.gd`
- 测试：`tests/unit/test_balance.gd`

## 步骤

- [ ] **步骤 1：确认基线并建分支**

```bash
git status --short          # 预期：无输出
git switch main
bash scripts/test.sh | tail -1   # 预期：ALL TESTS PASSED
git switch -c task/T08-auto-player-balance
```

- [ ] **步骤 2：写测试 `tests/unit/test_balance.gd`**

文件 `tests/unit/test_balance.gd`（完整内容，原样写入）：

```gdscript
extends TestCase
## Balance guard: a simple bot must win the MVP within MAX_TICKS on several seeds.
## If you change numbers in data/*.json and this fails, the game got harder/broken.

const MAX_TICKS := 1500
const MIN_TICKS := 250  # winning faster than this means the game is too easy

var data := GameData.load_from_dir("res://data")


func _run(seed: int) -> Game:
	var g := Game.new_game(data, seed)
	while not g.victory and g.tick_count < MAX_TICKS:
		AutoPlayer.play_turn(g)
		Simulation.tick(g)
	print("  balance seed=%d ticks=%d year=%d pop=%d techs=%d" % [seed, g.tick_count, g.year, g.population, g.techs.size()])
	return g


func test_bot_wins_on_several_seeds() -> void:
	for seed in [1, 2, 3, 4, 5]:
		var g := _run(seed)
		assert_true(g.victory, "seed %d not won after %d ticks, techs=%s" % [seed, g.tick_count, g.techs])
		assert_true(g.tick_count >= MIN_TICKS, "seed %d won too fast: %d ticks" % [seed, g.tick_count])
		assert_true(g.population >= 2)
		assert_true(g.workers_assigned() <= g.population)
```


- [ ] **步骤 3：运行测试，确认失败（红）**

```bash
bash scripts/test.sh; echo "exit=$?"
```
预期：输出中含有

```
SCRIPT ERROR: Parse Error: Identifier "AutoPlayer" not declared in the current scope.
```
最后一行为 `TESTS FAILED: ...`，`exit=1`。这证明测试确实在检查尚不存在的代码。若失败信息不同，先查明原因再继续。

- [ ] **步骤 4：写实现 `src/core/auto_player.gd`**

文件 `src/core/auto_player.gd`（完整内容，原样写入）：

```gdscript
class_name AutoPlayer
extends RefCounted
## A simple rule-based player. Used by the balance test (tests/unit/test_balance.gd)
## to prove the game is winnable, and later reusable as an in-game "advisor".
## It only uses Actions.* — the same commands available to a human.

const FOOD_JOBS := ["farmer", "hunter", "fisher", "gatherer"]


## Take one turn of decisions. Call once before each Simulation.tick().
static func play_turn(g: Game) -> void:
	_choose_research(g)
	_balance_jobs(g)
	_build(g)


static func _choose_research(g: Game) -> void:
	if g.current_research != "":
		return
	var best := ""
	var best_cost := INF
	for t in Rules.researchable_techs(g):
		var remaining := float(g.data.techs[t]["cost"]) - float(g.research_progress.get(t, 0.0))
		if remaining < best_cost:
			best_cost = remaining
			best = t
	if best != "":
		Actions.set_research(g, best)


static func _balance_jobs(g: Game) -> void:
	# Free everyone, then assign: food first (with margin), then a few specialists.
	for j in g.jobs.keys():
		g.jobs[j] = 0
	var available := Rules.available_jobs(g)
	var need_food := Rules.food_consumption(g) * 1.2 + 1.0
	var food := 0.0
	for j in FOOD_JOBS:
		if not available.has(j):
			continue
		var per_worker := float(g.data.jobs[j]["produces"]["food"]) * Rules.job_multiplier(g, j)
		var cap := Rules.job_capacity(g, j)
		while food < need_food and g.idle_workers() > 0 and int(g.jobs.get(j, 0)) < cap:
			Actions.assign_job(g, j, 1)
			food += per_worker
	for j in ["woodcutter", "stonecutter", "elder"]:
		if not available.has(j):
			continue
		var want := maxi(1, g.population / 6)
		var cap := Rules.job_capacity(g, j)
		while int(g.jobs.get(j, 0)) < mini(want, cap) and g.idle_workers() > 0:
			Actions.assign_job(g, j, 1)
	# Anyone left gathers (capped workers still eat but produce nothing).
	if g.idle_workers() > 0:
		Actions.assign_job(g, "gatherer", g.idle_workers())


static func _build(g: Game) -> void:
	var order := ["campfire", "farm", "farm", "hut", "brick_house", "granary", "pasture", "hunting_camp"]
	for b in order:
		if b in ["hut", "brick_house"] and g.population < Rules.housing(g) - 2:
			continue
		if b == "farm" and int(g.jobs.get("farmer", 0)) < Rules.job_capacity(g, "farmer"):
			continue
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
RESULT passed=44 failed=0
ALL TESTS PASSED
```
`exit=0`。输出中**不得**出现任何 `SCRIPT ERROR` 或 `ERROR:` 行。

- [ ] **额外验证：查看平衡数据。**

```bash
bash scripts/test.sh test_balance | grep balance
```
预期 5 行（2026-12-12 实测值，数值应完全一致，因为模拟是确定性的）：
```
  balance seed=1 ticks=290 year=-7000 pop=136 techs=21
  balance seed=2 ticks=288 year=-7070 pop=133 techs=21
  balance seed=3 ticks=335 year=-6200 pop=122 techs=21
  balance seed=4 ticks=288 year=-6930 pop=143 techs=21
  balance seed=5 ticks=304 year=-6860 pop=111 techs=21
```
数值不同 → 说明之前某个任务的代码或数据与计划不一致，回头逐个文件比对，**不要**改平衡测试。

- [ ] **步骤 6：提交并合并**

```bash
git add -A
git status --short   # 核对：只应出现本任务的文件 src/core/auto_player.gd tests/unit/test_balance.gd 及其 .uid（A 开头）
git commit -m "test(balance): add AutoPlayer and MVP winnability test"
git switch main
git merge --no-ff task/T08-auto-player-balance -m "merge: T08 auto-player-balance"
bash scripts/test.sh | tail -2
```
预期：合并后最后一行仍为 `ALL TESTS PASSED`。然后按 AGENTS.md §3 第 8 步更新 `docs/plans/mvp/README.md` 的任务状态并单独提交。

## 完成标准

- [ ] `bash scripts/test.sh` 输出 `RESULT passed=44 failed=0` 与 `ALL TESTS PASSED`
- [ ] 上方「额外验证」各项的实际输出与预期一致
- [ ] `git status` 干净，任务已合并到 main，README 状态已更新
- [ ] 按 AGENTS.md §8 输出报告，贴出真实命令输出

## 常见错误

- 平衡测试单次运行约 10–20 秒，属正常。
- `AutoPlayer` 是测试工具兼未来的"顾问"功能，它只能调用 `Actions.*`。

- 任何问题先看第一个 `SCRIPT ERROR` 的文件与行号；再与本文件代码逐行比对（Tab 缩进、漏行、拼写）。
- 同一问题 3 次未解决 → 按 AGENTS.md §7 写 `docs/blocked/T08.md` 并停止。
