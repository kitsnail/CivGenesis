# M1.5 试玩工具与体验 — SPEC

> 状态：设计完成（2026-12-12）。设计者：Agent。分支：`design/m1.5-playtest`。
> 依据：`AGENTS.md`、`docs/process/AUTONOMOUS.md` §4.1/§5/§6、`docs/design/GDD.md` v1.0、`docs/backlog.md`。
> 本 SPEC 只定义设计与验收；实现由规划者按 `docs/plans/TEMPLATE-task.md` 写成任务文件。

## 1. 目标

1. 交付一个无头自动试玩工具：4 种机器人策略、逐局记录、不变量检查、Markdown 指标报告。
2. 用该工具补测 M1 的可玩性，并修复 backlog B2/B3/B4/B6/B8 与 Q3（科技间隔过长）。
3. 不改变 GDD 支柱与「明确不做」；不引入外部素材；所有数值改动写进 `data/*.json`。

## 2. 范围内 / 范围外

**范围内**
- `tools/playtest.gd` 与 `src/core/bots/` 的四种策略。
- `data/techs.json`、`data/buildings.json` 的数值校准（Q3）。
- `Rules.job_capacity` 新增 `job_capacity_bonus` 效果键；`GameData` 校验该键。
- B2 新生人口分配、B3 日志面板背景、B4 领地边界线、B8 下一个目标提示。
- B6 的 Q9 时长测量；本 SPEC 判定保持 `SECONDS_PER_TICK = 1.5`。
- 对应单元测试与冒烟验证。

**范围外**
- 新科技/建筑/职业/事件/时代（除下列数值与一个效果键外）。
- 多文明、战争、音效、外部美术/字体、`.tscn`/`.tres` 新文件。
- M2+ 内容。
- 修改 `scripts/test.sh`、`scripts/smoke.sh`、`tests/run_tests.gd`、`tests/test_case.gd`。
- 修改 `tests/unit/test_balance.gd` 的 `MIN_TICKS`/`MAX_TICKS`。

## 3. 新增/修改数据清单

全部改动写入 JSON；代码不硬编码具体科技/建筑 id（机器人策略除外）。

| 文件 / 条目 | 字段 | 旧值 | 新值 | 理由 |
|---|---|---|---|---|
| `data/techs.json` / `fire` | `cost` | 60 | 40 | 让种子 1–2 的 `balanced` 回合数不低于 250 |
| `data/techs.json` / `hunting` | `inspiration` | `{}` | `{stat:"gather_total", threshold:100, bonus:0.7, hint:"累计采集 100 份食物"}` | 缩短早期狩猎解锁间隔 |
| `data/techs.json` / `thatch_hut` | `inspiration` | `{stat:"wood_total", threshold:40, bonus:0.5}` | `{stat:"wood_total", threshold:25, bonus:0.7}` | 缩短茅草屋间隔 |
| `data/techs.json` / `oral_tradition` | `inspiration` | `{}` | `{stat:"gather_total", threshold:150, bonus:0.6, hint:"累计采集 150 份食物"}` | 缩短口述传统间隔 |
| `data/techs.json` / `writing` | `cost` / `inspiration` | 800 / `{}` | 1200 / `{stat:"elder_total", threshold:200, bonus:0.5, hint:"长老累计产出 200 知识"}` | 文字间隔 ≤25，同时保留总回合数 |
| `data/techs.json` / `calendar` | `cost` | 520 | 700 | 校准总回合数 |
| `data/techs.json` / `irrigation` | `cost` | 440 | 600 | 校准总回合数 |
| `data/techs.json` / `animal_husbandry` | `cost` | 360 | 500 | 校准总回合数 |
| `data/techs.json` / `bow` | `cost` | 240 | 300 | 校准总回合数 |
| `data/techs.json` / `pottery` | `cost` | 300 | 440 | 校准总回合数 |
| `data/techs.json` / `mud_brick` | `cost` | 400 | 540 | 校准总回合数 |
| `data/techs.json` / `weaving` | `cost` | 360 | 500 | 校准总回合数 |
| `data/buildings.json` / `hunting_camp` | `effects` | `{job_bonus:{"hunter":0.2}}` | 追加 `{job_capacity_bonus:{"hunter":2}}` | 每座狩猎营地 +2 猎人工作上限；为 B2 提供食物职业空位 |

无新增职业、事件、时代。`data/jobs.json`、`data/events.json`、`data/eras.json` 不变。

## 4. 新机制精确规则

### 4.1 自动试玩入口

```bash
godot --headless --path . --script res://tools/playtest.gd -- --seeds=1-10 --out=<报告路径>
```

- `--seeds` 接受 `1-10` 或逗号列表；默认 `1-10`。
- `--out` 必填；工具写 Markdown 到该路径。
- 退出码：无任何不变量违例 → 0；有违例 → 1（报告仍写出）。
- 工具只读 `GameData`，每局 `Game.new_game(data, seed)`；不修改存档。

### 4.2 四种机器人策略

机器人放在 `src/core/bots/`，均为 `RefCounted`，只调用 `Actions.*`，不引用 Node/UI。

- `balanced`：直接调用现有 `AutoPlayer.play_turn(g)`，不改其规则。
- `expand`：每回合先 `free_all`，按 `woodcutter`/`stonecutter`/`elder` 顺序分配 `max(1, population/3)` 名专家（受容量限制）；再把剩余空闲族人按 `farmer→hunter→fisher→gatherer` 分配到食物产出刚好覆盖 `population × 1.0` 的程度；最后按 `campfire→hut→hut→brick_house→farm→granary` 顺序建造。研究优先 `thatch_hut→cooking→weaving→mud_brick→agriculture→pottery`，其余按剩余花费最小。
- `hoard`：每回合先 `free_all`，按 `woodcutter`/`stonecutter`/`elder` 分配 `max(1, population/8)` 名专家；食物工人覆盖 `population × 1.6`；建造顺序 `campfire→granary→granary→farm→pasture→hut`；研究优先 `pottery→agriculture→irrigation→animal_husbandry→cooking`。
- `random`：每回合用独立 `RandomNumberGenerator`（种子 `seed × 1000 + 7`，**不得用 `game.rng`**）从“合法指令”中随机选一条：随机职业 ±1、随机可研究科技、随机可用建筑 + 领地内随机地块。指令失败则本回合空闲；不得绕过 `Actions` 校验。

### 4.3 不变量（每局每回合检查）

- `population >= 2`
- `workers_assigned() <= population`
- 每种资源在 `[0, Rules.storage(g, res)]`
- `year` 单调递增（每回合按当前时代 `years_per_tick` 增加）
- `techs` 无重复

任何违例记入报告并让退出码为 1。

### 4.4 逐局记录与报告格式

每局记录：
- 每个时代使用的回合数；
- 每次科技解锁的回合；首次解锁建筑/职业的回合（由科技效果推导）；
- 饥荒次数与死亡人数；
- 空闲回合数（该回合无新解锁且机器人没有成功执行的指令）；
- 最终人口、是否胜利、不变量违例列表。

报告 Markdown：
1. 每策略汇总表（种子、回合数、胜利、饥荒次数、死亡、空闲回合、最终人口、违例）。
2. AUTONOMOUS §6 阈值对照表（Q1–Q9 的实测值 / 阈值 / 达标与否）。
3. 不变量违例明细（若有）。

### 4.5 B2 新生人口分配

在 `Simulation._eat_and_grow` 与事件新增人口处，使用同一 helper `assign_new_people(g, n)`：
- 按 `["farmer","hunter","fisher","gatherer"]` 顺序，对每个新人找第一个 `jobs[job] < Rules.job_capacity(g, job)` 的可用食物职业；
- 找到则 `jobs[job] += 1`；找不到则保持空闲（不强行塞进采集者）；
- 保证 `workers_assigned() <= population`。
- 新人仍每回合吃 1 食物；空闲者不产出。

### 4.6 B8 下一个目标提示

在 `TopBar` 增加 `goal_label`，每次 `refresh` 计算并显示：
- 若 `current_research != ""`：`下一步：完成「X」（进度 p/cost）`；
- 否则若 `Rules.researchable_techs(g)` 非空：选剩余花费最小者，`下一步：研究「X」（剩余 r）`；
- 否则若存在可建造且资源足够的建筑：选最便宜者，`下一步：建造「X」`；
- 否则：`下一步：积累资源（食物/木材/石料）`。
提示只读，不改变游戏状态。

### 4.7 B3 日志面板背景

`Main` 中把 `log_label` 放进 `PanelContainer`，用代码创建 `StyleBoxFlat`：背景 `Color(0.05, 0.05, 0.08, 0.75)`、边框 `Color(1, 1, 1, 0.15)`、内容边距 8。`log_label` 保持 `SIZE_EXPAND_FILL` 与 `scroll_following`。

### 4.8 B4 领地边界线

`MapView._draw_territory` 在填充后，对每个领地格检查 6 个邻居：若邻居不在领地集合内，则画该格对应边，颜色 `Color(1, 1, 0.7, 0.85)`、宽度 2.0。使用 `HexMath.neighbors` 与 `HexMath.corners`；只画外边界，不画内部共享边。

### 4.9 B6 速度与时长

`SECONDS_PER_TICK` 保持 `1.5`。按 AUTONOMOUS §6 Q9 公式，校准后 `balanced` 回合数 235–293，对应人类预计 11.8–14.7 分钟，处于 MVP 10–20 分钟。若 PLAYTEST 实测超出，按 §4.5 FIX-PLAN 调整，不在本 SPEC 预设改值。

### 4.10 新效果键 `job_capacity_bonus`

- 类型：`{职业 id: 整数}`；出现在科技或建筑。
- 含义：`Rules.job_capacity(g, job_id)` 在原有地形/建筑容量上加上该键的整数和。
- `GameData._validate` 必须校验键中的职业 id 存在；未知职业 → `errors` 非空。
- 本里程碑只用于 `hunting_camp`（每座 +2 猎人上限）。GDD §6 白名单同步新增该键。

## 5. 验收指标（引用 AUTONOMOUS §6）

阈值未调整；若实测不达标，按 AUTONOMOUS §4.5 FIX-PLAN 处理，不在此 SPEC 改阈值。

| 编号 | 指标 | 阈值 | 本 SPEC 预期（原型实测） | 达标 |
|---|---|---|---|---|
| Q1 | `balanced` 胜率 | 100% | 10/10 | ✅ |
| Q2 | `random` 崩溃或不变量违例 | 0 | 0 | ✅ |
| Q3 | 相邻科技解锁最大回合数（`balanced`，种子 1–10 取最大） | ≤ 25 | 24（种子 3，`spear`） | ✅ |
| Q4 | 任一时代占总回合数比例（`balanced`） | ≤ min(80%, 2÷时代数)=80% | 0.66 | ✅ |
| Q5 | 饥荒：`balanced` 每局次数；`expand` 经历饥荒种子比例 | `balanced` ≤3；`expand` ≥50% | 0；8/10 | ✅ |
| Q6 | 最快策略回合数 ÷ `balanced` 回合数 | ≥0.6 | 1.0（`balanced` 最快） | ✅ |
| Q7 | 至少 2 种策略能通关 | 是 | `balanced`、`hoard`、`random` 均通关 | ✅ |
| Q8 | 灵感触发科技数 ÷ 有灵感定义科技数（`balanced`） | ≥60% | 0.98（128/130） | ✅ |
| Q9 | 人类预计时长 = `balanced` 回合数 × `SECONDS_PER_TICK` × 2 | MVP 10–20 分钟 | 11.8–14.7 分钟 | ✅ |

## 6. 任务清单（9 个，≤12）

| # | 任务 | 文件 | 依赖 |
|---|---|---|---|
| T01 | `balanced` 与 `expand` 机器人 | `src/core/bots/balanced_bot.gd`、`src/core/bots/expand_bot.gd`、`tests/unit/test_bots.gd` | — |
| T02 | `hoard` 与 `random` 机器人 | `src/core/bots/hoard_bot.gd`、`src/core/bots/random_bot.gd`、`tests/unit/test_bots.gd`（修改） | T01 |
| T03 | 自动试玩工具与报告 | `tools/playtest.gd`、`tests/unit/test_playtest.gd` | T01, T02 |
| T04 | Q3 数据校准 + `job_capacity_bonus` | `data/techs.json`、`data/buildings.json`、`src/core/rules.gd`、`src/core/game_data.gd`、`tests/unit/test_simulation.gd`（修改硬编码 60→40、800→1200）、`tests/unit/test_rules_actions.gd`（新增容量测试） | T03 |
| T05 | B2 新生人口分配 | `src/core/simulation.gd`、`tests/unit/test_simulation.gd` | T04 |
| T06 | B3 日志面板背景 | `src/ui/main.gd`、`tests/unit/test_ui_panels.gd` | T05 |
| T07 | B4 领地边界线 | `src/ui/map_view.gd`、`tests/unit/test_ui_panels.gd` | T06 |
| T08 | B8 下一个目标提示 | `src/ui/top_bar.gd`、`src/ui/main.gd`、`tests/unit/test_ui_panels.gd` | T07 |
| T09 | 全量验证（无代码，`verify_plan.py` 跳过） | 运行 `bash scripts/test.sh`、`bash scripts/smoke.sh`、`godot --headless ... playtest.gd -- --seeds=1-10 --out=docs/playtests/m1.5-1.md` | T08 |

PLAYTEST 阶段由试玩者运行 T03 工具并把报告写入 `docs/playtests/m1.5-1.md`；T09 是编排者/试玩者的验收运行，不新增代码。

## 7. 数值推导依据

以下数值由 `/tmp` 原型用现有 `AutoPlayer` 在种子 1–10 上实测，不是猜测：

- **M1 基线**：回合数 279–367；相邻科技最大间隔 43（种子 8，`hunting`）；饥荒 0；原始时代占比 0.76；灵感触发率 100%。
- **校准后**：回合数 235–293；种子 1–5 为 260、253、293、254、288（均 ≥250，平衡测试通过）；最大间隔 24（种子 3，`spear`）；饥荒 0；原始时代占比 0.66；灵感触发率 0.98；Q9 11.8–14.7 分钟。
- 校准手段：给 `hunting`/`thatch_hut`/`oral_tradition`/`writing` 增加或加强灵感；提高后期科技花费以维持总回合数；`fire` 降到 40 使种子 1–2 不低于 250。所有改动只动 JSON，不改 `test_balance.gd` 的上下限。
- 在 `/tmp` 临时副本中应用上述数据 + `Rules.job_capacity` 新键 + `test_simulation.gd` 两处硬编码更新后，`bash scripts/test.sh` 输出 `RESULT passed=51 failed=0` / `ALL TESTS PASSED`。

## 8. 风险

1. **最高风险：Q5 `expand` 饥荒比例。** 原型为 8/10，但最终实现若专家分配顺序或建造顺序不同，可能低于 50%。PLAYTEST 必须实测；不达标则 FIX-PLAN。
2. **Q6 最快策略。** 若 `expand`/`random` 实际比 `balanced` 快，比值可能 <0.6；原型中 `balanced` 最快，需在报告中复核。
3. **测试硬编码。** `tests/unit/test_simulation.gd` 硬编码 `fire=60`、`writing=800`；T04 必须明确修改为 40/1200，否则基线变红。这是任务文件明确要求的测试修改，不违反 AGENTS §5.1。
4. **新键校验。** `job_capacity_bonus` 若未在 `GameData._validate` 校验，未知职业会静默通过；T04 必须加校验并测试。
5. **随机机器人 RNG。** 必须用独立 `RandomNumberGenerator`，不能用 `game.rng`；否则会改变游戏确定性并影响 Q2。
6. **试玩工具运行时间。** 4 策略 × 10 种子 × 最多 1500 回合；无头 Godot 可完成，但报告生成应流式写入，避免一次性拼接大字符串。
7. **B2 空闲人口。** 新人找不到空位时保持空闲；这是设计意图，但需测试 `workers_assigned() <= population` 且不强行超出容量。

## 9. 与 GDD 支柱 / 明确不做

- P1 看得见的成长：B3/B4 用代码绘制面板与边界线，不引入素材。
- P2 科技靠做出来：新增狩猎/茅草屋/口述传统/文字灵感。
- P3 有代价的选择：`expand` 与 `hoard` 的取舍；`job_capacity_bonus` 让建筑影响职业容量。
- P4 短目标链：B8 的“下一个目标”提示。
- 不做：多文明、战争、音效、外部美术/字体、新 `.tscn`/`.tres`、M2+ 内容。

## 10. 需要负责人决定的事

无。
