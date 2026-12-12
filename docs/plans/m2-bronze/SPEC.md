# M2 青铜时代与城市 — SPEC

> 状态：设计完成（2026-12-12）。设计者：Agent。分支：`design/m2-bronze`。
> 依据：`AGENTS.md`、`docs/process/AUTONOMOUS.md` §4.1/§5/§6、`docs/design/GDD.md` v1.0、`docs/backlog.md`。
> 本 SPEC 只定义设计与验收；实现由规划者按 `docs/plans/TEMPLATE-task.md` 写成任务文件。设计者不写代码。

## 1. 目标

1. 把游戏推进到第三个时代「青铜时代」：掌握「文字」后进入青铜时代，本里程碑胜利科技为「青铜城市」。
2. 交付四项新系统：多聚落、道路连通、贸易收入、伟人。
3. 全部内容写进 `data/*.json`；代码不硬编码科技/建筑/职业 id（`AutoPlayer`、`src/core/bots/` 与测试除外）。
4. 更新自动试玩工具，使 M2 的 Q1–Q9 可测量；不引入外部素材、音效、新 `.tscn`/`.tres`。
5. 任务量 ≤ 12；本 SPEC 给出 11 个任务。

## 2. 范围内 / 范围外

**范围内**
- `data/eras.json`、`data/techs.json`、`data/buildings.json`、`data/events.json`、`data/great_people.json` 的新增内容。
- `Game` 新增 `settlements`、`great_people` 状态及存档往返。
- `Rules`：领地并集、聚落上限、道路连通、贸易收入、伟人效果汇总。
- `Actions.found_settlement`；`Simulation` 的伟人解锁与贸易产出。
- `GameData` 加载/校验 `great_people` 与新效果键。
- `AutoPlayer` 与 `expand`/`hoard`/`random` 机器人适配新指令。
- UI：多聚落领地、道路、聚落面板、顶部聚落/贸易信息、胜利文案。
- `tools/playtest.gd` 的 M2 指标与报告。
- 对应单元测试与冒烟验证。

**范围外**
- 新职业、新资源（不引入「青铜」资源；青铜是科技效果）。
- 按聚落拆分人口/职业/仓储（聚落是地理与行政中心，人口与职业仍是全局）。
- 战争与军队、多文明 AI、个体村民寻路动画。
- 外部美术/音频/字体、音效、联网。
- 新 `.tscn`/`.tres` 文件。
- M3+ 内容；不改写 M1.5 历史试玩报告。
- 修改 `scripts/test.sh`、`scripts/smoke.sh`、`tests/run_tests.gd`、`tests/test_case.gd`。
- 修改 `tests/unit/test_balance.gd` 的 `MIN_TICKS`/`MAX_TICKS`。
- 推送（由编排者执行）。

## 3. 新增数据完整清单

### 3.1 时代（`data/eras.json`）

| id | 中文名 | years_per_tick | 进入/推进 |
|---|---|---|---|
| `bronze` | 青铜时代 | 8 | 掌握「文字」后进入；掌握「青铜城市」后推进（本里程碑胜利） |

同时把 `victory_tech` 改为 `bronze_city`。原「文字」不再是全局胜利科技；M1 MVP 的胜利条件作为历史保留。

### 3.2 科技（`data/techs.json`，新增 7 项）

| id | 中文名 | era | cost | requires | inspiration | effects |
|---|---|---|---|---|---|---|
| `settlement` | 聚落 | bronze | 700 | `writing` | `{stat:"wood_total", threshold:200, bonus:0.5, hint:"累计伐木 200"}` | `{settlement_limit:1, settlement_cost:{"wood":30,"stone":20}}` |
| `bronze_working` | 青铜冶炼 | bronze | 900 | `writing`, `quarrying` | `{stat:"stone_total", threshold:300, bonus:0.5, hint:"累计采石 300"}` | `{job_bonus:{"stonecutter":0.5}, unlock_buildings:["bronze_workshop"]}` |
| `roads` | 道路 | bronze | 800 | `settlement` | `{stat:"stone_total", threshold:250, bonus:0.5, hint:"累计采石 250"}` | `{unlock_buildings:["road"]}` |
| `city` | 城市 | bronze | 1100 | `settlement`, `bronze_working` | `{stat:"wood_total", threshold:400, bonus:0.4, hint:"累计伐木 400"}` | `{settlement_limit:1, unlock_buildings:["city"], growth_bonus:0.02}` |
| `trade` | 贸易 | bronze | 1000 | `roads`, `city` | `{stat:"wood_total", threshold:500, bonus:0.4, hint:"累计伐木 500"}` | `{unlock_buildings:["market"], trade_bonus:0.5}` |
| `great_people` | 伟人 | bronze | 1200 | `city`, `trade` | `{stat:"elder_total", threshold:400, bonus:0.5, hint:"长老累计产出 400 知识"}` | `{}`（通过 `data/great_people.json` 解锁建筑师） |
| `bronze_city` | 青铜城市 | bronze | 1000 | `great_people`, `trade`, `roads` | `{stat:"stone_total", threshold:600, bonus:0.7, hint:"累计采石 600"}` | `{housing:10, growth_bonus:0.02, knowledge_bonus:0.2}` |

### 3.3 建筑（`data/buildings.json`，新增 4 项）

| id | 中文名 | cost | terrains | limit | effects / 字段 |
|---|---|---|---|---|---|
| `bronze_workshop` | 青铜工坊 | `{"wood":20,"stone":30}` | plains, grassland, hills | 0 | `{job_bonus:{"stonecutter":0.2}}` |
| `city` | 城市 | `{"wood":40,"stone":50}` | plains, grassland | 1 | `{housing:20, growth_bonus:0.02, storage:{"food":100}}` |
| `road` | 道路 | `{"wood":5,"stone":5}` | plains, grassland, hills | 0 | `{}`，并带字段 `"road": true` |
| `market` | 集市 | `{"wood":20,"stone":10}` | plains, grassland | 0 | `{trade_bonus:0.25}` |

`road` 的 `"road": true` 是建筑字段，不是效果键；`Rules.road_cells` 用它识别道路格，避免硬编码建筑 id。

### 3.4 事件（`data/events.json`，新增 1 项）

| id | 中文名 | chance | requires_tech | effects |
|---|---|---|---|---|
| `trade_caravan` | 商队来访 | 0.03 | `trade` | `{resources:{"food":20,"wood":10}}` |

### 3.5 伟人（`data/great_people.json`，新增 2 项）

| id | 中文名 | unlock_tech | effects | 说明 |
|---|---|---|---|---|
| `architect` | 建筑师 | `great_people` | `{housing:5, growth_bonus:0.01}` | 设计城市与道路，住房与人口增长提高 |
| `merchant` | 商人 | `trade` | `{trade_bonus:0.5}` | 组织聚落间贸易，贸易收益提高 |

### 3.6 不变的数据

`data/jobs.json`、`data/terrain.json` 不变；不新增职业、地形、资源。

## 4. 新机制精确规则

### 4.1 多聚落

- `Game.settlements` 是 `Array`，每项为 `{"id": String, "x": int, "y": int}`。开局只有一项 `{"id":"home", ...}`，中心为 `territory_center`。
- `Game.territory_center` 仍保留为起始聚落中心（镜头与旧代码兼容）。
- `Rules.territory_cells(g)` 返回所有聚落领地的并集：对每个聚落中心，取 `map.cells_in_radius(center, territory_radius(g))`，去重。`territory_radius(g)` 仍是 `2 + sum(territory_radius)`，对所有聚落生效。
- 职业工作上限按并集内对应地形格数合计（`Rules.job_capacity` 不变，只换领地集合）。
- `Rules.settlement_limit(g) = 1 + int(sum_effect(g, "settlement_limit"))`。
- `Actions.found_settlement(g, cell)`：
  - 若 `g.settlements.size() >= Rules.settlement_limit(g)` → `"聚落数量已达上限"`。
  - 地块必须在界内、是陆地、无建筑。
  - 与每个已有聚落中心的六边形距离必须**恰好为 4**（保证两个半径 2 的领地在中点重叠，道路可连通）→ 否则 `"新聚落必须距已有聚落恰好 4 格"`。
  - 成本取 `Rules.sum_effect_entry(g, "settlement_cost", "wood")` 与 `"stone"`；不足 → `"资源不足"`。
  - 扣除资源，追加 `{"id":"settlement_<n>", "x":cell.x, "y":cell.y}`，写日志。
- 人口、职业、仓储仍是全局；聚落不单独拥有工人或库存。

### 4.2 道路连通

- `Rules.road_cells(g)` 返回 `Dictionary`，键为所有 `g.data.buildings[b["id"]].get("road", false)` 为真的建筑所在格。
- `Rules.road_connected(g, a, b)`：从聚落中心 `a` 出发，在六边形相邻格上做 BFS；起点 `a` 与终点 `b` 可通行，中间格必须是道路格。到达 `b` 即连通。
- `Rules.connected_settlement_pairs(g)`：对所有无序聚落对 `(i,j)` 调用 `road_connected`，返回连通对数。
- `Rules.road_path(g, a, b)`：在界内格上做 BFS，返回从 `a` 到 `b` 的最短格路径（含两端）；无路径返回空数组。机器人用它逐格铺路；`Actions.build` 仍会校验地块在领地内。

### 4.3 贸易收入

- `Rules.trade_income(g)`：
  - `pairs = connected_settlement_pairs(g)`
  - `mult = 1.0 + sum_effect(g, "trade_bonus")`
  - 返回 `{"food": pairs * 2.0 * mult, "wood": pairs * 1.0 * mult}`
- 贸易收入在 `Rules.production_per_tick` 中计入，并由 `Simulation._produce` 加到资源；随后 `_clamp_resources` 按仓储上限裁剪。
- `trade_bonus` 来源：科技「贸易」+0.5；每座集市 +0.25；伟人「商人」+0.5。效果可叠加。

### 4.4 伟人

- `data/great_people.json` 每项有 `id`、`name`、`unlock_tech`、`effects`、`desc`。
- `GameData` 加载为 `great_people` 字典与 `great_people_order`；校验 `unlock_tech` 必须是已知科技，`effects.job_bonus`/`job_capacity_bonus` 中的职业必须是已知职业。
- `Game.great_people` 是 `Array[String]`，保存与读取；旧存档缺失时默认为空。
- `Simulation._unlock_completed` 在科技解锁后，遍历 `great_people_order`：若该项的 `unlock_tech == tech_id` 且尚未加入，则加入 `g.great_people` 并写日志 `【伟人】...`。
- `Rules.sum_effect` 与 `sum_effect_entry` 除科技、建筑外，也汇总 `g.great_people` 的效果。
- 伟人是全局独特人物，不是可分配职业，不占人口。

### 4.5 青铜时代与胜利

- `data/eras.json`：`agricultural.advance_tech = "writing"`，`bronze.advance_tech = "bronze_city"`，`victory_tech = "bronze_city"`。
- `Simulation._unlock_completed` 的现有逻辑即可完成：解锁「文字」→ 进入 `bronze`；解锁「青铜城市」→ `victory = true`。
- 胜利后 `Simulation.tick` 不再推进时间（现有行为）。
- UI 胜利文案改为「青铜城市」；M1.5 的「文字」胜利文案作为历史不再使用。

### 4.6 机器人适配

- `AutoPlayer.play_turn` 顺序：`_choose_research` → `_balance_jobs` → `_found_settlements` → `_build`。
- `_found_settlements`：当 `Rules.settlement_limit(g) > g.settlements.size()` 时，扫描界内陆地块，找第一个满足 `Actions.found_settlement` 校验的格；失败则跳过。
- `_build` 顺序追加 `road`、`market`、`city`、`bronze_workshop`。道路优先：对每对尚未连通的聚落，用 `Rules.road_path` 的最短路径逐格铺路（每回合铺一格）；路径格若不在领地内则跳过。
- `expand`：建造顺序追加 `road`、`market`、`city`；研究顺序追加 `settlement`、`roads`、`city`、`trade`、`great_people`、`bronze_city`（在原有顺序之后）。
- `hoard`：建造顺序追加 `market`、`city`；研究顺序追加 `trade`、`great_people`、`bronze_city`。
- `random`：合法指令集合加入 `found_settlement`（随机合法地块）与 `road`/`market`/`city` 建造；仍只用 `Actions.*` 与独立 RNG。
- 机器人可硬编码科技/建筑 id（AGENTS §5.6 的例外）；`Rules` 不硬编码。

### 4.7 UI

- `MapView`：对每个聚落画领地填充与外边界；聚落中心画大圆点；道路格画深灰色六边形，并对相邻道路格画连线；建筑图标沿用现有颜色表，新增建筑给颜色。
- `TopBar`：状态栏增加「聚落 N」与「贸易 +X 食物/+Y 木材」；`_next_goal` 在无科技可研究时，若聚落上限未满则提示「建立聚落」，否则再提示建造。
- `BuildPanel`：自动列出新建筑（由 `data.buildings` 驱动，无需改代码）。
- 新增 `SettlementsPanel`（代码构建，不新建 `.tscn`）：显示聚落列表与上限，提供「建立聚落」按钮；点击后进入放置模式，下一次地图点击调用 `Actions.found_settlement`。
- `Main`：增加「聚落」标签页；胜利对话框文案改为「青铜城市」。
- 所有 UI 仍用代码绘制，不引入素材。

### 4.8 自动试玩工具

- 每局记录新增：聚落数量、道路格数、连通聚落对数、贸易收入、伟人列表。
- 不变量新增：`settlements.size() >= 1`；`great_people` 无重复；其余不变量不变。
- Q4 阈值改为 `min(0.80, 2.0 / 时代数)`；M2 有 3 个时代，即 `≤ 0.667`。
- Q9 阈值改为 M2 阶段 `15–30 分钟`（理由见 §7 与 ADR-0006）。
- 报告仍输出每策略汇总表、Q1–Q9 对照表、违例明细。

### 4.9 新增效果键（同步更新 GDD §6 白名单）

| 键 | 出现在 | 类型 | 含义 |
|---|---|---|---|
| `settlement_limit` | 科技 | 整数 | 聚落上限 + |
| `settlement_cost` | 科技 | `{资源: 数值}` | 建立新聚落的资源成本 |
| `trade_bonus` | 科技/建筑/伟人 | 数值 | 贸易收入 ×(1+和) |

`road` 是建筑字段，不是效果键。

## 5. 验收指标（引用 AUTONOMOUS §6）

| 编号 | 指标 | 阈值 | 本 SPEC 预期（原型实测） | 达标 |
|---|---|---|---|---|
| Q1 | `balanced` 胜率（本里程碑胜利 = 青铜城市） | 100% | 10/10 | ✅ |
| Q2 | `random` 崩溃或不变量违例 | 0 | 0 | ✅ |
| Q3 | 相邻科技解锁最大回合数（`balanced`，种子 1–10 取最大） | ≤ 25 | 24 | ✅ |
| Q4 | 任一时代占总回合数比例（`balanced`） | ≤ min(80%, 2÷时代数) = 0.667 | 0.53 | ✅ |
| Q5 | 饥荒：`balanced` 每局次数；`expand` 经历饥荒种子比例 | `balanced` ≤3；`expand` ≥50% | 0；70% | ✅ |
| Q6 | 最快策略回合数 ÷ `balanced` 回合数 | ≥ 0.6 | 1.0 | ✅ |
| Q7 | 至少 2 种策略能通关 | 是 | 4 种 | ✅ |
| Q8 | 灵感触发科技数 ÷ 有灵感定义科技数（`balanced`） | ≥ 60% | 0.92 | ✅ |
| Q9 | 人类预计时长 = `balanced` 回合数 × `SECONDS_PER_TICK` × 2 | M2 阶段 15–30 分钟（调整，ADR-0006） | 15.4–20.3 分钟 | ✅ |

Q9 调整理由：M2 有 3 个时代、7 项青铜科技，原型 `balanced` 回合数 307–405，按公式为 15.4–20.3 分钟；15–30 分钟给实现与人类差异留出余量。Q4 未调整，公式随时代数自动收紧。

## 6. 任务清单（11 个，≤12）

| # | 任务 | 文件 | 依赖 |
|---|---|---|---|
| T01 | 青铜数据 | `data/eras.json`、`data/techs.json`、`data/buildings.json`、`data/events.json`、`data/great_people.json` | — |
| T02 | `GameData` 伟人加载与校验 | `src/core/game_data.gd`、`tests/unit/test_game_data.gd` | T01 |
| T03 | 多聚落状态与领地 | `src/core/game.gd`、`src/core/rules.gd`、`src/core/actions.gd`、`tests/unit/test_game.gd`、`tests/unit/test_rules_actions.gd` | T02 |
| T04 | 道路连通 | `src/core/rules.gd`、`tests/unit/test_roads.gd` | T03 |
| T05 | 贸易收入 | `src/core/rules.gd`、`src/core/simulation.gd`、`tests/unit/test_trade.gd` | T04 |
| T06 | 伟人 | `src/core/game.gd`、`src/core/rules.gd`、`src/core/simulation.gd`、`tests/unit/test_great_people.gd` | T05 |
| T07 | 青铜胜利与既有测试 | `tests/unit/test_simulation.gd`（只改胜利/时代断言；若规划者要求 2–6 文件，可把 `src/ui/main.gd` 胜利文案并入 T09） | T01 |
| T08 | 机器人适配 | `src/core/auto_player.gd`、`src/core/bots/expand_bot.gd`、`src/core/bots/hoard_bot.gd`、`src/core/bots/random_bot.gd`、`tests/unit/test_bots.gd` | T03–T06 |
| T09 | UI 多聚落/道路/伟人 | `src/ui/main.gd`、`src/ui/map_view.gd`、`src/ui/top_bar.gd`、`src/ui/settlements_panel.gd`、`tests/unit/test_ui_panels.gd` | T03–T06 |
| T10 | 试玩工具 M2 指标 | `tools/playtest.gd`、`tests/unit/test_playtest.gd` | T08 |
| T11 | 全量验证（无代码） | 运行 `bash scripts/test.sh`、`bash scripts/smoke.sh`、`godot --headless ... playtest.gd -- --seeds=1-10 --out=docs/playtests/m2-1.md` | T10 |

PLAYTEST 阶段由试玩者运行 T10 工具并把报告写入 `docs/playtests/m2-1.md`；T11 是编排者/试玩者的验收运行，不新增代码。

## 7. 数值推导依据

以下数值来自 `/tmp/civg-m2-proto` 原型：用现有代码 + 只改 `data/eras.json`、`data/techs.json`、`data/buildings.json`，运行 `tools/playtest.gd` 与临时校准脚本，种子 1–10。原型**未实现**聚落、道路、贸易、伟人，因此只用于校准科技花费/灵感与回合数。

- 青铜科技花费：`settlement` 700、`bronze_working` 900、`roads` 800、`city` 1100、`trade` 1000、`great_people` 1200、`bronze_city` 1000。
- `bronze_city` 的灵感 `stone_total` 阈值 600、bonus 0.7，使相邻科技最大间隔从 34 降到 24；这是 Q3 ≤25 的关键校准。
- 原型 `balanced` 种子 1–10 回合数：342、335、356、334、392、307、319、368、405、312；种子 1–5 为 342/335/356/334/392，均在 `test_balance` 的 [250,1500] 内。
- 原型 Q3 最大间隔 24（种子 3，`spear`）；Q4 最大时代占比 0.53；Q5 `balanced` 0、`expand` 70%；Q8 0.92；Q9 15.4–20.3 分钟。
- 实现聚落后，贸易收入与伟人可能略微加快知识/人口增长；PLAYTEST 必须复核 Q3/Q9。若不达标，按 AUTONOMOUS §4.5 FIX-PLAN 只调 JSON 数值，不改 `test_balance` 上下限。

## 8. 风险

1. **最高风险：Q3 只有 1 回合余量（原型 24，阈值 25）。** 实际机器人加入铺路/建城/伟人后，若研究节奏变慢或某个青铜科技间隔变大，Q3 会超 25。缓解：先按原型数值实现；PLAYTEST 若超限，优先降低 `bronze_city` 花费或提高其灵感 bonus，必要时调整 `trade`/`great_people` 花费。
2. **Q9 下限可能低于 15 分钟。** 贸易收入与伟人可能加快人口/知识增长，使 `balanced` 回合数低于 307。若 PLAYTEST 低于 15，按 FIX-PLAN 提高青铜科技花费，而不是放宽阈值。
3. **多聚落存档兼容。** 旧存档没有 `settlements`/`great_people`；`Game.from_dict` 必须默认生成 `home` 聚落并空伟人列表，否则旧存档读取失败。T03/T06 要测试。
4. **道路连通与机器人铺路。** 若聚落距离不是恰好 4，领地不重叠，道路无法在领地内连通，贸易收入为 0。`Actions.found_settlement` 的「恰好 4」与 `Rules.road_path` 必须一致；PLAYTEST 要记录连通对数。
5. **新效果键校验。** `settlement_limit`、`settlement_cost`、`trade_bonus` 若不在 `GameData` 校验或 `Rules` 汇总中，未知引用会静默通过。T02/T03/T05 要覆盖。
6. **`road` 识别不能硬编码。** `Rules.road_cells` 必须用建筑字段 `"road": true`，不能写 `b["id"] == "road"`（AGENTS §5.6）。
7. **`test_balance` 下限 250。** 若实际回合数低于 250，说明数值过易；按 FIX-PLAN 调 JSON，不改 `MIN_TICKS`/`MAX_TICKS`。
8. **既有测试硬编码。** `tests/unit/test_simulation.gd` 的 `test_victory_on_writing_stops_time` 必须改为 `bronze_city`；这是任务文件明确要求的测试修改，不违反 AGENTS §5.1。
9. **UI 新面板。** `SettlementsPanel` 必须用代码构建，不新建 `.tscn`；冒烟测试要覆盖。
10. **随机机器人。** 新增 `found_settlement` 指令后，必须仍用独立 RNG、只用 `Actions.*`，否则 Q2 可能违例。

## 9. 与 GDD 支柱 / 明确不做

- P1 看得见的成长：多聚落领地、道路、城市建筑在地图上可见。
- P2 科技靠做出来：青铜科技均有累计伐木/采石/长老知识灵感。
- P3 有代价的选择：聚落选址（距已有聚落恰好 4、消耗木石）、道路与建筑争地块、贸易需要连通。
- P4 短目标链：`TopBar` 的下一步提示覆盖研究、建聚落、建造。
- 不做：按聚落拆分人口/职业、战争、多文明 AI、外部素材、音效、新 `.tscn`/`.tres`、M3+ 内容。

## 10. 需要负责人决定的事

无。
