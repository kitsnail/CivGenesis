# T07 B4 领地边界线

> 开始前先读 `AGENTS.md`。依赖：T06。分支：`task/T07-territory-boundary`。
> 本文件代码已在 Godot 4.7.2 / M1 Max 的 `/tmp` 原型中按顺序验证（先红后绿）。**原样抄写，不要改进。**

**目标：** `MapView` 在领地填充后绘制外边界线：对每个领地格检查 6 个邻居，邻居不在领地内则画对应边，颜色 `Color(1, 1, 0.7, 0.85)`、宽度 2.0。

**为什么：** 对应 SPEC §4.8 / backlog B4：领地高亮太淡；只画外边界，不画内部共享边，全部用代码绘制。

**文件：**
- 修改：`src/ui/map_view.gd`（下面给出修改后的完整文件）
- 修改：`tests/unit/test_ui_panels.gd`（下面给出修改后的完整文件）

## 步骤

- [ ] **步骤 1：确认基线并建分支**

```bash
git status --short          # 预期：无输出
git switch main
bash scripts/test.sh | tail -1   # 预期：ALL TESTS PASSED
git switch -c task/T07-territory-boundary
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
```

- [ ] **步骤 3：运行测试，确认失败（红）**

```bash
bash scripts/test.sh; echo "exit=$?"
```

预期：输出中含有

```
SCRIPT ERROR: Parse Error: Cannot infer the type of "edges" variable because the value doesn't have a set type.
FAIL res://tests/unit/test_ui_panels.gd -> script failed to load
```

最后一行为 `TESTS FAILED: ...`，`exit=1`。

- [ ] **步骤 4：写实现 `src/ui/map_view.gd`**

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

- [ ] **步骤 5：运行测试，确认通过（绿）**

```bash
bash scripts/test.sh; echo "exit=$?"
```

预期最后两行：

```
RESULT passed=63 failed=0
ALL TESTS PASSED
```

`exit=0`。输出中**不得**出现任何 `SCRIPT ERROR` 或 `ERROR:` 行。

- [ ] **步骤 6：额外验证（冒烟）**

```bash
bash scripts/smoke.sh | tail -2
```

预期：`CivGenesis started: ...` 与 `SMOKE PASSED`，`exit=0`。

- [ ] **步骤 7：提交并合并**

```bash
git add -A
git status --short   # 核对：只应出现 src/ui/map_view.gd、tests/unit/test_ui_panels.gd
git commit -m "feat(ui): draw territory boundary lines"
git switch main
git merge --no-ff task/T07-territory-boundary -m "merge: T07 territory boundary"
bash scripts/test.sh | tail -2
```

预期：合并后最后一行仍为 `ALL TESTS PASSED`。然后更新 README 状态并单独提交。

## 完成标准

- [ ] `bash scripts/test.sh` 输出 `RESULT passed=63 failed=0` 与 `ALL TESTS PASSED`
- [ ] `territory_boundary_edges()` 返回的每条边都是一个领地格与一个领地外邻居
- [ ] `bash scripts/smoke.sh` 输出 `SMOKE PASSED`
- [ ] `git status` 干净，任务已合并到 main，README 状态已更新
- [ ] 按 AGENTS.md §8 输出报告，贴出真实命令输出

## 常见错误

- 边界边索引不能硬编码；用“边中点最接近两格中心连线中点”选择 6 条边中的一条，避免奇偶行方向差异。
- `HexMath.corners` 返回 `PackedVector2Array`，索引 `pts[i]` 有效；闭合边用 `(i + 1) % 6`。
- 只画外边界：邻居不在 `inside` 字典中才画；内部共享边会被两个格各画一次，必须排除。
- 测试中 `view.free()` 释放 `MapView`，避免泄漏。
