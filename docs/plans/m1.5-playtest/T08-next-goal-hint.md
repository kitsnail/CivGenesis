# T08 B8 下一个目标提示

> 开始前先读 `AGENTS.md`。依赖：T07。分支：`task/T08-next-goal-hint`。
> 本文件代码已在 Godot 4.7.2 / M1 Max 的 `/tmp` 原型中按顺序验证（先红后绿）。**原样抄写，不要改进。**

**目标：** 在 `TopBar` 增加 `goal_label`，每次 `refresh` 计算并显示“下一步”提示：完成当前研究、研究最便宜科技、建造最便宜可用建筑，或积累资源。

**为什么：** 对应 SPEC §4.6 / backlog B8：无教程/目标提示违背支柱 P4；提示只读，不改变游戏状态。

**文件：**
- 修改：`src/ui/top_bar.gd`（下面给出修改后的完整文件）
- 修改：`src/ui/main.gd`（下面给出修改后的完整文件；`refresh_ui` 已调用 `top_bar.refresh`，无需额外改动）
- 修改：`tests/unit/test_ui_panels.gd`（下面给出修改后的完整文件）

## 步骤

- [ ] **步骤 1：确认基线并建分支**

```bash
git status --short          # 预期：无输出
git switch main
bash scripts/test.sh | tail -1   # 预期：ALL TESTS PASSED
git switch -c task/T08-next-goal-hint
```

- [ ] **步骤 2：先改测试（红）**

文件 `tests/unit/test_ui_panels.gd`（完整内容，原样写入）：

```gdscript
extends TestCase
## UI panels are plain Controls: they can be built and refreshed without a running scene.
## These tests catch script errors and check the visible text reflects game state.

var data := GameData.load_from_dir("res://data")


func test_top_bar_shows_year_and_population() -> void:
	var g := Game.new_game(data, 1)
	var bar := TopBar.new()
	bar.refresh(g, 1)
	assert_true(bar._status.text.contains("公元前 12000 年"), bar._status.text)
	assert_true(bar._status.text.contains("人口 10/12"), bar._status.text)
	bar.free()


func test_jobs_panel_hides_locked_jobs() -> void:
	var g := Game.new_game(data, 1)
	var p := JobsPanel.new()
	p.setup(data)
	p.refresh(g)
	assert_true(p._rows["gatherer"]["row"].visible)
	assert_true(not p._rows["hunter"]["row"].visible)
	g.techs.assign(["stone_tools", "hunting"])
	p.refresh(g)
	assert_true(p._rows["hunter"]["row"].visible)
	p.free()


func test_build_panel_shows_unlocked_buildings_with_cost() -> void:
	var g := Game.new_game(data, 1)
	var p := BuildPanel.new()
	p.setup(data)
	g.techs.assign(["fire"])
	p.refresh(g, "campfire")
	var btn: Button = p._buttons["campfire"]
	assert_true(btn.visible)
	assert_true(btn.button_pressed)
	assert_true(btn.text.contains("木10"), btn.text)
	assert_true(not p._buttons["hut"].visible)
	p.free()


func test_tech_panel_states() -> void:
	var g := Game.new_game(data, 1)
	var p := TechPanel.new()
	p.setup(data)
	g.techs.assign(["fire"])
	p.refresh(g)
	assert_true(p._buttons["fire"].disabled and p._buttons["fire"].text.begins_with("✓"))
	assert_true(not p._buttons["stone_tools"].disabled)
	assert_true(p._buttons["hunting"].disabled and p._buttons["hunting"].text.contains("石器"))
	p.free()


func test_main_log_panel_has_background() -> void:
	var m := Main.new()
	var panel := m._make_log_panel()
	assert_true(panel is PanelContainer)
	assert_eq(m.log_label.get_parent(), panel)
	var style = panel.get_theme_stylebox("panel")
	assert_true(style is StyleBoxFlat)
	assert_eq(style.bg_color, Color(0.05, 0.05, 0.08, 0.75))
	panel.free()
	m.info_label.free()
	m.map_view.free()
	m.camera.free()
	m.top_bar.free()
	m.jobs_panel.setup(data)
	m.build_panel.setup(data)
	m.tech_panel.setup(data)
	m.jobs_panel.free()
	m.build_panel.free()
	m.tech_panel.free()
	m.victory_dialog.free()
	m.free()


func test_map_view_territory_boundary_edges() -> void:
	var g := Game.new_game(data, 1)
	var view := MapView.new()
	view.setup(g)
	var edges := view.territory_boundary_edges()
	assert_true(edges.size() > 0)
	var cells := Rules.territory_cells(g)
	var inside := {}
	for c in cells:
		inside[c] = true
	for e in edges:
		assert_true(inside.has(e[0]))
		assert_true(not inside.has(e[1]))
	view.free()


func test_top_bar_shows_next_goal() -> void:
	var g := Game.new_game(data, 1)
	var bar := TopBar.new()
	bar.refresh(g, 1)
	assert_true(bar.goal_label.text.begins_with("下一步："))
	assert_true(bar.goal_label.text.contains("研究"))
	g.current_research = "fire"
	g.research_progress["fire"] = 10.0
	bar.refresh(g, 1)
	assert_true(bar.goal_label.text.contains("完成「火」"))
	bar.free()
```

- [ ] **步骤 3：运行测试，确认失败（红）**

```bash
bash scripts/test.sh; echo "exit=$?"
```

预期：输出中含有

```
SCRIPT ERROR: Invalid access to property or key 'goal_label' on a base object of type 'PanelContainer (TopBar)'.
FAIL res://tests/unit/test_ui_panels.gd::test_top_bar_shows_next_goal -> no assertions ran
```

最后一行为 `TESTS FAILED: ...`，`exit=1`。

- [ ] **步骤 4：写实现 `src/ui/top_bar.gd`**

文件 `src/ui/top_bar.gd`（完整内容，原样写入）：

```gdscript
class_name TopBar
extends PanelContainer
## Year / era / population / resources, plus speed and save/load buttons.
## Controls are created once in _init(); refresh() only updates text (never rebuilds,
## so buttons are not freed while the player is clicking them).

signal speed_selected(speed: int)
signal save_pressed
signal load_pressed

const SPEEDS := [0, 1, 2, 4]
const SPEED_LABELS := ["暂停", "1x", "2x", "4x"]

var _status := Label.new()
var goal_label := Label.new()
var _speed_buttons: Array[Button] = []


func _init() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	add_child(row)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.add_theme_font_size_override("font_size", 16)
	row.add_child(_status)
	goal_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	goal_label.add_theme_font_size_override("font_size", 14)
	row.add_child(goal_label)
	for i in SPEEDS.size():
		var b := Button.new()
		b.text = SPEED_LABELS[i]
		b.toggle_mode = true
		b.pressed.connect(speed_selected.emit.bind(SPEEDS[i]))
		row.add_child(b)
		_speed_buttons.append(b)
	var save := Button.new()
	save.text = "保存"
	save.pressed.connect(save_pressed.emit)
	row.add_child(save)
	var load := Button.new()
	load.text = "读取"
	load.pressed.connect(load_pressed.emit)
	row.add_child(load)


func refresh(g: Game, speed: int) -> void:
	var prod := Rules.production_per_tick(g)
	var food_net := float(prod["food"]) - Rules.food_consumption(g)
	_status.text = "%s · %s    人口 %d/%d    食物 %d (%+.1f)    木材 %d (%+.1f)    石料 %d (%+.1f)    知识 %+.1f/回合" % [
		Game.format_year(g.year), g.era_data()["name"], g.population, Rules.housing(g),
		int(g.resources["food"]), food_net, int(g.resources["wood"]), float(prod["wood"]),
		int(g.resources["stone"]), float(prod["stone"]), float(prod["knowledge"]),
	]
	goal_label.text = _next_goal(g)
	for i in SPEEDS.size():
		_speed_buttons[i].button_pressed = SPEEDS[i] == speed


## Read-only hint for the next useful step.
func _next_goal(g: Game) -> String:
	if g.current_research != "":
		var tech: Dictionary = g.data.techs[g.current_research]
		var progress := float(g.research_progress.get(g.current_research, 0.0))
		return "下一步：完成「%s」（进度 %d/%d）" % [tech["name"], int(progress), int(tech["cost"])]
	var researchable := Rules.researchable_techs(g)
	if not researchable.is_empty():
		var best := ""
		var best_remaining := INF
		for t in researchable:
			var remaining := float(g.data.techs[t]["cost"]) - float(g.research_progress.get(t, 0.0))
			if remaining < best_remaining:
				best_remaining = remaining
				best = t
		return "下一步：研究「%s」（剩余 %d）" % [g.data.techs[best]["name"], int(best_remaining)]
	var buildable: Array[String] = []
	for b in Rules.available_buildings(g):
		for cell in Rules.territory_cells(g):
			if Actions.can_build(g, b, cell) == "":
				buildable.append(b)
				break
	if not buildable.is_empty():
		var cheapest := ""
		var cheapest_total := INF
		for b in buildable:
			var total := 0.0
			for res in g.data.buildings[b].get("cost", {}):
				total += float(g.data.buildings[b]["cost"][res])
			if total < cheapest_total:
				cheapest_total = total
				cheapest = b
		return "下一步：建造「%s」" % g.data.buildings[cheapest]["name"]
	return "下一步：积累资源（食物/木材/石料）"
```

- [ ] **步骤 5：写 `src/ui/main.gd`（完整内容，原样写入）**

文件 `src/ui/main.gd`（完整内容，原样写入）：

```gdscript
class_name Main
extends Node
## Root of the game scene. Owns the Game, runs the tick clock, wires UI signals to Actions.
## All UI is built in code (no hand-edited .tscn files besides main.tscn).
##
## Command-line options (after `--`):
##   --seed=N          start a new game with this map seed (default: random)
##   --autoplay        let AutoPlayer make decisions every tick (smoke tests, demos)
##   --speed=N         initial speed: 0,1,2,4 (default 1)
##   --ticks=N         fast-forward N ticks (with AutoPlayer) right after start
##   --screenshot=PATH save a PNG of the window after 90 frames, then quit (needs a window, not --headless)

const SECONDS_PER_TICK := 1.5  # at speed 1x
const SAVE_SLOT := "slot1"

var data: GameData
var game: Game
var speed := 1
var build_mode := ""  # building id being placed, or ""
var autoplay := false
var screenshot_path := ""
var fast_forward_ticks := 0

var _accum := 0.0
var _frames := 0
var map_view := MapView.new()
var camera := MapCamera.new()
var top_bar := TopBar.new()
var jobs_panel := JobsPanel.new()
var build_panel := BuildPanel.new()
var tech_panel := TechPanel.new()
var log_label := RichTextLabel.new()
var info_label := Label.new()
var victory_dialog := AcceptDialog.new()


func _ready() -> void:
	data = GameData.load_from_dir("res://data")
	if not data.errors.is_empty():
		push_error("Invalid game data: %s" % str(data.errors))
		get_tree().quit(1)
		return
	var map_seed := randi()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			map_seed = int(arg.get_slice("=", 1))
		elif arg == "--autoplay":
			autoplay = true
		elif arg.begins_with("--speed="):
			speed = int(arg.get_slice("=", 1))
		elif arg.begins_with("--ticks="):
			fast_forward_ticks = int(arg.get_slice("=", 1))
		elif arg.begins_with("--screenshot="):
			screenshot_path = arg.get_slice("=", 1)
	_build_ui()
	var g := Game.new_game(data, map_seed)
	for i in fast_forward_ticks:
		AutoPlayer.play_turn(g)
		Simulation.tick(g)
	start_game(g)
	print("CivGenesis started: seed=%d tick=%d year=%d pop=%d techs=%d" % [map_seed, g.tick_count, g.year, g.population, g.techs.size()])


func start_game(g: Game) -> void:
	game = g
	build_mode = ""
	map_view.setup(game)
	camera.position = map_view.cell_center(game.territory_center)
	refresh_ui()


## Build the log panel: a translucent background so the log is readable over the map.
func _make_log_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.05, 0.08, 0.75)
	style.border_color = Color(1, 1, 1, 0.15)
	style.set_border_width_all(1)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", style)
	panel.add_child(log_label)
	return panel


func _build_ui() -> void:
	add_child(map_view)
	map_view.add_child(camera)
	camera.make_current()
	map_view.cell_clicked.connect(_on_cell_clicked)

	var layer := CanvasLayer.new()
	add_child(layer)
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	root.add_child(top_bar)
	top_bar.speed_selected.connect(func(s): speed = s; refresh_ui())
	top_bar.save_pressed.connect(_on_save)
	top_bar.load_pressed.connect(_on_load)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(body)

	var tabs := TabContainer.new()
	tabs.custom_minimum_size = Vector2(340, 0)
	body.add_child(tabs)
	for pair in [["人口", jobs_panel], ["建造", build_panel], ["科技", tech_panel]]:
		var scroll := ScrollContainer.new()
		scroll.name = pair[0]
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		pair[1].size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(pair[1])
		tabs.add_child(scroll)
	jobs_panel.setup(data)
	build_panel.setup(data)
	tech_panel.setup(data)
	jobs_panel.job_delta.connect(_on_job_delta)
	build_panel.building_selected.connect(func(b): build_mode = b; refresh_ui())
	tech_panel.research_selected.connect(_on_research)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(spacer)

	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(360, 0)
	body.add_child(right)
	info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(info_label)
	log_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_label.scroll_following = true
	right.add_child(_make_log_panel())

	victory_dialog.title = "文明的曙光"
	victory_dialog.dialog_text = "你的部落发明了文字，MVP 通关！"
	add_child(victory_dialog)


func _process(delta: float) -> void:
	_frames += 1
	if screenshot_path != "" and _frames == 90:
		get_viewport().get_texture().get_image().save_png(screenshot_path)
		get_tree().quit()
	if game == null or speed == 0 or game.victory:
		return
	_accum += delta * speed
	if _accum < SECONDS_PER_TICK:
		return
	_accum = 0.0
	if autoplay:
		AutoPlayer.play_turn(game)
	Simulation.tick(game)
	if game.victory:
		victory_dialog.popup_centered()
	refresh_ui()
	map_view.redraw_map()


func refresh_ui() -> void:
	top_bar.refresh(game, speed)
	jobs_panel.refresh(game)
	build_panel.refresh(game, build_mode)
	tech_panel.refresh(game)
	log_label.text = "\n".join(game.log_lines)


func show_message(text: String) -> void:
	info_label.text = text


func _on_job_delta(job_id: String, delta: int) -> void:
	var err := Actions.assign_job(game, job_id, delta)
	if err != "":
		show_message(err)
	refresh_ui()


func _on_research(tech_id: String) -> void:
	var err := Actions.set_research(game, tech_id)
	show_message(err if err != "" else "开始研究「%s」" % data.techs[tech_id]["name"])
	refresh_ui()


func _on_cell_clicked(cell: Vector2i) -> void:
	if build_mode != "":
		var err := Actions.build(game, build_mode, cell)
		show_message(err if err != "" else "建成了%s" % data.buildings[build_mode]["name"])
		refresh_ui()
		map_view.redraw_map()
		return
	var terrain: Dictionary = data.terrains[data.terrain_index[game.map.get_terrain(cell)]]
	var in_territory := Rules.territory_cells(game).has(cell)
	show_message("地块 (%d, %d)：%s%s" % [cell.x, cell.y, terrain["name"], "（领地内）" if in_territory else ""])


func _on_save() -> void:
	var err := SaveSystem.save_to_path(game, SaveSystem.slot_path(SAVE_SLOT))
	show_message(err if err != "" else "已保存")


func _on_load() -> void:
	var g := SaveSystem.load_from_path(data, SaveSystem.slot_path(SAVE_SLOT))
	if g == null:
		show_message("没有可读取的存档")
		return
	start_game(g)
	show_message("已读取存档")
```

- [ ] **步骤 6：运行测试，确认通过（绿）**

```bash
bash scripts/test.sh; echo "exit=$?"
```

预期最后两行：

```
RESULT passed=64 failed=0
ALL TESTS PASSED
```

`exit=0`。输出中**不得**出现任何 `SCRIPT ERROR` 或 `ERROR:` 行。

- [ ] **步骤 7：额外验证（冒烟）**

```bash
bash scripts/smoke.sh | tail -2
```

预期：`CivGenesis started: ...` 与 `SMOKE PASSED`，`exit=0`。

- [ ] **步骤 8：提交并合并**

```bash
git add -A
git status --short   # 核对：只应出现 src/ui/top_bar.gd、src/ui/main.gd、tests/unit/test_ui_panels.gd
git commit -m "feat(ui): show next goal hint in top bar"
git switch main
git merge --no-ff task/T08-next-goal-hint -m "merge: T08 next goal hint"
bash scripts/test.sh | tail -2
```

预期：合并后最后一行仍为 `ALL TESTS PASSED`。然后更新 README 状态并单独提交。

## 完成标准

- [ ] `bash scripts/test.sh` 输出 `RESULT passed=64 failed=0` 与 `ALL TESTS PASSED`
- [ ] `goal_label` 初始显示“下一步：研究「火」”；当前研究时显示“完成「火」（进度 10/40）”
- [ ] 提示只读，不改变游戏状态
- [ ] `bash scripts/smoke.sh` 输出 `SMOKE PASSED`
- [ ] `git status` 干净，任务已合并到 main，README 状态已更新
- [ ] 按 AGENTS.md §8 输出报告，贴出真实命令输出

## 常见错误

- `goal_label` 必须在 `_init` 中创建并加入 `row`，否则 `refresh` 访问时不存在。
- `_next_goal` 中“可建造”要同时满足解锁、资源、地形、地块空闲；用 `Actions.can_build` 检查，不要只看资源。
- 最便宜建筑按总资源成本比较；不要按单一资源比较。
- 提示只读：不要调用 `Actions.set_research`/`Actions.build` 改变状态。
