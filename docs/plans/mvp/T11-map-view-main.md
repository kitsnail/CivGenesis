# T11 地图渲染、镜头与主场景

> 开始前先读 `AGENTS.md`。依赖：T10。分支：`task/T11-map-view-main`。
> 本文件中的代码已于 2026-12-12 在 Godot 4.7.2 / M1 Max 上按任务顺序逐个验证（先红后绿）。**原样抄写，不要改进。**

**目标：** 实现地图渲染（MapView）、镜头（MapCamera：拖拽/键盘平移、滚轮/触控板缩放）、主场景（Main：时钟、信号接线、日志、胜利弹窗、存读档）和冒烟脚本。完成后游戏可以完整游玩。

**为什么：** 这是唯一不能被单元测试完整覆盖的部分，由 `scripts/smoke.sh`（启动真实场景、快进 300 回合、跑 120 帧，任何错误即失败）和 T12 人工试玩共同验证。

**文件：**
- 新建：`src/ui/map_view.gd`
- 新建：`src/ui/map_camera.gd`
- 新建：`src/ui/main.tscn`
- 新建：`src/ui/main.gd`
- 新建：`scripts/smoke.sh`

## 步骤

- [ ] **步骤 1：确认基线并建分支**

```bash
git status --short          # 预期：无输出
git switch main
bash scripts/test.sh | tail -1   # 预期：ALL TESTS PASSED
git switch -c task/T11-map-view-main
```

- [ ] **步骤 2：写 `src/ui/map_view.gd`**

文件 `src/ui/map_view.gd`（完整内容，原样写入）：

```gdscript
class_name MapView
extends Node2D
## Draws the hex map, territory, buildings and the selected cell.
## Emits cell_clicked when the player left-clicks a map cell.
## Call redraw_map() after the game state changes.

signal cell_clicked(cell: Vector2i)

const HEX_SIZE := 22.0
const BUILDING_COLORS := {
	"campfire": Color(1.0, 0.55, 0.1), "hut": Color(0.85, 0.7, 0.4),
	"hunting_camp": Color(0.6, 0.35, 0.2), "granary": Color(0.95, 0.85, 0.5),
	"farm": Color(0.95, 0.9, 0.3), "pasture": Color(0.75, 0.95, 0.55),
	"brick_house": Color(0.8, 0.4, 0.3),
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
	var font := ThemeDB.fallback_font
	for b in game.buildings:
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
	var center := HexMath.corners(cell_center(game.territory_center), HEX_SIZE * 0.35)
	draw_colored_polygon(center, Color(1, 0.9, 0.3, 0.9))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var cell := HexMath.pixel_to_cell(get_global_mouse_position(), HEX_SIZE)
		if game != null and game.map.in_bounds(cell):
			selected_cell = cell
			cell_clicked.emit(cell)
			queue_redraw()
```


- [ ] **步骤 3：写 `src/ui/map_camera.gd`**

文件 `src/ui/map_camera.gd`（完整内容，原样写入）：

```gdscript
class_name MapCamera
extends Camera2D
## Pan: right/middle mouse drag, WASD or arrow keys. Zoom: mouse wheel or trackpad pinch.

const ZOOM_MIN := 0.4
const ZOOM_MAX := 2.5
const KEY_PAN_SPEED := 600.0

var _dragging := false


func _process(delta: float) -> void:
	var dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		dir.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		dir.x += 1
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		dir.y -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		dir.y += 1
	position += dir * KEY_PAN_SPEED * delta / zoom.x


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			_dragging = event.pressed
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_set_zoom(zoom.x * 1.1)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_set_zoom(zoom.x / 1.1)
	elif event is InputEventMouseMotion and _dragging:
		position -= event.relative / zoom.x
	elif event is InputEventMagnifyGesture:
		_set_zoom(zoom.x * event.factor)
	elif event is InputEventPanGesture:
		position += event.delta * 20.0 / zoom.x


func _set_zoom(z: float) -> void:
	z = clampf(z, ZOOM_MIN, ZOOM_MAX)
	zoom = Vector2(z, z)
```


- [ ] **步骤 4：写 `src/ui/main.tscn`**

文件 `src/ui/main.tscn`（完整内容，原样写入）：

```ini
[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://src/ui/main.gd" id="1"]

[node name="Main" type="Node"]
script = ExtResource("1")
```


- [ ] **步骤 5：写 `src/ui/main.gd`**

文件 `src/ui/main.gd`（完整内容，原样写入）：

```gdscript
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
	right.add_child(log_label)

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


- [ ] **步骤 6：写 `scripts/smoke.sh`**

文件 `scripts/smoke.sh`（完整内容，原样写入）：

```bash
#!/usr/bin/env bash
# Boot the real game scene headless, fast-forward 300 ticks with AutoPlayer, run 120 frames.
# Fails on any Godot error or if the startup line is missing.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
LOG="$(mktemp -t civg-smoke)"
trap '/bin/rm -f "$LOG"' EXIT
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
set +e
"$GODOT" --headless --path . --quit-after 120 -- --seed=1 --ticks=300 --autoplay --speed=4 2>&1 | tee "$LOG"
status=${PIPESTATUS[0]}
set -e
if grep -qE '^(SCRIPT ERROR|ERROR):' "$LOG"; then echo "SMOKE FAILED: Godot reported errors"; exit 1; fi
if [ "$status" -ne 0 ]; then echo "SMOKE FAILED: exit code $status"; exit 1; fi
if ! grep -q '^CivGenesis started:' "$LOG"; then echo "SMOKE FAILED: game did not start"; exit 1; fi
echo "SMOKE PASSED"
```


- [ ] **步骤 7：运行测试，确认通过（绿）**

```bash
bash scripts/test.sh; echo "exit=$?"
```
预期最后两行：

```
RESULT passed=51 failed=0
ALL TESTS PASSED
```
`exit=0`。输出中**不得**出现任何 `SCRIPT ERROR` 或 `ERROR:` 行。

- [ ] **冒烟测试：**

```bash
bash scripts/smoke.sh 2>&1 | tail -2
```
预期：
```
CivGenesis started: seed=1 tick=290 year=-7000 pop=136 techs=21
SMOKE PASSED
```
（快进在第 290 回合已胜利，之后 tick 不再推进，所以是 290 而非 300。）

- [ ] **冒烟脚本自检（必须做）：** 故意注入一个 UI 运行时错误，确认冒烟会失败，然后恢复：

```bash
cp src/ui/jobs_panel.gd /tmp/jobs_panel.bak
sed -i '' 's/_idle.text = "空闲族人：%d" % g.idle_workers()/_idle.text = "x" % [1, 2]/' src/ui/jobs_panel.gd
bash scripts/smoke.sh >/dev/null 2>&1; echo "exit=$?"
cp /tmp/jobs_panel.bak src/ui/jobs_panel.gd
git diff --stat src/ui/jobs_panel.gd
```
预期：`exit=1`；最后的 `git diff --stat` 无输出（文件已恢复）。

- [ ] **截图（可选，需要图形界面，会弹出窗口约 2 秒）：**

```bash
godot --path . -- --seed=1 --ticks=120 --speed=0 --screenshot=/tmp/civg-shot.png
```
预期：生成 `/tmp/civg-shot.png`，并打印 `CivGenesis started: seed=1 tick=120 year=-9600 pop=72 techs=7`。如果你不能查看图片，在报告中注明"截图未人工查看"。

- [ ] **步骤 8：提交并合并**

```bash
git add -A
git status --short   # 核对：只应出现本任务的文件 src/ui/map_view.gd src/ui/map_camera.gd src/ui/main.tscn src/ui/main.gd scripts/smoke.sh 及其 .uid（A 开头）
git commit -m "feat(ui): add map view, camera and main scene; game is playable"
git switch main
git merge --no-ff task/T11-map-view-main -m "merge: T11 map-view-main"
bash scripts/test.sh | tail -2
```
预期：合并后最后一行仍为 `ALL TESTS PASSED`。然后按 AGENTS.md §3 第 8 步更新 `docs/plans/mvp/README.md` 的任务状态并单独提交。

## 完成标准

- [ ] `bash scripts/test.sh` 输出 `RESULT passed=51 failed=0` 与 `ALL TESTS PASSED`
- [ ] 上方「额外验证」各项的实际输出与预期一致
- [ ] `git status` 干净，任务已合并到 main，README 状态已更新
- [ ] 按 AGENTS.md §8 输出报告，贴出真实命令输出

## 常见错误

- `main.tscn` 只有一个节点，不要往里加节点（ADR-0002）。
- 左侧 TabContainer 的标签名来自 ScrollContainer 的 `name`（"人口/建造/科技"）。
- 地图点击用 `_unhandled_input`，所以覆盖在地图上的 UI 容器必须设置 `mouse_filter = MOUSE_FILTER_IGNORE`，否则点不到地图。

- 任何问题先看第一个 `SCRIPT ERROR` 的文件与行号；再与本文件代码逐行比对（Tab 缩进、漏行、拼写）。
- 同一问题 3 次未解决 → 按 AGENTS.md §7 写 `docs/blocked/T11.md` 并停止。
