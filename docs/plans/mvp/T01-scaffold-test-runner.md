# T01 项目骨架与测试运行器

> 开始前先读 `AGENTS.md`。依赖：无（第一个任务）。分支：`task/T01-scaffold-test-runner`。
> 本文件中的代码已于 2026-12-12 在 Godot 4.7.2 / M1 Max 上按任务顺序逐个验证（先红后绿）。**原样抄写，不要改进。**

**目标：** 建立 Godot 项目骨架和一个极简、可靠的测试框架。之后所有任务都靠它判断对错。

**为什么：** Godot 没有内置单元测试；第三方框架被禁止（AGENTS.md §5.7）。本框架约 80 行，并用 `scripts/test.sh` 补上了 Godot 最大的坑：运行时错误不会让测试失败。

**文件：**
- 新建：`project.godot`
- 新建：`.gitignore`
- 新建：`tests/test_case.gd`
- 新建：`tests/run_tests.gd`
- 新建：`scripts/test.sh`
- 测试：`tests/unit/test_test_case.gd`

## 步骤

- [ ] **步骤 1：确认基线并建分支**

```bash
git status --short          # 预期：无输出
git switch main
git switch -c task/T01-scaffold-test-runner
```

- [ ] **步骤 2：写 `project.godot`**

文件 `project.godot`（完整内容，原样写入）：

```ini
config_version=5

[application]
config/name="CivGenesis"
run/main_scene="res://src/ui/main.tscn"
config/features=PackedStringArray("4.7")

[display]

window/size/viewport_width=1440
window/size/viewport_height=900
window/stretch/aspect="expand"

[rendering]

environment/defaults/default_clear_color=Color(0.07, 0.11, 0.18, 1)
```


- [ ] **步骤 3：写 `.gitignore`**

文件 `.gitignore`（完整内容，原样写入）：

```gitignore
# Godot
.godot/
*.import
export/
build/
# OS
.DS_Store
```


- [ ] **步骤 4：写 `tests/test_case.gd`**

文件 `tests/test_case.gd`（完整内容，原样写入）：

```gdscript
class_name TestCase
extends RefCounted

var failures: Array[String] = []
var assertions: int = 0

func assert_true(cond: bool, msg: String = "") -> void:
	assertions += 1
	if not cond:
		failures.append("expected true. " + msg)

func assert_eq(actual, expected, msg: String = "") -> void:
	assertions += 1
	if typeof(actual) != typeof(expected) or actual != expected:
		failures.append("expected <%s> got <%s>. %s" % [str(expected), str(actual), msg])

var finished: bool = false

func run_test(test_name: String) -> void:
	call(test_name)
	finished = true
```


- [ ] **步骤 5：写 `tests/run_tests.gd`**

文件 `tests/run_tests.gd`（完整内容，原样写入）：

```gdscript
extends SceneTree

func _initialize() -> void:
	var filter := ""
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		filter = args[0]
	var passed := 0
	var failed := 0
	for path in _find_tests("res://tests/unit"):
		var script = load(path)
		if script == null or not script.can_instantiate():
			print("FAIL ", path, " -> script failed to load")
			failed += 1
			continue
		for m in script.get_script_method_list():
			var test_name: String = m["name"]
			if not test_name.begins_with("test_"):
				continue
			var full := "%s::%s" % [path, test_name]
			if filter != "" and not full.contains(filter):
				continue
			var inst = script.new()
			inst.run_test(test_name)
			if inst.failures.is_empty() and inst.assertions > 0:
				passed += 1
				print("PASS ", full)
			else:
				failed += 1
				if inst.assertions == 0:
					print("FAIL ", full, " -> no assertions ran")
				for f in inst.failures:
					print("FAIL ", full, " -> ", f)
	if passed + failed == 0:
		print("FAIL no tests matched filter <%s>" % filter)
		failed = 1
	print("RESULT passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)

func _find_tests(dir_path: String) -> Array[String]:
	var out: Array[String] = []
	for f in DirAccess.get_files_at(dir_path):
		if f.begins_with("test_") and f.ends_with(".gd"):
			out.append(dir_path + "/" + f)
	out.sort()
	return out
```


- [ ] **步骤 6：写 `scripts/test.sh`**

文件 `scripts/test.sh`（完整内容，原样写入）：

```bash
#!/usr/bin/env bash
# Run all unit tests headless. Usage: scripts/test.sh [name-filter]
# Fails if any test fails OR Godot printed any SCRIPT ERROR / ERROR line
# (Godot does not abort a test on runtime errors, so we must grep for them).
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
LOG="$(mktemp -t civg-test)"
trap '/bin/rm -f "$LOG"' EXIT
# Re-import so new class_name scripts are registered.
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
set +e
"$GODOT" --headless --path . --script res://tests/run_tests.gd -- "${1:-}" 2>&1 | tee "$LOG"
status=${PIPESTATUS[0]}
set -e
if grep -qE '^(SCRIPT ERROR|ERROR):' "$LOG"; then
  echo "TESTS FAILED: Godot reported errors (see SCRIPT ERROR / ERROR lines above)"
  exit 1
fi
if [ "$status" -ne 0 ]; then
  echo "TESTS FAILED: exit code $status"
  exit "$status"
fi
echo "ALL TESTS PASSED"
```


- [ ] **额外验证 A：空测试目录必须失败。** 在写 `tests/unit/test_test_case.gd` **之前**，先跑一次：

```bash
mkdir -p tests/unit
bash scripts/test.sh; echo "exit=$?"
```
预期：输出含 `FAIL no tests matched filter <>`，`exit=1`。

- [ ] **步骤 7：写自检测试 `tests/unit/test_test_case.gd`**

文件 `tests/unit/test_test_case.gd`（完整内容，原样写入）：

```gdscript
extends TestCase
## Self-test of the tiny test framework: assertions must record failures correctly.


func test_assert_eq_records_mismatch_and_type_difference() -> void:
	var t := TestCase.new()
	t.assert_eq(1, 2)
	t.assert_eq(1, 1.0)  # same value, different type (int vs float) => failure
	t.assert_eq("a", "a")
	assert_eq(t.assertions, 3)
	assert_eq(t.failures.size(), 2)


func test_assert_true_records_failure_with_message() -> void:
	var t := TestCase.new()
	t.assert_true(false, "boom")
	t.assert_true(true)
	assert_eq(t.failures.size(), 1)
	assert_true(t.failures[0].contains("boom"))
```


- [ ] **步骤 8：运行测试，确认通过（绿）**

```bash
bash scripts/test.sh; echo "exit=$?"
```
预期最后两行：

```
RESULT passed=2 failed=0
ALL TESTS PASSED
```
`exit=0`。输出中**不得**出现任何 `SCRIPT ERROR` 或 `ERROR:` 行。

- [ ] **额外验证 B：运行时错误必须让测试失败。** 写完自检测试并通过后，临时创建一个会出运行时错误的测试：

```bash
printf 'extends TestCase\nfunc test_x() -> void:\n\tassert_eq(1, 1)\n\tvar d := {}\n\tprint(d["missing"])\n' > tests/unit/test_tmp_err.gd
bash scripts/test.sh; echo "exit=$?"
/bin/rm tests/unit/test_tmp_err.gd tests/unit/test_tmp_err.gd.uid 2>/dev/null; true
```
预期：输出中能看到 `PASS ...test_tmp_err.gd::test_x`（这就是 Godot 的坑），但最后一行是 `TESTS FAILED: Godot reported errors ...`，`exit=1`。

- [ ] **额外验证 C：断言失败必须让测试失败。**

```bash
printf 'extends TestCase\nfunc test_x() -> void:\n\tassert_eq(1 + 1, 3)\n' > tests/unit/test_tmp_fail.gd
bash scripts/test.sh; echo "exit=$?"
/bin/rm tests/unit/test_tmp_fail.gd tests/unit/test_tmp_fail.gd.uid 2>/dev/null; true
```
预期：`FAIL res://tests/unit/test_tmp_fail.gd::test_x -> expected <3> got <2>.`，`exit=1`。

完成后确认 `ls tests/unit` 只剩 `test_test_case.gd`（和它的 `.uid`）。

- [ ] **步骤 9：提交并合并**

```bash
git add -A
git status --short   # 核对：只应出现本任务的文件 project.godot .gitignore tests/test_case.gd tests/run_tests.gd scripts/test.sh tests/unit/test_test_case.gd 及其 .uid（A 开头）
git commit -m "chore: add Godot project skeleton and test runner"
git switch main
git merge --no-ff task/T01-scaffold-test-runner -m "merge: T01 scaffold-test-runner"
bash scripts/test.sh | tail -2
```
预期：合并后最后一行仍为 `ALL TESTS PASSED`。然后按 AGENTS.md §3 第 8 步更新 `docs/plans/mvp/README.md` 的任务状态并单独提交。

## 完成标准

- [ ] `bash scripts/test.sh` 输出 `RESULT passed=2 failed=0` 与 `ALL TESTS PASSED`
- [ ] 上方「额外验证」各项的实际输出与预期一致
- [ ] `git status` 干净，任务已合并到 main，README 状态已更新
- [ ] 按 AGENTS.md §8 输出报告，贴出真实命令输出

## 常见错误

- `scripts/test.sh` 必须 `chmod +x`，但文档中统一用 `bash scripts/test.sh` 调用，不依赖可执行位。
- `.gitignore` 忽略 `.godot/`（导入缓存），不要提交它。
- 如果 `godot` 命令不存在：`brew install --cask godot`（需要负责人许可，先报告）。

- 任何问题先看第一个 `SCRIPT ERROR` 的文件与行号；再与本文件代码逐行比对（Tab 缩进、漏行、拼写）。
- 同一问题 3 次未解决 → 按 AGENTS.md §7 写 `docs/blocked/T01.md` 并停止。
