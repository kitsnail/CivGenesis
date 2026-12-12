# M1.5 试玩工具与体验实施计划

> **给 Agent：** 先读 `AGENTS.md`（硬性规则）和 `docs/design/GDD.md`。然后**按顺序**一次执行一个任务文件。每个任务文件都包含完整代码、先失败后通过的测试和验证命令。步骤用 `- [ ]` 复选框跟踪。

**目标：** 交付无头自动试玩工具（四种机器人策略、逐局记录、不变量检查、Markdown 指标报告），并用它补测 M1 的可玩性；同时修复 backlog B2/B3/B4/B8 与 Q3（科技间隔过长）。

**架构：** `src/core/` 是纯 GDScript 逻辑（无 Node，可无头测试，种子确定性），`src/ui/` 用代码构建 Godot 界面，`data/*.json` 存放全部内容数值。机器人放在 `src/core/bots/`，只调用 `Actions.*`；试玩入口是 `tools/playtest.gd`。

**技术栈：** Godot 4.7.2（`brew install --cask godot`）、GDScript、macOS Apple Silicon。

**验证状态：** 2026-12-12 在 Godot 4.7.2 / Apple M1 Max 上，把 T01–T08 的代码按顺序逐个应用到空目录：每个任务的测试在实现前失败、实现后全套通过；T09 为无代码验收。`python3 -I tools/verify_plan.py docs/plans/m1.5-playtest` 输出如下（完整）：

```text
workdir: /var/folders/qw/ytc7brfd4b56bg3tbwbhyd1h0000gn/T/civg-verify-v0kho4ro (base=main)
T01-bots-balanced-expand.md: RED   ok  | SCRIPT ERROR: Parse Error: Identifier "BalancedBot" not declared in the current scope.
T01-bots-balanced-expand.md: GREEN ok  | expected passed=54, got ['54'], exit=0
T02-bots-hoard-random.md: RED   ok  | SCRIPT ERROR: Parse Error: Identifier "HoardBot" not declared in the current scope.
T02-bots-hoard-random.md: GREEN ok  | expected passed=56, got ['56'], exit=0
T03-playtest-tool.md: RED   ok  | ERROR: Attempt to open script 'res://tools/playtest.gd' resulted in error 'File not found'.
T03-playtest-tool.md: GREEN ok  | expected passed=58, got ['58'], exit=0
T04-data-calibration-capacity.md: RED   ok  | FAIL res://tests/unit/test_rules_actions.gd::test_job_capacity_bonus_from_hunting_camp -> expected <17> got <15>. 
T04-data-calibration-capacity.md: GREEN ok  | expected passed=60, got ['60'], exit=0
T05-new-people-assignment.md: RED   ok  | SCRIPT ERROR: Parse Error: Static function "assign_new_people()" not found in base "Simulation".
T05-new-people-assignment.md: GREEN ok  | expected passed=61, got ['61'], exit=0
T06-log-panel-background.md: RED   ok  | SCRIPT ERROR: Parse Error: Identifier "Main" not declared in the current scope.
T06-log-panel-background.md: GREEN ok  | expected passed=62, got ['62'], exit=0
T07-territory-boundary.md: RED   ok  | SCRIPT ERROR: Parse Error: Cannot infer the type of "edges" variable because the value doesn't have a set type.
T07-territory-boundary.md: GREEN ok  | expected passed=63, got ['63'], exit=0
T08-next-goal-hint.md: RED   ok  | SCRIPT ERROR: Invalid access to property or key 'goal_label' on a base object of type 'PanelContainer (TopBar)'.
T08-next-goal-hint.md: GREEN ok  | expected passed=64, got ['64'], exit=0
T09-full-verification.md: no code blocks (manual/automation task) - skipped
SMOKE ok | ['CivGenesis started: seed=1 tick=260 year=-7780 pop=131 techs=21', 'SMOKE PASSED']
PLAN VERIFIED
```

---

## 任务表

| # | 任务 | 依赖 | 完成后测试数 | 状态 | 提交 |
|---|---|---|---|---|---|
| T01 | [balanced 与 expand 机器人](T01-bots-balanced-expand.md) | — | 54 | ✅ 完成 | d5969f0 |
| T02 | [hoard 与 random 机器人](T02-bots-hoard-random.md) | T01 | 56 | ✅ 完成 | c39d2fb |
| T03 | [自动试玩工具与报告](T03-playtest-tool.md) | T01, T02 | 58 | ✅ 完成 | 56eae42 |
| T04 | [Q3 数据校准 + job_capacity_bonus](T04-data-calibration-capacity.md) | T03 | 60 | ✅ 完成 | 2ebe9a8 |
| T05 | [B2 新生人口分配](T05-new-people-assignment.md) | T04 | 61 | ✅ 完成 | acb7387 |
| T06 | [B3 日志面板背景](T06-log-panel-background.md) | T05 | 62 | ✅ 完成 | 213dd67 |
| T07 | [B4 领地边界线](T07-territory-boundary.md) | T06 | 63 | ✅ 完成 | d21b931 |
| T08 | [B8 下一个目标提示](T08-next-goal-hint.md) | T07 | 64 | ✅ 完成 | f717f62 |
| T09 | [全量验证](T09-full-verification.md) | T08 | 64 + 冒烟 + 试玩 | ✅ 完成 | dd58d62 |

状态取值：`⬜ 待办` / `🔄 进行中` / `✅ 完成` / `⛔ BLOCKED`。任务严格串行执行：上一个任务合并到 main 并全绿后，才开始下一个。

> T09 实测：Q1–Q4、Q6–Q9 达标；Q5 未达标（`expand` 饥荒种子比例 0%，阈值 ≥50%）。T09 本身（运行验证并提交报告）已完成；M1.5 验收需按 AUTONOMOUS §4.5 进入 FIX-PLAN，不在本计划改阈值。

「完成后测试数」是累计值，是一个强校验：数量不对说明漏写或多写了测试。

## 执行方式（给 Agent 团队的编排者）

推荐「一任务一新 Agent」：

1. 编排者把一个任务文件路径交给一个全新的实现 Agent，提示词：
   > 你在 CivGenesis 仓库工作。先完整阅读 AGENTS.md，然后执行 docs/plans/m1.5-playtest/T0X-xxx.md 中的全部步骤，结束时按 AGENTS.md §8 输出报告。
2. 实现 Agent 结束后，编排者**自己**运行 `git log --oneline -3`、`bash scripts/test.sh | tail -2`，核对报告中的证据是真实的；涉及 UI 的任务还要运行 `bash scripts/smoke.sh | tail -2`。
3. （可选，推荐）再交给一个全新的审查 Agent：
   > 审查 main 上最近一次合并（git show --stat HEAD^2 与 git diff HEAD^1 HEAD）。对照 docs/plans/m1.5-playtest/T0X-xxx.md 检查：代码是否与任务文件逐字一致；是否修改了任务范围外的文件；是否违反 AGENTS.md §5。只报告问题，不要修改代码。
4. 报告 BLOCKED 或审查发现问题 → 按 `docs/process/AUTONOMOUS.md` §8 的升级阶梯处理（调试者 → 重新规划 → 仅在 L4 停下找负责人）。**不要**让下一个任务在红色基线上开始。

完整的全自主流程与各角色提示词见 `docs/process/AUTONOMOUS.md` 与 `docs/process/PROMPTS.md`。

## 里程碑验收（M1.5 完成的定义）

- [ ] T01–T08 全部 ✅，`bash scripts/test.sh` → `RESULT passed=64 failed=0` + `ALL TESTS PASSED`
- [ ] `bash scripts/smoke.sh` → `SMOKE PASSED`
- [ ] `godot --headless --path . --script res://tools/playtest.gd -- --seeds=1-10 --out=docs/playtests/m1.5-1.md` 退出码 0，报告 Q1–Q9 全部达标
- [ ] T09 验收运行完成，`docs/playtests/m1.5-1.md` 已提交
- [ ] 若某项指标不达标，按 AUTONOMOUS §4.5 FIX-PLAN 处理，不在本计划改阈值

## 之后

M1.5 完成后，按 `docs/process/AUTONOMOUS.md` 进入 M2（青铜时代与城市），由设计者、规划者自主产出后续计划。执行本计划的任务时**不要**提前实现 GDD 中 M2+ 的任何内容。
