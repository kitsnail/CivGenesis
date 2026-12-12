# M1.5-fix1 实施计划（Q5：expand 饥荒）

> **给 Agent：** 先读 `AGENTS.md`（硬性规则）和 `docs/design/GDD.md`。然后**按顺序**一次执行一个任务文件。每个任务文件都包含完整代码、先失败后通过的测试和验证命令。步骤用 `- [ ]` 复选框跟踪。

**目标：** 只修复 Q5：`expand` 策略经历饥荒的种子比例从 0% 提升到 ≥50%，同时不破坏 Q1、Q2、Q3、Q4、Q6、Q7、Q8、Q9。阈值不改（`balanced` ≤3；`expand` ≥50%）。

**依据：** `docs/plans/m1.5-playtest-fix1/SPEC.md`、ADR-0005、`docs/playtests/m1.5-1.md`、AUTONOMOUS §4.5/§6。

**范围：** 只改 `src/core/bots/expand_bot.gd` 的一行目标值与文件头注释，并在 `tests/unit/test_bots.gd` 新增一个缺口测试；T02 只运行验证并提交第 2 轮试玩报告。不改 `data/*.json`、`Simulation`、`Rules`、`Actions`、`Game`、其他机器人、UI、存档、地图、测试运行器与平衡测试阈值。

**技术栈：** Godot 4.7.2（GDScript），macOS Apple Silicon。

**验证状态：** 2026-12-12 在 Godot 4.7.2 / Apple M1 Max 上，把 main 导出到 `/tmp/civg-plan-m1.5-fix1`，按 T01→T02 顺序应用：T01 先红（`RESULT passed=64 failed=1`）后绿（`RESULT passed=65 failed=0`）；T02 绿；冒烟通过；自动试玩在种子 1–10 上实测 Q5 `balanced 0；expand 70%`，Q1–Q9 全部达标。`verify_plan.py` 输出：

```
workdir: /var/folders/qw/ytc7brfd4b56bg3tbwbhyd1h0000gn/T/civg-verify-d80oqxse (base=main)
T01-expand-food-target.md: RED   ok  | FAIL res://tests/unit/test_bots.gd::test_expand_bot_keeps_food_gap -> expected true. 
T01-expand-food-target.md: GREEN ok  | expected passed=65, got ['65'], exit=0
T02-verify-playtest.md: GREEN ok  | expected passed=65, got ['65'], exit=0
SMOKE ok | ['CivGenesis started: seed=1 tick=260 year=-7780 pop=131 techs=21', 'SMOKE PASSED']
PLAN VERIFIED
```

---

## 任务表

| # | 任务 | 依赖 | 完成后测试数 | 状态 | 提交 |
|---|---|---|---|---|---|
| T01 | [expand 机器人食物目标 0.9 与缺口测试](T01-expand-food-target.md) | — | 65 | ✅ 完成 | e771ea3 |
| T02 | [全量验证与第 2 轮试玩报告](T02-verify-playtest.md) | T01 | 65 + 冒烟 + 试玩 | ✅ 完成 | b9a38c1 |

状态取值：`⬜ 待办` / `🔄 进行中` / `✅ 完成` / `⛔ BLOCKED`。任务严格串行执行：上一个任务合并到 main 并全绿后，才开始下一个。

「完成后测试数」是累计值，是一个强校验：数量不对说明漏写或多写了测试。

## 执行方式（给 Agent 团队的编排者）

推荐「一任务一新 Agent」：

1. 编排者把一个任务文件路径交给一个全新的实现 Agent，提示词：
   > 你在 CivGenesis 仓库工作。先完整阅读 AGENTS.md，然后执行 docs/plans/m1.5-playtest-fix1/T0X-xxx.md 中的全部步骤，结束时按 AGENTS.md §8 输出报告。
2. 实现 Agent 结束后，编排者**自己**运行 `git log --oneline -3`、`bash scripts/test.sh | tail -2`，核对报告中的证据是真实的。
3. （可选，推荐）再交给一个全新的审查 Agent：
   > 审查 main 上最近一次合并（git show --stat HEAD^2 与 git diff HEAD^1 HEAD）。对照 docs/plans/m1.5-playtest-fix1/T0X-xxx.md 检查：代码是否与任务文件逐字一致；是否修改了任务范围外的文件；是否违反 AGENTS.md §5。只报告问题，不要修改代码。
4. 报告 BLOCKED 或审查发现问题 → 按 `docs/process/AUTONOMOUS.md` §8 的升级阶梯处理。**不要**让下一个任务在红色基线上开始。

## 里程碑验收（M1.5-fix1 完成的定义）

- [ ] T01、T02 全部 ✅，`bash scripts/test.sh` → `RESULT passed=65 failed=0` + `ALL TESTS PASSED`
- [ ] `bash scripts/smoke.sh` → `SMOKE PASSED`
- [ ] `docs/playtests/m1.5-2.md` 中 Q5 为 `balanced 0；expand 70%`，达标 `✅`；Q1–Q9 全部达标
- [ ] 不变量违例明细为「无」
- [ ] 只改 `src/core/bots/expand_bot.gd` 与 `tests/unit/test_bots.gd`；main 上 `data/*.json`、`Simulation`、`Rules`、`Actions`、`Game`、其他机器人、UI、存档、地图未改动

## 之后

fix1 完成后，按 `docs/process/AUTONOMOUS.md` 回到 PLAYTEST 核对 Q5；若达标则 M1.5 进入 DONE，否则按 §4.5 再走 FIX-PLAN（每个里程碑最多 2 轮修复）。执行本计划时**不要**提前实现 M2+ 的任何内容。
