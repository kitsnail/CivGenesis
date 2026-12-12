extends SceneTree
## Headless auto-playtest: runs four bot strategies on seeds and writes a Markdown report.
## Usage:
##   godot --headless --path . --script res://tools/playtest.gd -- --seeds=1-10 --out=docs/playtests/m2-1.md
## Exit code 0 when no invariant violations, 1 otherwise (the report is still written).

const MAX_TICKS := 1500
const SECONDS_PER_TICK := 1.5
const STRATEGIES: Array[String] = ["balanced", "expand", "hoard", "random"]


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
	if g.settlements.size() < 1:
		rec["violations"].append("tick %d: settlements %d < 1" % [g.tick_count, g.settlements.size()])
	var gp_seen := {}
	for gp in g.great_people:
		if gp_seen.has(gp):
			rec["violations"].append("tick %d: duplicate great person %s" % [g.tick_count, gp])
		gp_seen[gp] = true


static func run_seed(data: GameData, seed: int, strategy: String) -> Dictionary:
	var g := Game.new_game(data, seed)
	var bot = _make_bot(strategy, seed)
	var rec := {
		"seed": seed, "strategy": strategy, "ticks": 0, "victory": false,
		"era_ticks": {}, "unlock_ticks": {}, "first_unlock": {},
		"famine_count": 0, "deaths": 0, "idle_turns": 0,
		"final_population": g.population, "violations": [],
		"inspired_count": 0, "inspiration_defined": 0,
		"settlements": 0, "road_cells": 0, "connected_pairs": 0,
		"trade_food": 0.0, "trade_wood": 0.0, "great_people": [],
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
	rec["settlements"] = g.settlements.size()
	rec["road_cells"] = Rules.road_cells(g).size()
	rec["connected_pairs"] = Rules.connected_settlement_pairs(g)
	var trade := Rules.trade_income(g)
	rec["trade_food"] = float(trade["food"])
	rec["trade_wood"] = float(trade["wood"])
	rec["great_people"] = g.great_people.duplicate()
	return rec


static func _records_for(records: Array, strategy: String) -> Array:
	return records.filter(func(r): return r["strategy"] == strategy)


static func _seeds_of(records: Array) -> Array[int]:
	var out: Array[int] = []
	for r in records:
		if not out.has(int(r["seed"])):
			out.append(int(r["seed"]))
	return out


static func build_report(records: Array, strategies: Array[String], eras_count: int) -> String:
	var lines: Array[String] = []
	lines.append("# M2 青铜时代自动试玩报告")
	lines.append("")
	lines.append("种子：%s；策略：%s；每局最多 %d 回合。" % [str(_seeds_of(records)), ", ".join(strategies), MAX_TICKS])
	lines.append("")
	lines.append("## 每策略汇总")
	lines.append("| 策略 | 种子 | 回合 | 胜利 | 饥荒 | 死亡 | 空闲回合 | 最终人口 | 聚落 | 道路 | 连通对 | 贸易食/木 | 伟人 | 违例 |")
	lines.append("|---|---|---|---|---|---|---|---|---|---|---|---|---|---|")
	for r in records:
		lines.append("| %s | %d | %d | %s | %d | %d | %d | %d | %d | %d | %d | %.1f/%.1f | %s | %d |" % [
			r["strategy"], int(r["seed"]), int(r["ticks"]), "是" if r["victory"] else "否",
			int(r["famine_count"]), int(r["deaths"]), int(r["idle_turns"]),
			int(r["final_population"]), int(r["settlements"]), int(r["road_cells"]),
			int(r["connected_pairs"]), float(r["trade_food"]), float(r["trade_wood"]),
			", ".join(r["great_people"]), r["violations"].size(),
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
	var q4_limit := minf(0.80, 2.0 / float(eras_count))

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
	lines.append("| Q4 | 任一时代占总回合比例 | %.2f | ≤%.2f | %s |" % [q4, q4_limit, "✅" if q4 <= q4_limit else "❌"])
	lines.append("| Q5 | 饥荒：balanced 每局；expand 种子比例 | balanced %d；expand %.0f%% | balanced ≤3；expand ≥50%% | %s |" % [
		q5_bal, q5_exp * 100.0, "✅" if q5_bal <= 3 and q5_exp >= 0.5 else "❌"])
	lines.append("| Q6 | 最快策略回合数 ÷ balanced | %.2f | ≥0.6 | %s |" % [q6, "✅" if q6 >= 0.6 else "❌"])
	lines.append("| Q7 | 至少 2 种策略通关 | %d 种 | ≥2 | %s |" % [q7, "✅" if q7 >= 2 else "❌"])
	lines.append("| Q8 | 灵感触发科技数 ÷ 有灵感定义科技数 | %.2f | ≥0.60 | %s |" % [q8, "✅" if q8 >= 0.60 else "❌"])
	lines.append("| Q9 | 人类预计时长 | %.1f–%.1f 分钟 | 15–30 分钟 | %s |" % [
		q9_min, q9_max, "✅" if q9_min >= 15.0 and q9_max <= 30.0 else "❌"])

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
	var report := build_report(records, STRATEGIES, data.eras.size())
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
