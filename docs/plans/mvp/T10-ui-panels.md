# T10 UI 面板（顶栏/人口/建造/科技）

> 开始前先读 `AGENTS.md`。依赖：T09。分支：`task/T10-ui-panels`。
> 本文件中的代码已于 2026-12-12 在 Godot 4.7.2 / M1 Max 上按任务顺序逐个验证（先红后绿）。**原样抄写，不要改进。**

**目标：** 实现四个 UI 面板：顶栏（年份/资源/速度/存读档）、人口（职业 ± 分配）、建造（建筑选择）、科技（研究列表与进度）。

**为什么：** 面板是普通 Control，可在无头测试中创建并调用 `refresh()`，从而用测试抓住脚本错误与显示错误。控件只在 `setup()/_init()` 中创建一次（ADR-0002 第 3 条）。

**文件：**
- 新建：`src/ui/top_bar.gd`
- 新建：`src/ui/jobs_panel.gd`
- 新建：`src/ui/build_panel.gd`
- 新建：`src/ui/tech_panel.gd`
- 测试：`tests/unit/test_ui_panels.gd`

## 步骤

- [ ] **步骤 1：确认基线并建分支**

```bash
git status --short          # 预期：无输出
git switch main
bash scripts/test.sh | tail -1   # 预期：ALL TESTS PASSED
git switch -c task/T10-ui-panels
```

- [ ] **步骤 2：写测试 `tests/unit/test_ui_panels.gd`**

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
```


- [ ] **步骤 3：运行测试，确认失败（红）**

```bash
bash scripts/test.sh; echo "exit=$?"
```
预期：输出中含有

```
SCRIPT ERROR: Parse Error: Identifier "TopBar" not declared in the current scope.
```
最后一行为 `TESTS FAILED: ...`，`exit=1`。这证明测试确实在检查尚不存在的代码。若失败信息不同，先查明原因再继续。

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
var _speed_buttons: Array[Button] = []


func _init() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	add_child(row)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.add_theme_font_size_override("font_size", 16)
	row.add_child(_status)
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
	for i in SPEEDS.size():
		_speed_buttons[i].button_pressed = SPEEDS[i] == speed
```


- [ ] **步骤 5：写实现 `src/ui/jobs_panel.gd`**

文件 `src/ui/jobs_panel.gd`（完整内容，原样写入）：

```gdscript
class_name JobsPanel
extends VBoxContainer
## One row per job: name, workers/capacity, [-] [+]. Rows for locked jobs are hidden.

signal job_delta(job_id: String, delta: int)

var _idle := Label.new()
var _rows: Dictionary = {}  # job id -> {"row": HBoxContainer, "label": Label}


func setup(data: GameData) -> void:
	add_child(_idle)
	for job_id in data.jobs:
		var row := HBoxContainer.new()
		var label := Label.new()
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		for delta in [-1, 1]:
			var b := Button.new()
			b.text = "-" if delta < 0 else "+"
			b.custom_minimum_size = Vector2(32, 0)
			b.pressed.connect(job_delta.emit.bind(job_id, delta))
			row.add_child(b)
		add_child(row)
		_rows[job_id] = {"row": row, "label": label}


func refresh(g: Game) -> void:
	_idle.text = "空闲族人：%d" % g.idle_workers()
	var available := Rules.available_jobs(g)
	for job_id in _rows:
		var row: HBoxContainer = _rows[job_id]["row"]
		row.visible = available.has(job_id)
		if not row.visible:
			continue
		var cap := Rules.job_capacity(g, job_id)
		var cap_text := "∞" if cap >= Rules.UNLIMITED else str(cap)
		var job: Dictionary = g.data.jobs[job_id]
		var label: Label = _rows[job_id]["label"]
		label.text = "%s  %d / %s" % [job["name"], int(g.jobs.get(job_id, 0)), cap_text]
		label.tooltip_text = "产出：%s ×%.2f；上限由领地地形或建筑决定" % [str(job["produces"]), Rules.job_multiplier(g, job_id)]
```


- [ ] **步骤 6：写实现 `src/ui/build_panel.gd`**

文件 `src/ui/build_panel.gd`（完整内容，原样写入）：

```gdscript
class_name BuildPanel
extends VBoxContainer
## One toggle button per building. Selecting one puts Main into build mode;
## the next map click places it. Locked buildings are hidden.

signal building_selected(building_id: String)  # "" = cancel build mode

var _hint := Label.new()
var _buttons: Dictionary = {}  # building id -> Button


func setup(data: GameData) -> void:
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_hint)
	for b_id in data.buildings:
		var b := Button.new()
		b.toggle_mode = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(_on_pressed.bind(b_id))
		add_child(b)
		_buttons[b_id] = b


func refresh(g: Game, selected: String) -> void:
	var available := Rules.available_buildings(g)
	_hint.text = "选择建筑后点击领地内的地块建造。" if not available.is_empty() else "尚无可建造的建筑，先研究科技。"
	for b_id in _buttons:
		var btn: Button = _buttons[b_id]
		btn.visible = available.has(b_id)
		var b: Dictionary = g.data.buildings[b_id]
		var cost := []
		for res in b.get("cost", {}):
			cost.append("%s%d" % [{"food": "食", "wood": "木", "stone": "石"}.get(res, res), int(b["cost"][res])])
		btn.text = "%s（%s）" % [b["name"], " ".join(cost)]
		btn.button_pressed = b_id == selected


func _on_pressed(b_id: String) -> void:
	building_selected.emit(b_id if _buttons[b_id].button_pressed else "")
```


- [ ] **步骤 7：写实现 `src/ui/tech_panel.gd`**

文件 `src/ui/tech_panel.gd`（完整内容，原样写入）：

```gdscript
class_name TechPanel
extends VBoxContainer
## Current research + one button per tech (era order). Unlocked techs show ✓,
## researchable techs are clickable, locked ones are disabled and list prerequisites.

signal research_selected(tech_id: String)

var _current := Label.new()
var _bar := ProgressBar.new()
var _buttons: Dictionary = {}  # tech id -> Button


func setup(data: GameData) -> void:
	_current.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_current)
	add_child(_bar)
	for t_id in data.tech_order:
		var b := Button.new()
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(research_selected.emit.bind(t_id))
		add_child(b)
		_buttons[t_id] = b


func refresh(g: Game) -> void:
	var researchable := Rules.researchable_techs(g)
	if g.current_research == "":
		_current.text = "当前未研究任何科技，请选择一项。"
		_bar.value = 0
	else:
		var t: Dictionary = g.data.techs[g.current_research]
		_current.text = "正在研究：%s" % t["name"]
		_bar.max_value = float(t["cost"])
		_bar.value = float(g.research_progress.get(g.current_research, 0.0))
	for t_id in _buttons:
		var t: Dictionary = g.data.techs[t_id]
		var btn: Button = _buttons[t_id]
		var progress := int(g.research_progress.get(t_id, 0.0))
		var insp: Dictionary = t.get("inspiration", {})
		var tip: String = t.get("desc", "")
		if not insp.is_empty():
			tip += "\n灵感：%s（%s）" % [insp["hint"], "已触发" if g.inspired.has(t_id) else "未触发"]
		btn.tooltip_text = tip
		if g.has_tech(t_id):
			btn.text = "✓ %s" % t["name"]
			btn.disabled = true
		elif researchable.has(t_id):
			btn.text = "%s  %d/%d" % [t["name"], progress, int(t["cost"])]
			btn.disabled = false
		else:
			var names := []
			for r in t.get("requires", []):
				names.append(g.data.techs[r]["name"])
			btn.text = "🔒 %s（需要：%s）" % [t["name"], "、".join(names)]
			btn.disabled = true
```


- [ ] **步骤 8：运行测试，确认通过（绿）**

```bash
bash scripts/test.sh; echo "exit=$?"
```
预期最后两行：

```
RESULT passed=51 failed=0
ALL TESTS PASSED
```
`exit=0`。输出中**不得**出现任何 `SCRIPT ERROR` 或 `ERROR:` 行。

- [ ] **步骤 9：提交并合并**

```bash
git add -A
git status --short   # 核对：只应出现本任务的文件 src/ui/top_bar.gd src/ui/jobs_panel.gd src/ui/build_panel.gd src/ui/tech_panel.gd tests/unit/test_ui_panels.gd 及其 .uid（A 开头）
git commit -m "feat(ui): add top bar, jobs, build and tech panels"
git switch main
git merge --no-ff task/T10-ui-panels -m "merge: T10 ui-panels"
bash scripts/test.sh | tail -2
```
预期：合并后最后一行仍为 `ALL TESTS PASSED`。然后按 AGENTS.md §3 第 8 步更新 `docs/plans/mvp/README.md` 的任务状态并单独提交。

## 完成标准

- [ ] `bash scripts/test.sh` 输出 `RESULT passed=51 failed=0` 与 `ALL TESTS PASSED`
- [ ] `git status` 干净，任务已合并到 main，README 状态已更新
- [ ] 按 AGENTS.md §8 输出报告，贴出真实命令输出

## 常见错误

- 不要在 `refresh()` 里 `queue_free()` 再重建按钮。
- 测试直接访问 `_status`、`_rows`、`_buttons` 等"私有"字段，这是有意的，不要重命名。

- 任何问题先看第一个 `SCRIPT ERROR` 的文件与行号；再与本文件代码逐行比对（Tab 缩进、漏行、拼写）。
- 同一问题 3 次未解决 → 按 AGENTS.md §7 写 `docs/blocked/T10.md` 并停止。
