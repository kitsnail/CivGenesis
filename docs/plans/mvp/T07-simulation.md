# T07 回合模拟 Simulation

> 开始前先读 `AGENTS.md`。依赖：T06。分支：`task/T07-simulation`。
> 本文件中的代码已于 2026-12-12 在 Godot 4.7.2 / M1 Max 上按任务顺序逐个验证（先红后绿）。**原样抄写，不要改进。**

**目标：** 实现 `Simulation.tick()`：生产 → 吃饭（饥荒/增长）→ 研究 → 灵感 → 解锁（时代推进、胜利）→ 事件 → 仓储上限 → 时间前进。

**为什么：** 这是游戏的心脏。阶段顺序本身就是游戏规则（GDD §5），测试逐阶段覆盖，并验证 100 回合的确定性。

**文件：**
- 新建：`src/core/simulation.gd`
- 测试：`tests/unit/test_simulation.gd`

## 步骤

- [ ] **步骤 1：确认基线并建分支**

```bash
git status --short          # 预期：无输出
git switch main
bash scripts/test.sh | tail -1   # 预期：ALL TESTS PASSED
git switch -c task/T07-simulation
```

- [ ] **步骤 2：写测试 `tests/unit/test_simulation.gd`**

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
	assert_eq(g.research_progress.get("fire", 0.0), 60.0)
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
	g.research_progress["writing"] = 800.0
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
SCRIPT ERROR: Parse Error: Identifier "Simulation" not declared in the current scope.
```
最后一行为 `TESTS FAILED: ...`，`exit=1`。这证明测试确实在检查尚不存在的代码。若失败信息不同，先查明原因再继续。

- [ ] **步骤 4：写实现 `src/core/simulation.gd`**

文件 `src/core/simulation.gd`（完整内容，原样写入）：

```gdscript
class_name Simulation
extends RefCounted
## Advances a Game by one tick. The order of phases is part of the game rules:
## produce -> eat -> starve/grow -> research -> inspirations -> unlocks -> events -> clamp -> time.


static func tick(g: Game) -> void:
	if g.victory:
		return
	_produce(g)
	_eat_and_grow(g)
	_research(g)
	_inspirations(g)
	_unlock_completed(g)
	_events(g)
	_clamp_resources(g)
	g.year += int(g.era_data()["years_per_tick"])
	g.tick_count += 1


static func _produce(g: Game) -> void:
	var prod := Rules.production_per_tick(g)
	for res in prod:
		g.resources[res] = float(g.resources.get(res, 0.0)) + float(prod[res])
	# Stats count what each job actually produced (used by inspirations).
	for job_id in g.jobs:
		var job: Dictionary = g.data.jobs[job_id]
		var stat: String = job.get("stat", "")
		if stat == "":
			continue
		var workers := mini(int(g.jobs[job_id]), Rules.job_capacity(g, job_id))
		var amount := 0.0
		var produces: Dictionary = job.get("produces", {})
		for res in produces:
			amount += workers * float(produces[res]) * Rules.job_multiplier(g, job_id)
		g.stats[stat] = float(g.stats.get(stat, 0.0)) + amount


static func _eat_and_grow(g: Game) -> void:
	g.resources["food"] = float(g.resources["food"]) - Rules.food_consumption(g)
	if g.resources["food"] < 0.0:
		var lost := mini(g.population - 2, ceili(-g.resources["food"] / 2.0))
		g.resources["food"] = 0.0
		if lost > 0:
			remove_people(g, lost)
			g.add_log("饥荒！%d 名族人饿死了。" % lost)
		return
	var housing := Rules.housing(g)
	if g.resources["food"] >= g.population * 0.5 and g.population < housing:
		var births := mini(maxi(1, floori(g.population * Rules.growth_rate(g))), housing - g.population)
		g.population += births
		var default_job: String = g.data.start_jobs[0]
		g.jobs[default_job] = int(g.jobs.get(default_job, 0)) + births


## Remove `n` people: idle first, then from jobs in reverse data order (specialists before gatherers).
static func remove_people(g: Game, n: int) -> void:
	n = mini(n, g.population)
	g.population -= n
	var excess := g.workers_assigned() - g.population
	var job_ids: Array = g.data.jobs.keys()
	job_ids.reverse()
	for job_id in job_ids:
		if excess <= 0:
			break
		var have := int(g.jobs.get(job_id, 0))
		var take := mini(have, excess)
		if take > 0:
			g.jobs[job_id] = have - take
			excess -= take


static func _research(g: Game) -> void:
	if g.current_research == "":
		return
	var pool := float(g.resources["knowledge"])
	g.research_progress[g.current_research] = float(g.research_progress.get(g.current_research, 0.0)) + pool
	g.resources["knowledge"] = 0.0


static func _inspirations(g: Game) -> void:
	for tech_id in g.data.tech_order:
		if g.has_tech(tech_id) or g.inspired.has(tech_id):
			continue
		var insp: Dictionary = g.data.techs[tech_id].get("inspiration", {})
		if insp.is_empty():
			continue
		if float(g.stats.get(insp["stat"], 0.0)) >= float(insp["threshold"]):
			var cost := float(g.data.techs[tech_id]["cost"])
			g.research_progress[tech_id] = float(g.research_progress.get(tech_id, 0.0)) + cost * float(insp["bonus"])
			g.inspired.append(tech_id)
			g.add_log("【灵感】族人对「%s」有了新的领悟！" % g.data.techs[tech_id]["name"])


static func _unlock_completed(g: Game) -> void:
	for tech_id in Rules.researchable_techs(g):
		var cost := float(g.data.techs[tech_id]["cost"])
		if float(g.research_progress.get(tech_id, 0.0)) < cost:
			continue
		g.techs.append(tech_id)
		if g.current_research == tech_id:
			g.current_research = ""
		g.add_log("【科技】掌握了「%s」。" % g.data.techs[tech_id]["name"])
		var era: Dictionary = g.era_data()
		var idx := g.data.era_index(g.era)
		if era["advance_tech"] == tech_id and idx + 1 < g.data.eras.size():
			g.era = g.data.eras[idx + 1]["id"]
			g.add_log("【时代】文明进入了%s！" % g.data.eras[idx + 1]["name"])
		if tech_id == g.data.victory_tech:
			g.victory = true
			g.add_log("【胜利】文字诞生，文明的曙光已经点亮！")


static func _events(g: Game) -> void:
	for e in g.data.events:
		var req: String = e.get("requires_tech", "")
		var forbid: String = e.get("forbids_tech", "")
		if req != "" and not g.has_tech(req):
			continue
		if forbid != "" and g.has_tech(forbid):
			continue
		if g.rng.randf() >= float(e["chance"]):
			continue
		apply_event(g, e)


static func apply_event(g: Game, e: Dictionary) -> void:
	var fx: Dictionary = e.get("effects", {})
	var resist := Rules.event_resist(g, e["id"])
	for res in fx.get("resources", {}):
		g.resources[res] = maxf(0.0, float(g.resources[res]) + float(fx["resources"][res]))
	for res in fx.get("resources_per_pop", {}):
		var delta := float(fx["resources_per_pop"][res]) * g.population * (1.0 - resist)
		g.resources[res] = maxf(0.0, float(g.resources[res]) + delta)
	if fx.has("population_fraction"):
		var lost := mini(g.population - 2, floori(g.population * -float(fx["population_fraction"]) * (1.0 - resist)))
		if lost > 0:
			remove_people(g, lost)
	if fx.has("population"):
		var added := int(fx["population"])
		g.population += added
		var default_job: String = g.data.start_jobs[0]
		g.jobs[default_job] = int(g.jobs.get(default_job, 0)) + added
	for stat in fx.get("stats", {}):
		g.stats[stat] = float(g.stats.get(stat, 0.0)) + float(fx["stats"][stat])
	g.add_log("【事件】%s：%s" % [e["name"], e.get("text", "")])


static func _clamp_resources(g: Game) -> void:
	for res in g.resources:
		g.resources[res] = clampf(float(g.resources[res]), 0.0, Rules.storage(g, res))
```


- [ ] **步骤 5：运行测试，确认通过（绿）**

```bash
bash scripts/test.sh; echo "exit=$?"
```
预期最后两行：

```
RESULT passed=43 failed=0
ALL TESTS PASSED
```
`exit=0`。输出中**不得**出现任何 `SCRIPT ERROR` 或 `ERROR:` 行。

- [ ] **步骤 6：提交并合并**

```bash
git add -A
git status --short   # 核对：只应出现本任务的文件 src/core/simulation.gd tests/unit/test_simulation.gd 及其 .uid（A 开头）
git commit -m "feat(core): add turn Simulation with inspirations, eras and events"
git switch main
git merge --no-ff task/T07-simulation -m "merge: T07 simulation"
bash scripts/test.sh | tail -2
```
预期：合并后最后一行仍为 `ALL TESTS PASSED`。然后按 AGENTS.md §3 第 8 步更新 `docs/plans/mvp/README.md` 的任务状态并单独提交。

## 完成标准

- [ ] `bash scripts/test.sh` 输出 `RESULT passed=43 failed=0` 与 `ALL TESTS PASSED`
- [ ] `git status` 干净，任务已合并到 main，README 状态已更新
- [ ] 按 AGENTS.md §8 输出报告，贴出真实命令输出

## 常见错误

- 事件掷骰只能用 `g.rng.randf()`，否则 `test_simulation_is_deterministic` 会失败。
- `remove_people` 先减少空闲者，再按**职业数据的倒序**减人（专业人员先于采集者），测试 `test_remove_people_takes_specialists_first` 依赖此顺序。
- 胜利后 `tick()` 直接返回，时间停止。

- 任何问题先看第一个 `SCRIPT ERROR` 的文件与行号；再与本文件代码逐行比对（Tab 缩进、漏行、拼写）。
- 同一问题 3 次未解决 → 按 AGENTS.md §7 写 `docs/blocked/T07.md` 并停止。
