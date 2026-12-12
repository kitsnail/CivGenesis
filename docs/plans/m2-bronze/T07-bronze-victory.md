# T07 青铜胜利文案

> 开始前先读 `AGENTS.md`。依赖：T06。分支：`task/T07-bronze-victory`。

**目标：** 把 `Simulation` 的胜利日志改为「青铜城市」，并在 `test_simulation` 中断言该日志。

**为什么：** SPEC §4.5。胜利科技已改为 `bronze_city`；UI 胜利文案在 T09 改，但日志也应同步。

**文件：**
- 修改：`src/core/simulation.gd`
- 修改：`tests/unit/test_simulation.gd`

## 步骤

- [ ] **步骤 1：确认基线并建分支**

```bash
git status --short          # 预期：无输出
git switch main
bash scripts/test.sh | tail -1   # 预期：ALL TESTS PASSED
git switch -c task/T07-bronze-victory
```

- [ ] **步骤 2：写测试**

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
	assert_eq(g.research_progress.get("fire", 0.0), 40.0)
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


func test_victory_on_bronze_city_stops_time() -> void:
	var g := _game()
	g.techs.assign(data.tech_order.filter(func(t): return t != "bronze_city"))
	g.research_progress["bronze_city"] = 1000.0
	Simulation._unlock_completed(g)
	assert_true(g.victory)
	assert_true(g.log_lines[-1].contains("青铜城市"), g.log_lines[-1])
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


func test_assign_new_people_prefers_hunter() -> void:
	var g := _game()
	g.techs.assign(["stone_tools", "hunting"])
	g.jobs = {"gatherer": 10}
	g.population = 13
	Simulation.assign_new_people(g, 3)
	assert_eq(g.jobs["hunter"], 3)
	assert_eq(g.jobs["gatherer"], 10)
	assert_eq(g.workers_assigned(), 13)
```

- [ ] **步骤 3：运行测试，确认失败（红）**

```bash
bash scripts/test.sh; echo "exit=$?"
```

预期：含 `FAIL ... test_victory_on_bronze_city_stops_time -> expected true.`（日志仍是「文字」），`exit=1`。

- [ ] **步骤 4：写实现**

文件 `src/core/simulation.gd`（完整内容，原样写入）：

```gdscript
class_name Simulation
extends RefCounted
## Advances a Game by one tick. The order of phases is part of the game rules:
## produce -> eat -> starve/grow -> research -> inspirations -> unlocks -> events -> clamp -> time.

## Food jobs are derived from data: any job whose `produces` has food > 0,
## ordered by food output descending (ties broken by id). No job ids are hardcoded here.
static func food_jobs(g: Game) -> Array[String]:
	var ids: Array[String] = []
	for job_id in g.data.jobs:
		var produces: Dictionary = g.data.jobs[job_id].get("produces", {})
		if float(produces.get("food", 0.0)) > 0.0:
			ids.append(str(job_id))
	ids.sort_custom(func(a: String, b: String) -> bool:
		var fa := float(g.data.jobs[a].get("produces", {}).get("food", 0.0))
		var fb := float(g.data.jobs[b].get("produces", {}).get("food", 0.0))
		if fa != fb:
			return fa > fb
		return a < b
	)
	return ids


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
		assign_new_people(g, births)


## Assign `n` new people to the first food job with spare capacity; if none, they stay idle.
static func assign_new_people(g: Game, n: int) -> void:
	var available := Rules.available_jobs(g)
	var food_ids := food_jobs(g)
	for i in n:
		var assigned := false
		for job in food_ids:
			if not available.has(job):
				continue
			if int(g.jobs.get(job, 0)) < Rules.job_capacity(g, job):
				g.jobs[job] = int(g.jobs.get(job, 0)) + 1
				assigned = true
				break
		if not assigned:
			pass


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
		# Great people become available when their unlocking tech is learned.
		for gp_id in g.data.great_people_order:
			var gp: Dictionary = g.data.great_people[gp_id]
			if gp.get("unlock_tech", "") == tech_id and not g.great_people.has(gp_id):
				g.great_people.append(gp_id)
				g.add_log("【伟人】%s加入了文明。" % gp["name"])
		var era: Dictionary = g.era_data()
		var idx := g.data.era_index(g.era)
		if era["advance_tech"] == tech_id and idx + 1 < g.data.eras.size():
			g.era = g.data.eras[idx + 1]["id"]
			g.add_log("【时代】文明进入了%s！" % g.data.eras[idx + 1]["name"])
		if tech_id == g.data.victory_tech:
			g.victory = true
			g.add_log("【胜利】青铜城市建成，文明迈入了新的时代！")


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
		assign_new_people(g, added)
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

预期最后两行：`RESULT passed=90 failed=0` / `ALL TESTS PASSED`，`exit=0`。输出中不得出现 `SCRIPT ERROR` 或 `ERROR:`。

- [ ] **步骤 6：额外验证**

```bash
bash scripts/test.sh test_simulation | tail -3   # 预期：RESULT passed=14 failed=0 / ALL TESTS PASSED
```

- [ ] **步骤 7：提交并合并**

```bash
git add -A
git status --short   # 核对：只有本任务的文件及其 .uid
git commit -m "<type>(<scope>): <描述>"
git switch main
git merge --no-ff task/T07-bronze-victory -m "merge: T07 青铜胜利文案"
bash scripts/test.sh | tail -2
```

## 完成标准

- [ ] `bash scripts/test.sh` 输出 `RESULT passed=90 failed=0` 与 `ALL TESTS PASSED`
- [ ] 本任务列出的验证命令输出与预期一致
- [ ] `git status` 干净，已合并，README 状态已更新
- [ ] 按 AGENTS.md §8 报告

## 常见错误

- `log_lines[-1]` 是胜利日志；不要改 `victory_tech`。
- 本任务测试数不变，仍是 90。
