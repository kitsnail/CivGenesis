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
