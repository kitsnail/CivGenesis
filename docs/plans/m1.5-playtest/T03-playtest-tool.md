# T03 自动试玩工具与报告

> 开始前先读 `AGENTS.md`。依赖：T01, T02。分支：`task/T03-playtest-tool`。
> 本文件代码已在 Godot 4.7.2 / M1 Max 的 `/tmp` 原型中按顺序验证（先红后绿）。**原样抄写，不要改进。**

**目标：** 实现无头入口 `tools/playtest.gd`：四种策略、逐局记录、不变量检查、Markdown 指标报告。

**为什么：** 对应 SPEC §4.1/§4.3/§4.4 与 AUTONOMOUS §5：Agent 看不到屏幕，试玩必须由程序完成；报告要逐条对照 §6 阈值。

**文件：**
- 新建：`tools/playtest.gd`
- 测试：`tests/unit/test_playtest.gd`

## 步骤

- [ ] **步骤 1：确认基线并建分支**

```bash
git status --short          # 预期：无输出
git switch main
bash scripts/test.sh | tail -1   # 预期：ALL TESTS PASSED
git switch -c task/T03-playtest-tool
```

- [ ] **步骤 2：写测试 `tests/unit/test_playtest.gd`**

文件 `tests/unit/test_playtest.gd`（完整内容，原样写入）：

```gdscript
extends TestCase

func _tool() -> GDScript:
	return load("res://tools/playtest.gd")


func test_parse_seeds_range_and_list() -> void:
	var tool := _tool()
	assert_eq(tool.call("parse_seeds", "1-3"), [1, 2, 3] as Array[int])
	assert_eq(tool.call("parse_seeds", "2,5,7"), [2, 5, 7] as Array[int])


func test_report_contains_threshold_table() -> void:
	var tool := _tool()
	var data := GameData.load_from_dir("res://data")
	var records: Array = []
	for seed in [1, 2]:
		records.append(tool.call("run_seed", data, seed, "balanced"))
	var strategies: Array[String] = ["balanced"]
	var report: String = tool.call("build_report", records, strategies)
	assert_true(report.contains("Q1"))
	assert_true(report.contains("Q3"))
	assert_true(report.contains("不变量违例明细"))
```

- [ ] **步骤 3：运行测试，确认失败（红）**

```bash
bash scripts/test.sh; echo "exit=$?"
```

预期：输出中含有

```
ERROR: Attempt to open script 'res://tools/playtest.gd' resulted in error 'File not found'.
SCRIPT ERROR: Cannot call method 'call' on a null value.
RESULT passed=0 failed=2
```

最后一行为 `TESTS FAILED: ...`，`exit=1`。

- [ ] **步骤 4：写实现 `tools/playtest.gd`**

文件 `tools/playtest.gd`（完整内容，原样写入）：

```gdscript
extends SceneTree
## Headless auto-playtest: runs four bot strategies on seeds and writes a Markdown report.
## Usage:
##   godot --headless --path . --script res://tools/playtest.gd -- --seeds=1-10 --out=docs/playtests/m1.5-1.md
## Exit code 0 when no invariant violations, 1 otherwise (the report is still written).

const MAX_TICKS := 1500
const SECONDS_PER_TICK := 1.5
const STRATEGIES := ["balanced", "expand", "hoard", "random"]


static func parse_seeds(arg: String) -> Array[int]:
	var out: Array[int] = []
	if arg == "":
		for i in range(1, 11):
			out.append(i)
		return out
	if arg.contains("-"):
		var parts := arg.split("-")
		var a := int(parts[0])
		var b := int(parts[1])
		for i in range(a, b + 1):
			out.append(i)
	else:
		for p in arg.split(","):
			out.append(int(p))
	return out


static func _make_bot(strategy: String, seed: int):
	match strategy:
		"balanced":
			return BalancedBot.new()
		"expand":
			return ExpandBot.new()
		"hoard":
			return HoardBot.new()
		"random":
			return RandomBot.new(seed)
	return null


static func _signature(g: Game) -> String:
	return "%s|%s|%s" % [str(g.jobs), str(g.buildings), g.current_research]


static func _check_invariants(g: Game, rec: Dictionary, prev_year: int) -> void:
	if g.population < 2:
		rec["violations"].append("tick %d: population %d < 2" % [g.tick_count, g.population])
	if g.workers_assigned() > g.population:
		rec["violations"].append("tick %d: workers %d > population %d" % [g.tick_count, g.workers_assigned(), g.population])
	for res in g.resources:
		var cap := Rules.storage(g, res)
		if float(g.resources[res]) < 0.0 or float(g.resources[res]) > cap:
			rec["violations"].append("tick %d: %s %.1f outside [0, %.1f]" % [g.tick_count, res, float(g.resources[res]), cap])
	if g.year <= prev_year:
		rec["violations"].append("tick %d: year %d not increasing from %d" % [g.tick_count, g.year, prev_year])
	var seen := {}
	for t in g.techs:
		if seen.has(t):
			rec["violations"].append("tick %d: duplicate tech %s" % [g.tick_count, t])
		seen[t] = true


static func run_seed(data: GameData, seed: int, strategy: String) -> Dictionary:
	var g := Game.new_game(data, seed)
	var bot = _make_bot(strategy, seed)
	var rec := {
		"seed": seed, "strategy": strategy, "ticks": 0, "victory": false,
		"era_ticks": {}, "unlock_ticks": {}, "first_unlock": {},
		"famine_count": 0, "deaths": 0, "idle_turns": 0,
		"final_population": g.population, "violations": [],
		"inspired_count": 0, "inspiration_defined": 0,
	}
	for t in data.tech_order:
		if not data.techs[t].get("inspiration", {}).is_empty():
			rec["inspiration_defined"] = int(rec["inspiration_defined"]) + 1
	var prev_year := g.year
	var prev_tech_count := g.techs.size()
	while not g.victory and g.tick_count < MAX_TICKS:
		var sig_before := _signature(g)
		bot.play_turn(g)
		var acted := _signature(g) != sig_before
		var era := g.era
		rec["era_ticks"][era] = int(rec["era_ticks"].get(era, 0)) + 1
		var log_before := g.log_lines.size()
		Simulation.tick(g)
		var new_techs := g.techs.size() - prev_tech_count
		for i in range(prev_tech_count, g.techs.size()):
			var tech_id: String = g.techs[i]
			rec["unlock_ticks"][tech_id] = g.tick_count
			var fx: Dictionary = data.techs[tech_id].get("effects", {})
			for b in fx.get("unlock_buildings", []):
				if not rec["first_unlock"].has(b):
					rec["first_unlock"][b] = g.tick_count
			for j in fx.get("unlock_jobs", []):
				if not rec["first_unlock"].has(j):
					rec["first_unlock"][j] = g.tick_count
		prev_tech_count = g.techs.size()
		for i in range(log_before, g.log_lines.size()):
			var line: String = g.log_lines[i]
			if line.contains("饥荒"):
				rec["famine_count"] = int(rec["famine_count"]) + 1
				var tail := line.split("！")
				if tail.size() > 1:
					rec["deaths"] = int(rec["deaths"]) + int(tail[1].split(" ")[0])
		if new_techs == 0 and not acted:
			rec["idle_turns"] = int(rec["idle_turns"]) + 1
		_check_invariants(g, rec, prev_year)
		prev_year = g.year
	rec["ticks"] = g.tick_count
	rec["victory"] = g.victory
	rec["final_population"] = g.population
	rec["inspired_count"] = g.inspired.size()
	return rec


static func _records_for(records: Array, strategy: String) -> Array:
	return records.filter(func(r): return r["strategy"] == strategy)


static func _seeds_of(records: Array) -> Array[int]:
	var out: Array[int] = []
	for r in records:
		if not out.has(int(r["seed"])):
			out.append(int(r["seed"]))
	return out


static func build_report(records: Array, strategies: Array[String]) -> String:
	var lines: Array[String] = []
	lines.append("# M1.5 自动试玩报告")
	lines.append("")
	lines.append("种子：%s；策略：%s；每局最多 %d 回合。" % [str(_seeds_of(records)), ", ".join(strategies), MAX_TICKS])
	lines.append("")
	lines.append("## 每策略汇总")
	lines.append("| 策略 | 种子 | 回合 | 胜利 | 饥荒 | 死亡 | 空闲回合 | 最终人口 | 违例 |")
	lines.append("|---|---|---|---|---|---|---|---|---|")
	for r in records:
		lines.append("| %s | %d | %d | %s | %d | %d | %d | %d | %d |" % [
			r["strategy"], int(r["seed"]), int(r["ticks"]), "是" if r["victory"] else "否",
			int(r["famine_count"]), int(r["deaths"]), int(r["idle_turns"]),
			int(r["final_population"]), r["violations"].size(),
		])

	var bal := _records_for(records, "balanced")
	var wins := 0
	for r in bal:
		if r["victory"]:
			wins += 1
	var q1 := float(wins) / float(bal.size())

	var rand := _records_for(records, "random")
	var q2 := 0
	for r in rand:
		q2 += r["violations"].size()

	var q3 := 0
	for r in bal:
		var ticks: Array[int] = []
		for t in r["unlock_ticks"]:
			ticks.append(int(r["unlock_ticks"][t]))
		ticks.sort()
		for i in range(1, ticks.size()):
			q3 = maxi(q3, ticks[i] - ticks[i - 1])

	var q4 := 0.0
	for r in bal:
		var total := int(r["ticks"])
		for era in r["era_ticks"]:
			q4 = maxf(q4, float(r["era_ticks"][era]) / float(total))

	var q5_bal := 0
	for r in bal:
		q5_bal = maxi(q5_bal, int(r["famine_count"]))
	var exp := _records_for(records, "expand")
	var exp_famine := 0
	for r in exp:
		if int(r["famine_count"]) > 0:
			exp_famine += 1
	var q5_exp := float(exp_famine) / float(exp.size())

	var q6 := 1.0
	for s in _seeds_of(records):
		var bal_ticks := 0
		var fastest := INF
		for r in records:
			if int(r["seed"]) == s:
				if r["strategy"] == "balanced":
					bal_ticks = int(r["ticks"])
				fastest = minf(fastest, float(r["ticks"]))
		if bal_ticks > 0:
			q6 = minf(q6, fastest / float(bal_ticks))

	var q7 := 0
	for s in strategies:
		var any := false
		for r in records:
			if r["strategy"] == s and r["victory"]:
				any = true
		if any:
			q7 += 1

	var inspired := 0
	var defined := 0
	for r in bal:
		inspired += int(r["inspired_count"])
		defined += int(r["inspiration_defined"])
	var q8 := float(inspired) / float(defined)

	var min_ticks := INF
	var max_ticks := 0
	for r in bal:
		min_ticks = minf(min_ticks, float(r["ticks"]))
		max_ticks = maxi(max_ticks, int(r["ticks"]))
	var q9_min := min_ticks * SECONDS_PER_TICK * 2.0 / 60.0
	var q9_max := float(max_ticks) * SECONDS_PER_TICK * 2.0 / 60.0

	lines.append("")
	lines.append("## 阈值对照（AUTONOMOUS §6）")
	lines.append("| 编号 | 指标 | 实测 | 阈值 | 达标 |")
	lines.append("|---|---|---|---|---|")
	lines.append("| Q1 | balanced 胜率 | %.0f%% | 100%% | %s |" % [q1 * 100.0, "✅" if q1 >= 1.0 else "❌"])
	lines.append("| Q2 | random 崩溃/不变量违例 | %d | 0 | %s |" % [q2, "✅" if q2 == 0 else "❌"])
	lines.append("| Q3 | 相邻科技解锁最大回合数 | %d | ≤25 | %s |" % [q3, "✅" if q3 <= 25 else "❌"])
	lines.append("| Q4 | 任一时代占总回合比例 | %.2f | ≤0.80 | %s |" % [q4, "✅" if q4 <= 0.80 else "❌"])
	lines.append("| Q5 | 饥荒：balanced 每局；expand 种子比例 | balanced %d；expand %.0f%% | balanced ≤3；expand ≥50%% | %s |" % [
		q5_bal, q5_exp * 100.0, "✅" if q5_bal <= 3 and q5_exp >= 0.5 else "❌"])
	lines.append("| Q6 | 最快策略回合数 ÷ balanced | %.2f | ≥0.6 | %s |" % [q6, "✅" if q6 >= 0.6 else "❌"])
	lines.append("| Q7 | 至少 2 种策略通关 | %d 种 | ≥2 | %s |" % [q7, "✅" if q7 >= 2 else "❌"])
	lines.append("| Q8 | 灵感触发科技数 ÷ 有灵感定义科技数 | %.2f | ≥0.60 | %s |" % [q8, "✅" if q8 >= 0.60 else "❌"])
	lines.append("| Q9 | 人类预计时长 | %.1f–%.1f 分钟 | 10–20 分钟 | %s |" % [
		q9_min, q9_max, "✅" if q9_min >= 10.0 and q9_max <= 20.0 else "❌"])

	lines.append("")
	lines.append("## 不变量违例明细")
	var any_violation := false
	for r in records:
		for v in r["violations"]:
			any_violation = true
			lines.append("- %s seed %d: %s" % [r["strategy"], int(r["seed"]), v])
	if not any_violation:
		lines.append("无。")
	return "\n".join(lines) + "\n"


func _initialize() -> void:
	var seeds_arg := "1-10"
	var out := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seeds="):
			seeds_arg = arg.get_slice("=", 1)
		elif arg.begins_with("--out="):
			out = arg.get_slice("=", 1)
	if out == "":
		print("ERROR: --out=<path> is required")
		quit(1)
		return
	var data := GameData.load_from_dir("res://data")
	if not data.errors.is_empty():
		print("ERROR: invalid data: %s" % str(data.errors))
		quit(1)
		return
	var seeds := parse_seeds(seeds_arg)
	var records: Array = []
	for s in STRATEGIES:
		for seed in seeds:
			records.append(run_seed(data, seed, s))
	var report := build_report(records, STRATEGIES)
	var dir := out.get_base_dir()
	if dir != "":
		DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(out, FileAccess.WRITE)
	if f == null:
		print("ERROR: cannot write %s" % out)
		quit(1)
		return
	f.store_string(report)
	f.close()
	var violations := 0
	for r in records:
		violations += r["violations"].size()
	print("playtest wrote %s (%d records, %d violations)" % [out, records.size(), violations])
	quit(1 if violations > 0 else 0)
```

- [ ] **步骤 5：运行测试，确认通过（绿）**

```bash
bash scripts/test.sh; echo "exit=$?"
```

预期最后两行：

```
RESULT passed=58 failed=0
ALL TESTS PASSED
```

`exit=0`。输出中**不得**出现任何 `SCRIPT ERROR` 或 `ERROR:` 行。

- [ ] **步骤 6：额外验证（工具真实运行）**

```bash
godot --headless --path . --script res://tools/playtest.gd -- --seeds=1-2 --out=/tmp/m1.5-smoke.md
echo "exit=$?"
```

预期：打印 `playtest wrote /tmp/m1.5-smoke.md (8 records, 0 violations)`，`exit=0`；报告含 Q1–Q9 表。

- [ ] **步骤 7：提交并合并**

```bash
git add -A
git status --short   # 核对：只应出现 tools/playtest.gd、tests/unit/test_playtest.gd 及其 .uid
git commit -m "feat(tools): add headless auto-playtest report"
git switch main
git merge --no-ff task/T03-playtest-tool -m "merge: T03 playtest tool"
bash scripts/test.sh | tail -2
```

预期：合并后最后一行仍为 `ALL TESTS PASSED`。然后更新 README 状态并单独提交。

## 完成标准

- [ ] `bash scripts/test.sh` 输出 `RESULT passed=58 failed=0` 与 `ALL TESTS PASSED`
- [ ] 工具在种子 1–2 上运行并写出 Markdown 报告，无违例时退出码 0
- [ ] `git status` 干净，任务已合并到 main，README 状态已更新
- [ ] 按 AGENTS.md §8 输出报告，贴出真实命令输出

## 常见错误

- `--out` 必填；缺少时工具打印 `ERROR: --out=<path> is required` 并退出 1。
- `DirAccess.make_dir_recursive_absolute` 在相对路径下可能失败；运行命令时从仓库根目录执行，`--out=docs/playtests/...` 的父目录已存在或由工具创建。
- 报告中的 `%` 需要写成 `%%` 才能输出字面百分号。
- `records.filter(func(r): ...)` 返回普通 `Array`，不要赋给 `Array[Dictionary]`。
- 新建 `.gd` 后 Godot 会生成同名 `.uid`，提交时一并 `git add`。
