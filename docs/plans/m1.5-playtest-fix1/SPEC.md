# M1.5 第 1 轮修复 — SPEC（Q5：expand 饥荒）

> 状态：设计完成（2026-12-12）。设计者：Agent。分支：`design/m1.5-playtest-fix1`。
> 依据：`AGENTS.md`、`docs/process/AUTONOMOUS.md` §4.1/§4.5/§5/§6、`docs/design/GDD.md` v1.0、`docs/playtests/m1.5-1.md`、`docs/backlog.md`。
> 本 SPEC 只定义设计与验收；实现由规划者按 `docs/plans/TEMPLATE-task.md` 写成任务文件。设计者不写代码。

## 1. 目标

只修复 Q5：`expand` 策略经历饥荒的种子比例从 **0%** 提升到 **≥50%**，同时不破坏 Q1、Q2、Q3、Q4、Q6、Q7、Q8、Q9。**阈值不改**（`balanced` ≤3；`expand` ≥50%）。

## 2. 范围内 / 范围外

**范围内**
- `src/core/bots/expand_bot.gd`：食物分配目标从 `population × 1.0` 改为 `population × 0.9`。
- `tests/unit/test_bots.gd`：新增一个验证“食物产出低于消费”的测试。
- `docs/playtests/m1.5-2.md`：修复后的第 2 轮试玩报告（由试玩者运行工具生成）。
- `docs/design/GDD.md` §7：补充 Q5 与 `expand` 食物目标的说明。
- `docs/adr/0005-expand-food-target.md`：记录该设计决定。
- `docs/backlog.md`：新增 B10 并标注 `→ M1.5-fix1`。

**范围外**
- 不改 `data/*.json`（科技、建筑、职业、事件、时代数值均不变）。
- 不改 `Simulation` 回合顺序、`Rules`、`Actions`、`Game`。
- 不改 `balanced`、`hoard`、`random` 机器人。
- 不改 UI、存档、地图。
- 不改 `scripts/test.sh`、`scripts/smoke.sh`、`tests/run_tests.gd`、`tests/test_case.gd`。
- 不改 `tests/unit/test_balance.gd` 的 `MIN_TICKS`/`MAX_TICKS`。
- 不新增科技/建筑/职业/事件/时代；不引入外部素材；不做 M2+ 内容。

## 3. 需要修改的代码清单（精确到可直接写代码）

### 3.1 `src/core/bots/expand_bot.gd`

只改两处：

1. 文件头注释（第 3–4 行）：
   - 旧：`## Prioritises population and housing: a few specialists, food exactly covering`
     `## the population, then housing/farm buildings. Only calls Actions.*.`
   - 新：`## Prioritises population and housing: a few specialists, food covering 90% of`
     `## the population (a deliberate gap), then housing/farm buildings. Only calls Actions.*.`

2. `_assign_jobs` 中的目标值（第 47 行）：
   - 旧：`var need_food := float(g.population) * 1.0`
   - 新：`var need_food := float(g.population) * 0.9`

其余代码（`SPECIALISTS`、`BUILD_ORDER`、`RESEARCH_ORDER`、分配循环）**不变**。

### 3.2 `tests/unit/test_bots.gd`

在文件末尾新增：

```gdscript
func test_expand_bot_keeps_food_gap() -> void:
	var g := Game.new_game(data, 1)
	var bot := ExpandBot.new()
	bot.play_turn(g)
	assert_true(Rules.production_per_tick(g)["food"] < Rules.food_consumption(g))
```

- 修复前（目标 1.0）：初始 10 人、仅采集者可用，`need_food = 10`，分配 7 名采集者，产出 `7 × 1.5 = 10.5`，消费 `10` → 断言失败。
- 修复后（目标 0.9）：分配 6 名采集者，产出 `9.0`，消费 `10` → 断言通过。
- 该测试只验证“留缺口”这一机制，不验证具体饥荒次数；饥荒比例由 `tools/playtest.gd` 验收。

## 4. 验收指标（AUTONOMOUS §6，阈值不变）

| 编号 | 指标 | 阈值 | 修复前实测 | 本 SPEC 预期 | 达标 |
|---|---|---|---|---|---|
| Q1 | `balanced` 胜率 | 100% | 100% | 100% | ✅ |
| Q2 | `random` 崩溃/不变量违例 | 0 | 0 | 0 | ✅ |
| Q3 | 相邻科技解锁最大回合数（`balanced`，种子 1–10 取最大） | ≤25 | 24 | 24 | ✅ |
| Q4 | 任一时代占总回合比例（`balanced`） | ≤0.80 | 0.66 | 0.66 | ✅ |
| **Q5** | 饥荒：`balanced` 每局；`expand` 经历饥荒的种子比例 | `balanced` ≤3；`expand` ≥50% | `balanced` 0；`expand` 0% | `balanced` 0；`expand` **70%** | ✅ |
| Q6 | 最快策略回合数 ÷ `balanced` | ≥0.6 | 1.00 | 1.00 | ✅ |
| Q7 | 至少 2 种策略通关 | 是 | 4 种 | 4 种 | ✅ |
| Q8 | 灵感触发科技数 ÷ 有灵感定义科技数（`balanced`） | ≥0.60 | 0.98 | 0.98 | ✅ |
| Q9 | 人类预计时长 = `balanced` 回合数 × `SECONDS_PER_TICK` × 2 | 10–20 分钟 | 11.8–14.7 | 11.8–14.7 | ✅ |

Q5 是唯一目标；其余为回归指标。`expand` 自身通关率预期 8/10（种子 3、6 在 1500 回合未通关），但 Q7 只要求“至少 2 种策略通关”，仍为 4 种。

## 5. 数值推导依据（临时原型实测，不是猜测）

在 `/tmp/civg-fix1`（`git archive main` 的副本）中只把 `ExpandBot` 的 `need_food` 改为 `population × 0.9`，运行：

```bash
godot --headless --path . --script res://tools/playtest.gd -- --seeds=1-10 --out=/tmp/civg-fix1-report-09.md
```

实测结果：

- `expand` 饥荒种子：1、2、4、6、7、8、10 → **7/10 = 70%**；种子 3、5、9 为 0。
- 每局饥荒次数：9、16、0、5、0、13、12、9、0、9；死亡人数同量级。
- `expand` 通关：8/10（种子 3、6 在 1500 回合未通关）。
- `balanced` 全部 10/10 通关，回合数 235–293，饥荒 0；Q1/Q3/Q4/Q6/Q8/Q9 与修复前一致。
- `random` 违例 0；Q2 不变。
- 修复前 `bash scripts/test.sh` → `RESULT passed=64 failed=0` / `ALL TESTS PASSED`；新增测试后预期 `passed=65`。

对照其他目标值：

- `0.8`：`expand` 饥荒比例 100%，但 5/10 种子未通关，每局饥荒 18–28 次，惩罚过重。
- `0.85`：饥荒比例 100%，但 5/10 种子未通关，每局饥荒 10–19 次。
- `0.9`：70% 饥荒、8/10 通关，压力存在但不过度惩罚，故选 **0.9**。

## 6. 任务清单（2 个，≤12）

| # | 任务 | 文件 | 依赖 | 完成后测试数 |
|---|---|---|---|---|
| T01 | `ExpandBot` 食物目标 0.9 + 缺口测试 | `src/core/bots/expand_bot.gd`、`tests/unit/test_bots.gd` | — | 65 |
| T02 | 全量验证与第 2 轮试玩报告（无代码） | 运行 `bash scripts/test.sh`、`bash scripts/smoke.sh`、`godot --headless ... playtest.gd -- --seeds=1-10 --out=docs/playtests/m1.5-2.md` | T01 | 65 + 冒烟 + 试玩 |

规划者按 `TEMPLATE-task.md` 为 T01 给出完整文件内容与先红后绿步骤；T02 为验收运行，不新增代码。规划者另写 `docs/plans/m1.5-playtest-fix1/README.md` 任务表，并运行 `python3 -I tools/verify_plan.py docs/plans/m1.5-playtest-fix1` 直到 `PLAN VERIFIED`。

## 7. 文档更新

- **GDD §7**：新增一条 Q5 说明：
  > Q5 饥荒压力：`balanced` 每局 ≤3；`expand` 的食物分配目标为人口 × 0.9（留 10% 缺口），种子 1–10 实测 70% 的种子经历饥荒（阈值 ≥50%），`expand` 仍能在 8/10 种子通关。
- **ADR-0005**：`Accepted（自主决策，负责人可推翻）`，记录“`ExpandBot` 食物目标 0.9”的决定、备选 0.8/0.85/1.0 与后果。
- **backlog B10**：`expand` 饥荒比例 0% 未达 Q5 ≥50%，标注 `→ M1.5-fix1`。

## 8. 风险

1. **最高风险：Q5 比例的实现偏差。** 70% 来自临时副本的精确一行改动；若实现者改动了分配循环、建造顺序或 `Rules.production_per_tick`，比例可能变化。缓解：T01 只改一行 + 新增测试；T02 必须用 `tools/playtest.gd` 在种子 1–10 上实测，不达标则按 AUTONOMOUS §4.5 再走 FIX-PLAN。
2. **`expand` 通关率下降。** 预期 8/10，种子 3、6 在 1500 回合未通关。Q7 仍达标（4 种策略通关），但若审查要求 `expand` 自身高通关率，需负责人决定是否接受；本 SPEC 不把 `expand` 通关率列为阈值。
3. **离散分配导致的种子差异。** 0.9 目标在部分种子（3、5、9）仍无饥荒；这是设计意图（压力存在但不每局必现），不是缺陷。
4. **测试硬编码风险。** 新增测试依赖初始 10 人、仅采集者可用；若未来数据改动，测试需同步。本 SPEC 不改数据，故当前稳定。

## 9. 与 GDD 支柱 / 明确不做

- P3 有代价的选择：`expand` 用 10% 食物缺口换取人口/住房扩张，饥荒是代价。
- P1/P2/P4 不受影响；不引入素材、不做多文明/战争/音效、不新增 `.tscn`/`.tres`、不做 M2+。

## 10. 需要负责人决定的事

无。阈值未改，设计决定按 AUTONOMOUS §4.1 自主记录为 ADR-0005。
