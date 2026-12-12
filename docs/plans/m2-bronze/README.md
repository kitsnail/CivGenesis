# M2 青铜时代与城市实施计划

> **给 Agent：** 先读 `AGENTS.md`（硬性规则）和 `docs/design/GDD.md`。然后**按顺序**一次执行一个任务文件。每个任务文件都包含完整代码、先失败后通过的测试和验证命令。步骤用 `- [ ]` 复选框跟踪。

**目标：** 在 M1.5 的原始→农业时代基础上，交付青铜时代与城市：多聚落、道路连通、贸易收入、伟人，以「青铜城市」为里程碑胜利。

**架构：** `src/core/` 仍是纯 GDScript 逻辑（无 Node，可无头测试，种子确定性），`src/ui/` 用代码构建 Godot 界面，`data/*.json` 存放全部内容数值。新增 `data/great_people.json`；不新建 `.tscn`/`.tres`。

**技术栈：** Godot 4.7.2（`brew install --cask godot`）、GDScript、macOS Apple Silicon。

**验证状态：** 见文末「验证状态」一节（`python3 -I tools/verify_plan.py docs/plans/m2-bronze` 的完整输出）。

---

## 任务表

| # | 任务 | 依赖 | 完成后测试数 | 状态 | 提交 |
|---|---|---|---|---|---|
| T01 | [青铜数据](T01-bronze-data.md) | — | 65 | ✅ 完成 | 422c773 |
| T02 | [GameData 伟人加载与校验](T02-great-people-data.md) | T01 | 70 | ✅ 完成 | 5f8c663 |
| T03 | [多聚落状态与领地](T03-settlements-territory.md) | T02 | 79 | ✅ 完成 | 76ef125 |
| T04 | [道路连通](T04-roads.md) | T03 | 83 | ✅ 完成 | f072c13 |
| T05 | [贸易收入](T05-trade.md) | T04 | 86 | ✅ 完成 | fec5fd8 |
| T06 | [伟人](T06-great-people.md) | T05 | 90 | ✅ 完成 | 8c03c36 |
| T07 | [青铜胜利文案](T07-bronze-victory.md) | T06 | 90 | ✅ 完成 | 954a6cb |
| T08 | [机器人适配](T08-bots-bronze.md) | T03–T06 | 95 | ✅ 完成 | cb2974c |
| T09 | [UI 多聚落/道路/伟人](T09-ui-bronze.md) | T06 | 100 | ✅ 完成 | 2b2bd68 |
| T10 | [试玩工具 M2 指标](T10-playtest-m2.md) | T08 | 102 | ✅ 完成 | 073a347 |
| T11 | [全量验证](T11-verify.md) | T10 | 102 + 冒烟 + 试玩 | ✅ 完成 | f4bba5b |

状态取值：`⬜ 待办` / `🔄 进行中` / `✅ 完成` / `⛔ BLOCKED`。任务严格串行执行：上一个任务合并到 main 并全绿后，才开始下一个。

「完成后测试数」是累计值，是一个强校验：数量不对说明漏写或多写了测试。

## 执行方式（给 Agent 团队的编排者）

推荐「一任务一新 Agent」：

1. 编排者把一个任务文件路径交给一个全新的实现 Agent，提示词：
   > 你在 CivGenesis 仓库工作。先完整阅读 AGENTS.md，然后执行 docs/plans/m2-bronze/T0X-xxx.md 中的全部步骤，结束时按 AGENTS.md §8 输出报告。
2. 实现 Agent 结束后，编排者**自己**运行 `git log --oneline -3`、`bash scripts/test.sh | tail -2`，核对报告中的证据是真实的。
3. （可选，推荐）再交给一个全新的审查 Agent：
   > 审查 main 上最近一次合并（`git show --stat HEAD^2` 与 `git diff HEAD^1 HEAD`）。对照 docs/plans/m2-bronze/T0X-xxx.md 检查：代码是否与任务文件逐字一致；是否修改了任务范围外的文件；是否违反 AGENTS.md §5。只报告问题，不要修改代码。
4. 报告 BLOCKED 或审查发现问题 → 按 `docs/process/AUTONOMOUS.md` §8 的升级阶梯处理（调试者 → 重新规划 → 仅在 L4 停下找负责人）。**不要**让下一个任务在红色基线上开始。

完整的全自主流程与各角色提示词见 `docs/process/AUTONOMOUS.md` 与 `docs/process/PROMPTS.md`。

## 里程碑验收（M2 完成的定义）

- [ ] T01–T10 全部 ✅，`bash scripts/test.sh` → `RESULT passed=102 failed=0` + `ALL TESTS PASSED`
- [ ] `bash scripts/smoke.sh` → `SMOKE PASSED`
- [ ] `godot --headless --path . --script res://tools/playtest.gd -- --seeds=1-10 --out=docs/playtests/m2-1.md` 报告 Q1–Q9 达标
- [ ] T11 由编排者/试玩者执行，不新增代码

## 数值校准（偏离 SPEC §3.2）

SPEC §7 的原型（未实现聚落/道路/贸易/伟人）给出 `balanced` 回合数 307–405、Q9 15.4–20.3 分钟。完整实现后贸易收入与伟人加快了知识/人口增长，原型数值下 Q9 实测为 14.4–20.2 分钟（低于 15 分钟下限）。规划者按 SPEC §7 风险 2 的 FIX-PLAN 思路，上调青铜科技花费，使种子 1–10 的 `balanced` 回合数为 300–432、Q9 为 15.0–21.6 分钟，Q3 仍为 24。任务文件 T01 使用校准后的数值；这是对 SPEC §3.2 数值的偏离，理由已在此说明。

## 验证状态

```
workdir: /var/folders/qw/ytc7brfd4b56bg3tbwbhyd1h0000gn/T/civg-verify-ek8d81ak (base=main)
T01-bronze-data.md: RED   ok  | FAIL res://tests/unit/test_simulation.gd::test_victory_on_bronze_city_stops_time -> expected true. 
T01-bronze-data.md: GREEN ok  | expected passed=65, got ['65'], exit=0
T02-great-people-data.md: RED   ok  | SCRIPT ERROR: Invalid access to property or key 'great_people' on a base object of type 'RefCounted (GameData)'.
T02-great-people-data.md: GREEN ok  | expected passed=70, got ['70'], exit=0
T03-settlements-territory.md: RED   ok  | SCRIPT ERROR: Parse Error: Static function "found_settlement()" not found in base "Actions".
T03-settlements-territory.md: GREEN ok  | expected passed=79, got ['79'], exit=0
T04-roads.md: RED   ok  | SCRIPT ERROR: Parse Error: Static function "road_cells()" not found in base "Rules".
T04-roads.md: GREEN ok  | expected passed=83, got ['83'], exit=0
T05-trade.md: RED   ok  | SCRIPT ERROR: Parse Error: Static function "trade_income()" not found in base "Rules".
T05-trade.md: GREEN ok  | expected passed=86, got ['86'], exit=0
T06-great-people.md: RED   ok  | SCRIPT ERROR: Invalid access to property or key 'great_people' on a base object of type 'RefCounted (Game)'.
T06-great-people.md: GREEN ok  | expected passed=90, got ['90'], exit=0
T07-bronze-victory.md: RED   ok  | FAIL res://tests/unit/test_simulation.gd::test_victory_on_bronze_city_stops_time -> expected true. [公元前 12000 年] 【胜利】文字诞生，文明的曙光已经点亮！
T07-bronze-victory.md: GREEN ok  | expected passed=90, got ['90'], exit=0
T08-bots-bronze.md: RED   ok  | FAIL res://tests/unit/test_bots.gd::test_auto_player_founds_settlement -> expected <2> got <1>. 
T08-bots-bronze.md: GREEN ok  | expected passed=95, got ['95'], exit=0
T09-ui-bronze.md: RED   ok  | SCRIPT ERROR: Parse Error: Identifier "SettlementsPanel" not declared in the current scope.
T09-ui-bronze.md: GREEN ok  | expected passed=100, got ['100'], exit=0
T10-playtest-m2.md: RED   ok  | SCRIPT ERROR: Invalid call to function 'build_report (via call)' in base 'GDScript'. Expected 2 argument(s).
T10-playtest-m2.md: GREEN ok  | expected passed=102, got ['102'], exit=0
T11-verify.md: no code blocks (manual/automation task) - skipped
SMOKE ok | ['CivGenesis started: seed=1 tick=300 year=-7462 pop=134 techs=24', 'SMOKE PASSED']
PLAN VERIFIED
```
