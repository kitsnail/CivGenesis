# T09 存档系统 SaveSystem

> 开始前先读 `AGENTS.md`。依赖：T08。分支：`task/T09-save-system`。
> 本文件中的代码已于 2026-12-12 在 Godot 4.7.2 / M1 Max 上按任务顺序逐个验证（先红后绿）。**原样抄写，不要改进。**

**目标：** 实现存档/读档：二进制格式 + `CIVG` 文件头 + 版本号；读档后未来 50 回合必须与原局逐位相同；损坏/缺失文件返回 null 而不报错。

**为什么：** 为什么不用 JSON：见 ADR-0003（实测浮点精度丢失导致读档后模拟分叉）。

**文件：**
- 新建：`src/core/save_system.gd`
- 测试：`tests/unit/test_save_system.gd`

## 步骤

- [ ] **步骤 1：确认基线并建分支**

```bash
git status --short          # 预期：无输出
git switch main
bash scripts/test.sh | tail -1   # 预期：ALL TESTS PASSED
git switch -c task/T09-save-system
```

- [ ] **步骤 2：写测试 `tests/unit/test_save_system.gd`**

文件 `tests/unit/test_save_system.gd`（完整内容，原样写入）：

```gdscript
extends TestCase

var data := GameData.load_from_dir("res://data")
const PATH := "user://test_saves/roundtrip.save"


func test_round_trip_preserves_state_and_future() -> void:
	var g := Game.new_game(data, 7)
	for i in 60:
		AutoPlayer.play_turn(g)
		Simulation.tick(g)
	assert_eq(SaveSystem.save_to_path(g, PATH), "")
	var loaded := SaveSystem.load_from_path(data, PATH)
	assert_true(loaded != null, "load returned null")
	assert_eq(loaded.to_dict(), g.to_dict())
	assert_eq(loaded.map.tiles, g.map.tiles)
	# Same future: RNG state was restored, so 50 more ticks stay identical.
	for i in 50:
		AutoPlayer.play_turn(g)
		Simulation.tick(g)
		AutoPlayer.play_turn(loaded)
		Simulation.tick(loaded)
	assert_eq(loaded.to_dict(), g.to_dict())


func test_load_missing_returns_null() -> void:
	assert_eq(SaveSystem.load_from_path(data, "user://nope/none.save"), null)


func test_corrupt_file_returns_null() -> void:
	var path := "user://test_saves/corrupt.save"
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("this is not a save file")
	f.close()
	assert_eq(SaveSystem.load_from_path(data, path), null)
```


- [ ] **步骤 3：运行测试，确认失败（红）**

```bash
bash scripts/test.sh; echo "exit=$?"
```
预期：输出中含有

```
SCRIPT ERROR: Parse Error: Identifier "SaveSystem" not declared in the current scope.
```
最后一行为 `TESTS FAILED: ...`，`exit=1`。这证明测试确实在检查尚不存在的代码。若失败信息不同，先查明原因再继续。

- [ ] **步骤 4：写实现 `src/core/save_system.gd`**

文件 `src/core/save_system.gd`（完整内容，原样写入）：

```gdscript
class_name SaveSystem
extends RefCounted
## Saves/loads a Game with Godot's binary Variant format (FileAccess.store_var).
## Why not JSON: Godot's JSON float output loses the last bits of precision, so a
## loaded game would drift from the original (verified 2026-12-12 on Godot 4.7.2).
## Default location: user://saves/<slot>.save
## (macOS: ~/Library/Application Support/Godot/app_userdata/CivGenesis/saves/).

const SAVE_DIR := "user://saves"
const FORMAT_VERSION := 1
const MAGIC := "CIVG"  # file header, checked before get_var() so junk files fail quietly


static func slot_path(slot: String) -> String:
	return "%s/%s.save" % [SAVE_DIR, slot]


## Returns "" on success or an error message.
static func save_to_path(g: Game, path: String) -> String:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return "无法写入存档：%s" % error_string(FileAccess.get_open_error())
	f.store_buffer(MAGIC.to_ascii_buffer())
	f.store_32(FORMAT_VERSION)
	f.store_var(g.to_dict())
	f.close()
	return ""


## Returns the loaded Game, or null if the file is missing or corrupt.
static func load_from_path(data: GameData, path: String) -> Game:
	if not FileAccess.file_exists(path):
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	if f.get_length() < 8 or f.get_buffer(4).get_string_from_ascii() != MAGIC or f.get_32() != FORMAT_VERSION:
		f.close()
		return null
	var d = f.get_var()  # allow_objects defaults to false: safe against code injection
	f.close()
	if typeof(d) != TYPE_DICTIONARY:
		return null
	return Game.from_dict(data, d)
```


- [ ] **步骤 5：运行测试，确认通过（绿）**

```bash
bash scripts/test.sh; echo "exit=$?"
```
预期最后两行：

```
RESULT passed=47 failed=0
ALL TESTS PASSED
```
`exit=0`。输出中**不得**出现任何 `SCRIPT ERROR` 或 `ERROR:` 行。

- [ ] **步骤 6：提交并合并**

```bash
git add -A
git status --short   # 核对：只应出现本任务的文件 src/core/save_system.gd tests/unit/test_save_system.gd 及其 .uid（A 开头）
git commit -m "feat(core): add binary SaveSystem with header check"
git switch main
git merge --no-ff task/T09-save-system -m "merge: T09 save-system"
bash scripts/test.sh | tail -2
```
预期：合并后最后一行仍为 `ALL TESTS PASSED`。然后按 AGENTS.md §3 第 8 步更新 `docs/plans/mvp/README.md` 的任务状态并单独提交。

## 完成标准

- [ ] `bash scripts/test.sh` 输出 `RESULT passed=47 failed=0` 与 `ALL TESTS PASSED`
- [ ] `git status` 干净，任务已合并到 main，README 状态已更新
- [ ] 按 AGENTS.md §8 输出报告，贴出真实命令输出

## 常见错误

- 必须先检查文件头再调用 `get_var()`：对垃圾数据直接 `get_var()` 会打印引擎 `ERROR:`，`scripts/test.sh` 会因此判失败。
- 不要把 `get_var(true)`（allow_objects）打开——那会允许存档注入代码。

- 任何问题先看第一个 `SCRIPT ERROR` 的文件与行号；再与本文件代码逐行比对（Tab 缩进、漏行、拼写）。
- 同一问题 3 次未解决 → 按 AGENTS.md §7 写 `docs/blocked/T09.md` 并停止。
