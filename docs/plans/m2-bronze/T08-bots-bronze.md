# T08 机器人适配

> 开始前先读 `AGENTS.md`。依赖：T03–T06。分支：`task/T08-bots-bronze`。

**目标：** 让 `AutoPlayer` 建立聚落并逐格铺路；`expand`/`hoard`/`random` 适配新科技、建筑与聚落指令。

**为什么：** SPEC §4.6。机器人只调用 `Actions.*`；可硬编码科技/建筑 id（AGENTS §5.6 例外），`Rules` 不硬编码。

**文件：**
- 修改：`src/core/auto_player.gd`
- 修改：`src/core/bots/expand_bot.gd`
- 修改：`src/core/bots/hoard_bot.gd`
- 修改：`src/core/bots/random_bot.gd`
- 修改：`tests/unit/test_bots.gd`

## 步骤

- [ ] **步骤 1：确认基线并建分支**

```bash
git status --short          # 预期：无输出
git switch main
bash scripts/test.sh | tail -1   # 预期：ALL TESTS PASSED
git switch -c task/T08-bots-bronze
```

- [ ] **步骤 2：写测试**

文件 `tests/unit/test_bots.gd`（完整内容，原样写入）：

```gdscript
extends TestCase

var data := GameData.load_from_dir("res://data")


func _find_road_site(g: Game) -> Vector2i:
	var home := Vector2i(int(g.settlements[0]["x"]), int(g.settlements[0]["y"]))
	for y in g.map.height:
		for x in g.map.width:
			var cell := Vector2i(x, y)
			if not g.map.is_land(cell) or HexMath.distance(home, cell) != 4:
				continue
			var path := Rules.road_path(g, home, cell)
			var ok := true
			for c in path:
				if not ["plains", "grassland", "hills"].has(g.map.get_terrain(c)):
					ok = false
					break
			if ok:
				return cell
	return Vector2i(-1, -1)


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


func test_auto_player_founds_settlement() -> void:
	var g := Game.new_game(data, 1)
	g.techs.assign(["writing", "settlement"])
	g.resources["wood"] = 30.0
	g.resources["stone"] = 20.0
	AutoPlayer.play_turn(g)
	assert_eq(g.settlements.size(), 2)


func test_auto_player_builds_road_between_settlements() -> void:
	var g := Game.new_game(data, 2)
	g.techs.assign(["writing", "settlement", "roads"])
	g.resources["wood"] = 100.0
	g.resources["stone"] = 100.0
	var site := _find_road_site(g)
	assert_true(site.x >= 0, "no suitable road site")
	g.settlements.append({"id": "settlement_1", "x": site.x, "y": site.y})
	for i in 10:
		AutoPlayer.play_turn(g)
		Simulation.tick(g)
	assert_true(Rules.connected_settlement_pairs(g) >= 1)


func test_expand_bot_research_order_includes_settlement() -> void:
	var g := Game.new_game(data, 1)
	g.techs.assign(["writing", "quarrying", "bronze_working"])
	var bot := ExpandBot.new()
	bot.play_turn(g)
	assert_eq(g.current_research, "settlement")


func test_hoard_bot_research_order_includes_trade() -> void:
	var g := Game.new_game(data, 1)
	g.techs.assign(["writing", "quarrying", "settlement", "bronze_working", "roads", "city"])
	var bot := HoardBot.new()
	bot.play_turn(g)
	assert_eq(g.current_research, "trade")


func test_random_bot_keeps_settlements_invariant() -> void:
	var g := Game.new_game(data, 1)
	var bot := RandomBot.new(1)
	for i in 100:
		bot.play_turn(g)
		Simulation.tick(g)
		assert_true(g.settlements.size() >= 1)
		var seen := {}
		for gp in g.great_people:
			assert_true(not seen.has(gp))
			seen[gp] = true
```

- [ ] **步骤 3：运行测试，确认失败（红）**

```bash
bash scripts/test.sh; echo "exit=$?"
```

预期：含 `FAIL ... test_auto_player_founds_settlement`（`AutoPlayer` 尚未建立聚落）或 `FAIL ... test_expand_bot_research_order_includes_settlement`，`exit=1`。

- [ ] **步骤 4：写实现**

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
	_found_settlements(g)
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


## Found one new settlement if the limit allows and a legal site exists.
static func _found_settlements(g: Game) -> void:
	if Rules.settlement_limit(g) <= g.settlements.size():
		return
	var seen := {}
	for s in g.settlements:
		var center := Vector2i(int(s["x"]), int(s["y"]))
		for cell in g.map.cells_in_radius(center, 4):
			if HexMath.distance(center, cell) != 4 or seen.has(cell):
				continue
			seen[cell] = true
			if not g.map.is_land(cell):
				continue
			var blocked := false
			for b in g.buildings:
				if b["x"] == cell.x and b["y"] == cell.y:
					blocked = true
					break
			if blocked:
				continue
			var ok := true
			for other in g.settlements:
				var other_center := Vector2i(int(other["x"]), int(other["y"]))
				if HexMath.distance(other_center, cell) != 4:
					ok = false
					break
			if not ok:
				continue
			if Actions.found_settlement(g, cell) == "":
				return


## Build one thing per turn. Roads between unconnected settlements come first.
static func _build(g: Game) -> void:
	if _build_road(g):
		return
	var order := ["campfire", "farm", "farm", "hut", "brick_house", "granary", "pasture", "hunting_camp",
		"road", "market", "city", "bronze_workshop"]
	for b in order:
		if b in ["hut", "brick_house"] and g.population < Rules.housing(g) - 2:
			continue
		if b == "farm" and int(g.jobs.get("farmer", 0)) < Rules.job_capacity(g, "farmer"):
			continue
		for cell in Rules.territory_cells(g):
			if Actions.build(g, b, cell) == "":
				return


## Lay one road cell on the shortest path of the first unconnected settlement pair.
static func _build_road(g: Game) -> bool:
	for i in g.settlements.size():
		for j in range(i + 1, g.settlements.size()):
			var a := Vector2i(int(g.settlements[i]["x"]), int(g.settlements[i]["y"]))
			var b := Vector2i(int(g.settlements[j]["x"]), int(g.settlements[j]["y"]))
			if Rules.road_connected(g, a, b):
				continue
			var path := Rules.road_path(g, a, b)
			for cell in path:
				if Actions.can_build(g, "road", cell) == "":
					Actions.build(g, "road", cell)
					return true
	return false
```

文件 `src/core/bots/expand_bot.gd`（完整内容，原样写入）：

```gdscript
class_name ExpandBot
extends RefCounted
## Prioritises population and housing: a few specialists, food covering 90% of
## the population (a deliberate gap), then housing/farm buildings. Only calls Actions.*.

const FOOD_JOBS := ["farmer", "hunter", "fisher", "gatherer"]
const SPECIALISTS := ["woodcutter", "stonecutter", "elder"]
const BUILD_ORDER := ["campfire", "hut", "hut", "brick_house", "farm", "granary", "road", "market", "city"]
const RESEARCH_ORDER := ["thatch_hut", "cooking", "weaving", "mud_brick", "agriculture", "pottery",
	"settlement", "roads", "city", "trade", "great_people", "bronze_city"]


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

文件 `src/core/bots/hoard_bot.gd`（完整内容，原样写入）：

```gdscript
class_name HoardBot
extends RefCounted
## Prioritises food surplus and storage: few specialists, food covering 1.6x
## the population, then granaries/farms/pastures. Only calls Actions.*.

const FOOD_JOBS := ["farmer", "hunter", "fisher", "gatherer"]
const SPECIALISTS := ["woodcutter", "stonecutter", "elder"]
const BUILD_ORDER := ["campfire", "granary", "granary", "farm", "pasture", "hut", "market", "city"]
const RESEARCH_ORDER := ["pottery", "agriculture", "irrigation", "animal_husbandry", "cooking",
	"trade", "great_people", "bronze_city"]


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
	for cell in _legal_settlement_cells(g):
		commands.append(["settlement", cell])
	if commands.is_empty():
		return
	var cmd: Array = commands[rng.randi_range(0, commands.size() - 1)]
	if cmd[0] == "job":
		Actions.assign_job(g, cmd[1], cmd[2])
	elif cmd[0] == "research":
		Actions.set_research(g, cmd[1])
	elif cmd[0] == "settlement":
		Actions.found_settlement(g, cmd[1])
	else:
		Actions.build(g, cmd[1], cmd[2])


## Read-only scan of sites where Actions.found_settlement would succeed.
func _legal_settlement_cells(g: Game) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if g.settlements.size() >= Rules.settlement_limit(g):
		return out
	var wood := Rules.sum_effect_entry(g, "settlement_cost", "wood")
	var stone := Rules.sum_effect_entry(g, "settlement_cost", "stone")
	if float(g.resources.get("wood", 0.0)) < wood or float(g.resources.get("stone", 0.0)) < stone:
		return out
	var seen := {}
	for s in g.settlements:
		var center := Vector2i(int(s["x"]), int(s["y"]))
		for cell in g.map.cells_in_radius(center, 4):
			if HexMath.distance(center, cell) != 4 or seen.has(cell):
				continue
			seen[cell] = true
			if not g.map.is_land(cell):
				continue
			var blocked := false
			for b in g.buildings:
				if b["x"] == cell.x and b["y"] == cell.y:
					blocked = true
					break
			if blocked:
				continue
			var ok := true
			for other in g.settlements:
				var other_center := Vector2i(int(other["x"]), int(other["y"]))
				if HexMath.distance(other_center, cell) != 4:
					ok = false
					break
			if ok:
				out.append(cell)
	return out
```

- [ ] **步骤 5：运行测试，确认通过（绿）**

```bash
bash scripts/test.sh; echo "exit=$?"
```

预期最后两行：`RESULT passed=95 failed=0` / `ALL TESTS PASSED`，`exit=0`。输出中不得出现 `SCRIPT ERROR` 或 `ERROR:`。

- [ ] **步骤 6：额外验证**

```bash
bash scripts/test.sh test_bots | tail -3   # 预期：RESULT passed=11 failed=0 / ALL TESTS PASSED
```

- [ ] **步骤 7：提交并合并**

```bash
git add -A
git status --short   # 核对：只有本任务的文件及其 .uid
git commit -m "<type>(<scope>): <描述>"
git switch main
git merge --no-ff task/T08-bots-bronze -m "merge: T08 机器人适配"
bash scripts/test.sh | tail -2
```

## 完成标准

- [ ] `bash scripts/test.sh` 输出 `RESULT passed=95 failed=0` 与 `ALL TESTS PASSED`
- [ ] 本任务列出的验证命令输出与预期一致
- [ ] `git status` 干净，已合并，README 状态已更新
- [ ] 按 AGENTS.md §8 报告

## 常见错误

- `AutoPlayer._build` 每回合只建一个东西；道路优先，铺一格后返回。
- 道路格必须地形适合（plains/grassland/hills）且在领地内；路径格不适合就跳过。
- `RandomBot` 仍用独立 RNG（`seed * 1000 + 7`），不得使用 `game.rng`。
