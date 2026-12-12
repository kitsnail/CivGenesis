# T09 UI 多聚落/道路/伟人

> 开始前先读 `AGENTS.md`。依赖：T06。分支：`task/T09-ui-bronze`。

**目标：** 更新 `MapView`（多聚落领地、道路、聚落中心）、`TopBar`（聚落/贸易信息与下一步提示）、新增 `SettlementsPanel`，并在 `Main` 增加「聚落」标签页与青铜胜利文案。

**为什么：** SPEC §4.7。所有 UI 仍用代码构建，不新建 `.tscn`/`.tres`，不引入素材。

**文件：**
- 修改：`src/ui/main.gd`
- 修改：`src/ui/map_view.gd`
- 修改：`src/ui/top_bar.gd`
- 新建：`src/ui/settlements_panel.gd`
- 修改：`tests/unit/test_ui_panels.gd`

## 步骤

- [ ] **步骤 1：确认基线并建分支**

```bash
git status --short          # 预期：无输出
git switch main
bash scripts/test.sh | tail -1   # 预期：ALL TESTS PASSED
git switch -c task/T09-ui-bronze
```

- [ ] **步骤 2：写测试**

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


func test_top_bar_shows_settlements_and_trade() -> void:
	var g := Game.new_game(data, 1)
	var bar := TopBar.new()
	bar.refresh(g, 1)
	assert_true(bar._status.text.contains("聚落 1"), bar._status.text)
	assert_true(bar._status.text.contains("贸易"), bar._status.text)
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


func test_settlements_panel_lists_and_button() -> void:
	var g := Game.new_game(data, 1)
	var p := SettlementsPanel.new()
	p.refresh(g)
	assert_true(p._list.text.contains("home"), p._list.text)
	assert_true(p._button.disabled, "limit 1 with one settlement")
	g.techs.assign(["writing", "settlement"])
	p.refresh(g)
	assert_true(not p._button.disabled, "settlement tech raises the limit to 2")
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
	m.settlements_panel.free()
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


func test_map_view_road_cells() -> void:
	var g := Game.new_game(data, 1)
	g.techs.assign(["writing", "settlement", "roads"])
	g.resources["wood"] = 10.0
	g.resources["stone"] = 10.0
	assert_eq(Actions.build(g, "road", g.territory_center), "")
	assert_eq(Rules.road_cells(g).size(), 1)
	var view := MapView.new()
	view.setup(g)
	assert_true(view.territory_boundary_edges().size() > 0)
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


func test_top_bar_next_goal_settlement() -> void:
	var g := Game.new_game(data, 1)
	g.techs.assign(data.tech_order)
	var bar := TopBar.new()
	bar.refresh(g, 1)
	assert_true(bar.goal_label.text.contains("建立聚落"), bar.goal_label.text)
	bar.free()


func test_top_bar_next_goal_build_when_settlements_full() -> void:
	var g := Game.new_game(data, 1)
	g.techs.assign(data.tech_order)
	var home := g.territory_center
	g.settlements = [
		{"id": "home", "x": home.x, "y": home.y},
		{"id": "s1", "x": home.x + 4, "y": home.y},
		{"id": "s2", "x": home.x + 8, "y": home.y},
	]
	g.resources["wood"] = 100.0
	g.resources["stone"] = 100.0
	var bar := TopBar.new()
	bar.refresh(g, 1)
	assert_true(bar.goal_label.text.contains("建造"), bar.goal_label.text)
	bar.free()
```

- [ ] **步骤 3：运行测试，确认失败（红）**

```bash
bash scripts/test.sh; echo "exit=$?"
```

预期：含 `SCRIPT ERROR: Parse Error: Identifier "SettlementsPanel" not declared` 或 `FAIL ... test_settlements_panel_lists_and_button`，`exit=1`。

- [ ] **步骤 4：写实现**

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
var settlement_mode := false  # placing a new settlement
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
var settlements_panel := SettlementsPanel.new()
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
	settlement_mode = false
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
	for pair in [["人口", jobs_panel], ["建造", build_panel], ["科技", tech_panel], ["聚落", settlements_panel]]:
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
	build_panel.building_selected.connect(func(b): build_mode = b; settlement_mode = false; refresh_ui())
	tech_panel.research_selected.connect(_on_research)
	settlements_panel.found_requested.connect(func(): settlement_mode = true; build_mode = ""; refresh_ui())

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

	victory_dialog.title = "青铜城市"
	victory_dialog.dialog_text = "你的文明建成了青铜城市，M2 通关！"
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
	settlements_panel.refresh(game)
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
	if settlement_mode:
		var err := Actions.found_settlement(game, cell)
		show_message(err if err != "" else "建立了新的聚落")
		settlement_mode = false
		refresh_ui()
		map_view.redraw_map()
		return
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

文件 `src/ui/map_view.gd`（完整内容，原样写入）：

```gdscript
class_name MapView
extends Node2D
## Draws the hex map, territory, roads, buildings and the selected cell.
## Emits cell_clicked when the player left-clicks a map cell.
## Call redraw_map() after the game state changes.

signal cell_clicked(cell: Vector2i)

const HEX_SIZE := 22.0
const BUILDING_COLORS := {
	"campfire": Color(1.0, 0.55, 0.1), "hut": Color(0.85, 0.7, 0.4),
	"hunting_camp": Color(0.6, 0.35, 0.2), "granary": Color(0.95, 0.85, 0.5),
	"farm": Color(0.95, 0.9, 0.3), "pasture": Color(0.75, 0.95, 0.55),
	"brick_house": Color(0.8, 0.4, 0.3),
	"bronze_workshop": Color(0.55, 0.45, 0.35), "city": Color(0.7, 0.7, 0.8),
	"road": Color(0.25, 0.25, 0.25), "market": Color(0.9, 0.65, 0.3),
}

var game: Game
var selected_cell := Vector2i(-1, -1)
var _terrain_colors: Array[Color] = []


func setup(p_game: Game) -> void:
	game = p_game
	_terrain_colors.clear()
	for t in game.data.terrains:
		_terrain_colors.append(Color.html(t["color"]))
	redraw_map()


func redraw_map() -> void:
	queue_redraw()


## Pixel size of the whole map (used by the camera to clamp/centre).
func map_pixel_size() -> Vector2:
	return HexMath.cell_to_pixel(Vector2i(game.map.width, game.map.height), HEX_SIZE)


func cell_center(cell: Vector2i) -> Vector2:
	return HexMath.cell_to_pixel(cell, HEX_SIZE)


## Pairs (territory cell, neighbour outside the territory) for the outer boundary.
func territory_boundary_edges() -> Array:
	var cells := Rules.territory_cells(game)
	var inside := {}
	for c in cells:
		inside[c] = true
	var edges: Array = []
	for c in cells:
		for n in HexMath.neighbors(c):
			if not inside.has(n):
				edges.append([c, n])
	return edges


func _draw() -> void:
	if game == null:
		return
	var map := game.map
	for y in map.height:
		for x in map.width:
			var c := Vector2i(x, y)
			var pts := HexMath.corners(cell_center(c), HEX_SIZE + 0.5)
			draw_colored_polygon(pts, _terrain_colors[map.tiles[y * map.width + x]])
	_draw_territory()
	_draw_roads()
	var font := ThemeDB.fallback_font
	for b in game.buildings:
		if bool(game.data.buildings[b["id"]].get("road", false)):
			continue
		var center := cell_center(Vector2i(b["x"], b["y"]))
		draw_circle(center, HEX_SIZE * 0.55, BUILDING_COLORS.get(b["id"], Color.WHITE))
		var label: String = game.data.buildings[b["id"]]["name"].substr(0, 1)
		draw_string(font, center + Vector2(-7, 6), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.BLACK)
	if game.map.in_bounds(selected_cell):
		var sel := HexMath.corners(cell_center(selected_cell), HEX_SIZE)
		sel.append(sel[0])
		draw_polyline(sel, Color.WHITE, 3.0)


func _draw_territory() -> void:
	for c in Rules.territory_cells(game):
		var pts := HexMath.corners(cell_center(c), HEX_SIZE)
		draw_colored_polygon(pts, Color(1, 1, 1, 0.12))
	for edge in territory_boundary_edges():
		var c: Vector2i = edge[0]
		var n: Vector2i = edge[1]
		var pts := HexMath.corners(cell_center(c), HEX_SIZE)
		var edge_mid := (cell_center(c) + cell_center(n)) / 2.0
		var best_i := -1
		var best_d := INF
		for i in 6:
			var a := pts[i]
			var b := pts[(i + 1) % 6]
			var mid := (a + b) / 2.0
			var d := mid.distance_squared_to(edge_mid)
			if d < best_d:
				best_d = d
				best_i = i
		draw_line(pts[best_i], pts[(best_i + 1) % 6], Color(1, 1, 0.7, 0.85), 2.0)
	for s in game.settlements:
		var center := cell_center(Vector2i(int(s["x"]), int(s["y"])))
		draw_circle(center, HEX_SIZE * 0.35, Color(1, 0.9, 0.3, 0.9))


func _draw_roads() -> void:
	var roads := Rules.road_cells(game)
	for c in roads:
		var pts := HexMath.corners(cell_center(c), HEX_SIZE)
		draw_colored_polygon(pts, Color(0.25, 0.25, 0.25, 0.85))
	for c in roads:
		for n in game.map.neighbors(c):
			if roads.has(n):
				draw_line(cell_center(c), cell_center(n), Color(0.15, 0.15, 0.15, 0.9), 2.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var cell := HexMath.pixel_to_cell(get_global_mouse_position(), HEX_SIZE)
		if game != null and game.map.in_bounds(cell):
			selected_cell = cell
			cell_clicked.emit(cell)
			queue_redraw()
```

文件 `src/ui/top_bar.gd`（完整内容，原样写入）：

```gdscript
class_name TopBar
extends PanelContainer
## Year / era / population / resources / settlements / trade, plus speed and save/load buttons.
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
	var trade := Rules.trade_income(g)
	_status.text = "%s · %s    人口 %d/%d    食物 %d (%+.1f)    木材 %d (%+.1f)    石料 %d (%+.1f)    知识 %+.1f/回合    聚落 %d    贸易 +%.1f 食物/+%.1f 木材" % [
		Game.format_year(g.year), g.era_data()["name"], g.population, Rules.housing(g),
		int(g.resources["food"]), food_net, int(g.resources["wood"]), float(prod["wood"]),
		int(g.resources["stone"]), float(prod["stone"]), float(prod["knowledge"]),
		g.settlements.size(), float(trade["food"]), float(trade["wood"]),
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
	if Rules.settlement_limit(g) > g.settlements.size():
		return "下一步：建立聚落"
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

文件 `src/ui/settlements_panel.gd`（完整内容，原样写入）：

```gdscript
class_name SettlementsPanel
extends VBoxContainer
## Lists settlements and the limit, and offers a "found settlement" placement mode.
## Built in code (no .tscn), like the other panels.

signal found_requested

var _hint := Label.new()
var _list := Label.new()
var _button := Button.new()


func _init() -> void:
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_hint)
	_list.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_list)
	_button.text = "建立聚落"
	_button.pressed.connect(found_requested.emit)
	add_child(_button)


func refresh(g: Game) -> void:
	_hint.text = "聚落上限：%d；已建立：%d。点击「建立聚落」后，再点击地图上的合法地块。" % [
		Rules.settlement_limit(g), g.settlements.size()]
	var lines: Array[String] = []
	for s in g.settlements:
		lines.append("%s  (%d, %d)" % [s["id"], int(s["x"]), int(s["y"])])
	_list.text = "\n".join(lines)
	_button.disabled = g.settlements.size() >= Rules.settlement_limit(g)
```

- [ ] **步骤 5：运行测试，确认通过（绿）**

```bash
bash scripts/test.sh; echo "exit=$?"
```

预期最后两行：`RESULT passed=100 failed=0` / `ALL TESTS PASSED`，`exit=0`。输出中不得出现 `SCRIPT ERROR` 或 `ERROR:`。

- [ ] **步骤 6：额外验证**

```bash
bash scripts/test.sh test_ui_panels | tail -3   # 预期：RESULT passed=12 failed=0 / ALL TESTS PASSED
bash scripts/smoke.sh | tail -1   # 预期：SMOKE PASSED
```

- [ ] **步骤 7：提交并合并**

```bash
git add -A
git status --short   # 核对：只有本任务的文件及其 .uid
git commit -m "<type>(<scope>): <描述>"
git switch main
git merge --no-ff task/T09-ui-bronze -m "merge: T09 UI 多聚落/道路/伟人"
bash scripts/test.sh | tail -2
```

## 完成标准

- [ ] `bash scripts/test.sh` 输出 `RESULT passed=100 failed=0` 与 `ALL TESTS PASSED`
- [ ] 本任务列出的验证命令输出与预期一致
- [ ] `git status` 干净，已合并，README 状态已更新
- [ ] 按 AGENTS.md §8 报告

## 常见错误

- 不要新建 `.tscn`/`.tres`；`SettlementsPanel` 用代码构建。
- 测试中要 `free()` 新建的面板，避免 Godot 退出时泄漏报 `ERROR:`。
- `TopBar._next_goal` 先提示研究，再提示建立聚落，最后提示建造。
