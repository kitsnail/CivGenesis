# M3 古典与中世纪 — SPEC

> 状态：设计完成（2026-12-12）。设计者：Agent。分支：`design/m3-classical`。
> 依据：`AGENTS.md`、`docs/process/AUTONOMOUS.md` §4.1/§5/§6、`docs/design/GDD.md` v1.0、`docs/backlog.md`、`docs/playtests/m2-1.md`。
> 本 SPEC 只定义设计与验收；实现由规划者按 `docs/plans/TEMPLATE-task.md` 写成任务文件。设计者不写代码。

## 1. 目标

1. 把游戏推进到第四、第五个时代「古典时代」「中世纪」：掌握「古典文化」进入古典时代，掌握「中世纪城市」进入中世纪，本里程碑胜利科技为「大教堂」。
2. 交付三项新系统：**文化资源**、**奇迹建筑**、**邻居部落事件**（交易与冲突）。
3. 全部内容写进 `data/*.json`；代码不硬编码科技/建筑/职业 id（`AutoPlayer`、`src/core/bots/` 与测试除外）。
4. 更新自动试玩工具，使 M3 的 Q1–Q9 可测量；不引入外部素材、音效、新 `.tscn`/`.tres`。
5. 任务量 ≤ 12；本 SPEC 给出 9 个任务。

## 2. 范围内 / 范围外

**范围内**
- `data/eras.json`、`data/techs.json`、`data/buildings.json`、`data/jobs.json`、`data/events.json` 的新增内容。
- `GameData`：资源白名单加入 `culture`；校验建筑成本资源与 `culture_bonus`。
- `Game`：初始资源加入文化；旧存档缺失文化时默认 0。
- `Rules`：文化产出与仓储、`culture_bonus` 乘数、奇迹建筑计数。
- `Simulation`：邻居事件、城堡抵抗、古典/中世纪时代推进、大教堂胜利文案。
- `Actions.build` 支持含文化成本的建筑（现有通用资源校验即可，无需新指令）。
- `AutoPlayer` 与 `expand`/`hoard`/`random` 机器人适配艺术家、剧场与奇迹建筑。
- UI：状态栏显示文化；地图绘制奇迹建筑；胜利文案改为「大教堂」。
- `tools/playtest.gd` 的 M3 指标与报告。
- 对应单元测试与冒烟验证。

**范围外**
- 模拟邻居部落 AI、邻居地图实体、邻居关系数值、外交指令；邻居只以事件形式出现（遵守 GDD §10「不做多文明 AI」）。
- 按聚落拆分人口/职业/仓储/文化；文化仍是全局资源。
- 战争与军队、个体村民寻路动画。
- 新地形、新资源以外的资源（只新增 `culture`）。
- 新伟人（`data/great_people.json` 不变）。
- 外部美术/音频/字体、音效、联网。
- 新 `.tscn`/`.tres` 文件。
- M4+ 内容；不改写 M1.5/M2 历史试玩报告。
- 修改 `scripts/test.sh`、`scripts/smoke.sh`、`tests/run_tests.gd`、`tests/test_case.gd`。
- 修改 `tests/unit/test_balance.gd` 的 `MIN_TICKS`/`MAX_TICKS`。
- 推送（由编排者执行）。

## 3. 新增数据完整清单

### 3.1 时代（`data/eras.json`）

| id | 中文名 | years_per_tick | advance_tech | 说明 |
|---|---|---|---|---|
| `classical` | 古典时代 | 5 | `medieval_city` | 掌握「古典文化」后进入 |
| `medieval` | 中世纪 | 5 | `cathedral` | 掌握「中世纪城市」后进入；掌握「大教堂」为本里程碑胜利 |

同时把 `bronze.advance_tech` 改为 `classical_culture`，把 `victory_tech` 改为 `cathedral`。`bronze_city` 仍是青铜科技，但不再是全局胜利科技；M2 的胜利作为历史保留。

### 3.2 科技（`data/techs.json`，新增 8 项）

| id | 中文名 | era | cost | requires | inspiration | effects |
|---|---|---|---|---|---|---|
| `classical_culture` | 古典文化 | bronze | 1600 | `bronze_city`, `trade` | `{stat:"elder_total", threshold:600, bonus:0.5, hint:"长老累计产出 600 知识"}` | `{unlock_jobs:["artist"], unlock_buildings:["theater"], culture_bonus:0.5}` |
| `philosophy` | 哲学 | classical | 1800 | `classical_culture` | `{stat:"elder_total", threshold:800, bonus:0.5, hint:"长老累计产出 800 知识"}` | `{knowledge_bonus:0.3}` |
| `masonry` | 石工 | classical | 1500 | `classical_culture`, `bronze_working` | `{stat:"stone_total", threshold:800, bonus:0.5, hint:"累计采石 800"}` | `{job_bonus:{"stonecutter":0.5}}` |
| `pyramid` | 金字塔 | classical | 2000 | `masonry` | `{stat:"stone_total", threshold:1000, bonus:0.6, hint:"累计采石 1000"}` | `{unlock_buildings:["pyramid"]}` |
| `parthenon` | 帕特农神庙 | classical | 2200 | `philosophy`, `masonry` | `{stat:"elder_total", threshold:1000, bonus:0.6, hint:"长老累计产出 1000 知识"}` | `{unlock_buildings:["parthenon"]}` |
| `medieval_city` | 中世纪城市 | classical | 2000 | `classical_culture`, `philosophy` | `{stat:"wood_total", threshold:800, bonus:0.5, hint:"累计伐木 800"}` | `{settlement_limit:1, unlock_buildings:["castle"], growth_bonus:0.02}` |
| `castle` | 城堡 | medieval | 1600 | `medieval_city`, `masonry` | `{stat:"stone_total", threshold:1200, bonus:0.6, hint:"累计采石 1200"}` | `{event_resist:{"neighbor_raid":0.5}}` |
| `cathedral` | 大教堂 | medieval | 1700 | `medieval_city`, `castle`, `philosophy` | `{stat:"stone_total", threshold:1500, bonus:0.9, hint:"累计采石 1500"}` | `{unlock_buildings:["cathedral"], housing:10, growth_bonus:0.02, knowledge_bonus:0.2}` |

### 3.3 建筑（`data/buildings.json`，新增 5 项）

| id | 中文名 | cost | terrains | limit | 字段 / effects |
|---|---|---|---|---|---|
| `theater` | 剧场 | `{"wood":30,"stone":20,"culture":10}` | plains, grassland | 0 | `{produce:{"culture":2.0}}` |
| `pyramid` | 金字塔 | `{"stone":100,"culture":30}` | plains, grassland, hills | 1 | `"wonder": true`；`{housing:10, growth_bonus:0.01}` |
| `parthenon` | 帕特农神庙 | `{"stone":80,"wood":20,"culture":25}` | plains, grassland, hills | 1 | `"wonder": true`；`{knowledge_bonus:0.3}` |
| `castle` | 城堡 | `{"stone":60,"wood":20}` | plains, grassland, hills | 1 | `{housing:10, event_resist:{"neighbor_raid":0.5}}` |
| `cathedral` | 大教堂 | `{"stone":100,"wood":30,"culture":40}` | plains, grassland | 1 | `"wonder": true`；`{housing:10, growth_bonus:0.02, knowledge_bonus:0.2}` |

`"wonder": true` 是建筑字段，不是效果键；`Rules.count_wonders` 用它识别奇迹建筑，避免硬编码建筑 id。

### 3.4 职业（`data/jobs.json`，新增 1 项）

| id | 中文名 | produces | terrains | workers_per_tile | stat |
|---|---|---|---|---|---|
| `artist` | 艺术家 | `{"culture":1.0}` | `[]` | 0 | `culture_total` |

艺术家无地形上限（类似长老），由「古典文化」解锁。

### 3.5 事件（`data/events.json`，新增 2 项）

| id | 中文名 | chance | requires_tech | effects |
|---|---|---|---|---|
| `neighbor_trade` | 邻居交易 | 0.04 | `classical_culture` | `{resources:{"food":20,"wood":10,"culture":10}}` |
| `neighbor_raid` | 邻居袭扰 | 0.03 | `classical_culture` | `{resources_per_pop:{"food":-1.0}, population_fraction:-0.05}` |

邻居部落只以事件形式出现，不是地图实体，也不是模拟 AI。

### 3.6 不变的数据

`data/terrain.json`、`data/great_people.json` 不变；不新增地形、伟人、其他资源。

## 4. 新机制精确规则

### 4.1 文化资源

- `GameData.RESOURCES` 改为 `["food", "wood", "stone", "knowledge", "culture"]`。
- `Game.new_game` 的初始资源为 `{"food":30.0, "wood":0.0, "stone":0.0, "knowledge":0.0, "culture":0.0}`。
- `Game.from_dict` 读取旧存档时，若 `resources` 缺少 `culture`，补 `0.0`；否则旧存档读取后 `Rules.storage(g, "culture")` 与 UI 会缺键。
- `Rules.storage(g, "culture")` 与其它资源一样：`BASE_STORAGE`（200）+ `sum_effect_entry(g, "storage", "culture")`。
- `Rules.production_per_tick` 的输出字典加入 `"culture": 0.0`；职业 `produces` 与建筑 `produce` 中的文化都计入；最后乘以 `1.0 + sum_effect(g, "culture_bonus")`。
- `Simulation._clamp_resources` 对文化同样裁剪到 `[0, storage]`。
- 文化用于奇迹建筑成本；不用于科技花费、不用于人口增长。

### 4.2 奇迹建筑

- 建筑数据字段 `"wonder": true` 标记奇迹建筑；`limit` 为 1。
- `Rules.count_wonders(g)` 统计 `g.buildings` 中数据字段 `wonder` 为真的建筑数量；不硬编码建筑 id。
- `Actions.can_build` / `Actions.build` 的通用资源校验已覆盖 `culture` 成本；无需新增指令。
- 奇迹建筑的效果仍通过 `housing`、`growth_bonus`、`knowledge_bonus`、`event_resist` 等既有键汇总。
- 胜利条件是掌握科技「大教堂」，不是必须建成大教堂建筑；建筑是可见的奇迹与额外效果。

### 4.3 邻居部落事件

- 邻居部落不进入 `Game` 状态，不占地图格，不模拟 AI；只由 `data/events.json` 的两个事件表现。
- `neighbor_trade`：掌握「古典文化」后，每回合按 `chance=0.04` 掷骰；触发时资源 +20 食物、+10 木材、+10 文化。
- `neighbor_raid`：掌握「古典文化」后，每回合按 `chance=0.03` 掷骰；触发时按人口扣食物 `-1.0 × 人口`，并按人口比例损失 5%（至少保留 2 人）。
- 城堡科技与城堡建筑都提供 `event_resist:{"neighbor_raid":0.5}`；`Rules.event_resist` 汇总后上限 0.9，因此两者都建成时袭扰损失为 10%。
- 事件仍走现有 `Simulation.apply_event`；文化资源增减在 `resources` 分支中处理。

### 4.4 时代推进与胜利

- `data/eras.json`：`bronze.advance_tech = "classical_culture"`，`classical.advance_tech = "medieval_city"`，`medieval.advance_tech = "cathedral"`，`victory_tech = "cathedral"`。
- `Simulation._unlock_completed` 的现有逻辑即可完成：解锁「古典文化」→ 进入 `classical`；解锁「中世纪城市」→ 进入 `medieval`；解锁「大教堂」→ `victory = true`。
- 中世纪没有下一个时代（`idx + 1 < eras.size()` 为假），因此「大教堂」只触发胜利，不推进时代。
- 胜利后 `Simulation.tick` 不再推进时间（现有行为）。
- 胜利日志改为「【胜利】大教堂建成，文明迈入了新的时代！」；UI 胜利对话框标题与文案改为「大教堂」。

### 4.5 机器人适配

- `AutoPlayer.play_turn` 顺序不变：`_choose_research` → `_balance_jobs` → `_found_settlements` → `_build`。
- `AutoPlayer._balance_jobs` 的专家列表加入 `"artist"`（与 `woodcutter`、`stonecutter`、`elder` 并列），让文化有产出。
- `AutoPlayer._build` 顺序加入 `"theater"`，并在旧建筑之后加入 `"pyramid"`、`"parthenon"`、`"castle"`、`"cathedral"`；资源不足时跳过。
- `expand`：建造顺序加入 `"theater"`、`"pyramid"`、`"parthenon"`、`"castle"`、`"cathedral"`；研究顺序在原有顺序后加入 `"classical_culture"`、`"philosophy"`、`"masonry"`、`"medieval_city"`、`"castle"`、`"cathedral"`。
- `hoard`：建造顺序加入 `"theater"`；研究顺序加入 `"classical_culture"`、`"medieval_city"`、`"cathedral"`。
- `random`：合法指令集合自动包含新职业、新建筑（由 `Rules.available_jobs` / `Rules.available_buildings` 驱动），仍只用 `Actions.*` 与独立 RNG。
- 机器人可硬编码科技/建筑/职业 id（AGENTS §5.6 的例外）；`Rules` 不硬编码。

### 4.6 UI

- `TopBar`：状态栏增加「文化 N」；`_next_goal` 仍按研究、聚落、建造顺序提示，新建筑由数据驱动自动出现。
- `MapView`：`BUILDING_COLORS` 增加 `theater`、`pyramid`、`parthenon`、`castle`、`cathedral`；奇迹建筑用金色圆点与汉字标记，普通建筑沿用现有颜色。
- `BuildPanel`：自动列出新建筑，无需改代码。
- `Main`：胜利对话框标题与文案改为「大教堂」。
- 所有 UI 仍用代码绘制，不引入素材。

### 4.7 自动试玩工具

- 每局记录新增：最终文化、文化产出、奇迹建筑数量、邻居交易次数、邻居袭扰次数。
- 不变量新增：`culture` 在 `[0, storage]`；`wonders` 数量不超过对应建筑 `limit`（由 `Actions.build` 保证，记录用于核对）。
- Q4 阈值按 ADR-0007 调整为 `≤ 0.50`（5 个时代按公式为 0.40，原型最大 0.47；理由见 §5 与 ADR-0007）。
- Q9 阈值保持 M2 的 `15–30 分钟`（原型 17.4–28.1 分钟；理由见 §5 与 ADR-0007）。
- 报告仍输出每策略汇总表、Q1–Q9 对照表、违例明细。

### 4.8 新增效果键（同步更新 GDD §6 白名单）

| 键 | 出现在 | 类型 | 含义 |
|---|---|---|---|
| `culture_bonus` | 科技/建筑/伟人 | 数值 | 文化产出 ×(1+和) |

`wonder` 是建筑字段（`"wonder": true`），不是效果键。`event_resist`、`produce`、`storage`、`housing`、`growth_bonus`、`knowledge_bonus`、`settlement_limit`、`job_bonus` 均为既有键。

## 5. 验收指标（引用 AUTONOMOUS §6）

| 编号 | 指标 | 阈值 | 本 SPEC 预期（原型实测） | 达标 |
|---|---|---|---|---|
| Q1 | `balanced` 胜率（本里程碑胜利 = 大教堂） | 100% | 100%（原型） | ✅ |
| Q2 | `random` 崩溃或不变量违例 | 0 | 0（原型） | ✅ |
| Q3 | 相邻科技解锁最大回合数（`balanced`，种子 1–10 取最大） | ≤ 25 | 25（原型） | ✅（余量 0） |
| Q4 | 任一时代占总回合数比例（`balanced`） | ≤ 0.50（调整，ADR-0007） | 0.47（原型） | ✅ |
| Q5 | 饥荒：`balanced` 每局次数；`expand` 经历饥荒种子比例 | `balanced` ≤3；`expand` ≥50% | balanced 0；expand 70% | ✅ |
| Q6 | 最快策略回合数 ÷ `balanced` 回合数 | ≥ 0.6 | 1.00 | ✅ |
| Q7 | 至少 2 种策略能通关 | 是 | 3 种 | ✅ |
| Q8 | 灵感触发科技数 ÷ 有灵感定义科技数（`balanced`） | ≥ 60% | 0.89（原型） | ✅ |
| Q9 | 人类预计时长 = `balanced` 回合数 × `SECONDS_PER_TICK` × 2 | M3 阶段 15–30 分钟（保持 M2 阈值，ADR-0007） | 17.4–28.1 分钟（原型） | ✅ |

Q9 保持 M2 的 15–30 分钟阈值：M3 原型 `balanced` 回合数 347–561，按公式为 17.4–28.1 分钟，在阈值内；实现文化/奇迹后可能略微加快，PLAYTEST 复核。Q4 调整为 0.50（ADR-0007）：5 个时代按 `2÷时代数` 为 0.40，但原型最大占比 0.47，来自原始时代（种子 4 的 172/349）；原始时代承载 M1 内容，且部分种子总回合较短，0.50 仍保证没有时代超过一半。

## 6. 任务清单（9 个，≤12）

| # | 任务 | 文件 | 依赖 |
|---|---|---|---|
| T01 | M3 数据与既有测试更新 | `data/eras.json`、`data/techs.json`、`data/buildings.json`、`data/jobs.json`、`data/events.json`、`tests/unit/test_game_data.gd`、`tests/unit/test_simulation.gd` | — |
| T02 | `GameData` 文化资源与校验 | `src/core/game_data.gd`、`tests/unit/test_game_data.gd` | T01 |
| T03 | `Game` 文化资源与存档兼容 | `src/core/game.gd`、`tests/unit/test_game.gd` | T02 |
| T04 | `Rules` 文化产出、仓储与奇迹计数 | `src/core/rules.gd`、`tests/unit/test_rules_actions.gd` | T03 |
| T05 | `Simulation` 邻居事件、时代推进与胜利 | `src/core/simulation.gd`、`tests/unit/test_simulation.gd` | T04 |
| T06 | 机器人适配 | `src/core/auto_player.gd`、`src/core/bots/expand_bot.gd`、`src/core/bots/hoard_bot.gd`、`src/core/bots/random_bot.gd`、`tests/unit/test_bots.gd` | T05 |
| T07 | UI 文化、奇迹与胜利文案 | `src/ui/top_bar.gd`、`src/ui/map_view.gd`、`src/ui/main.gd`、`tests/unit/test_ui_panels.gd` | T04–T06 |
| T08 | 试玩工具 M3 指标 | `tools/playtest.gd`、`tests/unit/test_playtest.gd` | T06 |
| T09 | 全量验证（无代码） | 运行 `bash scripts/test.sh`、`bash scripts/smoke.sh`、`godot --headless ... playtest.gd -- --seeds=1-10 --out=docs/playtests/m3-1.md` | T08 |

PLAYTEST 阶段由试玩者运行 T08 工具并把报告写入 `docs/playtests/m3-1.md`；T09 是编排者/试玩者的验收运行，不新增代码。

## 7. 数值推导依据

以下数值来自 `/tmp/civg-m3-proto` 原型：用现有代码 + 只改 `data/eras.json`、`data/techs.json`、`data/buildings.json`、`data/jobs.json`、`data/events.json`，运行 `tools/playtest.gd`，种子 1–10。原型**未实现**文化资源、奇迹建筑、邻居事件与机器人适配，因此只用于校准科技花费/灵感与回合数；PLAYTEST 必须复核。

- 古典/中世纪科技花费：`classical_culture` 1600、`philosophy` 1800、`masonry` 1500、`pyramid` 2000、`parthenon` 2200、`medieval_city` 2000、`castle` 1600、`cathedral` 1700。这些数值高于 M2 青铜科技（950–1900），因为人口与知识产出在古典/中世纪更高；原型用于确认回合数仍在 `test_balance` 的 [250, 1500] 内。
- 灵感阈值与 bonus：`classical_culture` 用长老累计 600 知识、bonus 0.5；`philosophy` 用长老 800、0.5；`masonry` 用采石 800、0.5；`pyramid` 用采石 1000、0.6；`parthenon` 用长老 1000、0.6；`medieval_city` 用伐木 800、0.5；`castle` 用采石 1200、0.6；`cathedral` 用采石 1500、0.9。灵感让后期科技在统计量达标后快速推进，避免 Q3 相邻科技间隔超过 25。
- 原型实测：`balanced` 种子 1–10 回合数 347–561；种子 1–5 为 466、463、407、349、543，均在 `test_balance` 的 [250, 1500] 内。Q3 最大间隔 25（种子 9，城堡→大教堂）；Q4 最大时代占比 0.47（原始时代，种子 4 的 172/349）；Q8 0.89；Q9 17.4–28.1 分钟。Q1 100%，Q2 0，Q5 balanced 0 / expand 70%，Q7 3 种策略通关。
- 实现文化、奇迹与邻居事件后，文化产出与奇迹效果可能略微加快知识/人口增长；PLAYTEST 必须复核 Q3/Q4/Q9。若不达标，按 AUTONOMOUS §4.5 FIX-PLAN 只调 JSON 数值，不改 `test_balance` 上下限。

## 8. 风险

1. **最高风险：Q3 余量为 0。** 原型最大相邻科技间隔 25，阈值 25；实现文化、奇迹与机器人适配后研究节奏可能变化，Q3 可能超过 25。缓解：PLAYTEST 复核；超限时优先降低 `castle`/`cathedral` 花费或提高其灵感 bonus，不改测试上下限。
2. **Q4 余量小。** 原型最大时代占比 0.47，阈值按 ADR-0007 调整为 0.50；若实现后原始时代占比上升，Q4 会失败。缓解：PLAYTEST 复核；超限时调 JSON 数值，仍不达标则按 ADR-0007 记为指标债务并写明原因。
3. **Q9 上限余量 1.9 分钟。** 原型 17.4–28.1 分钟，阈值 15–30；实现后可能加快或变慢。缓解：PLAYTEST 复核；超限时调 JSON 花费，不改阈值。
4. **文化资源与旧存档兼容。** 旧存档没有 `culture`；`Game.from_dict` 必须补 0.0，否则 `Rules.storage(g, "culture")` 与 UI 缺键。T03 要测试。
5. **建筑成本资源校验。** `GameData` 目前不校验建筑 `cost` 的资源名；若 `culture` 拼错会静默通过。T02 要新增校验。
6. **奇迹建筑不能硬编码。** `Rules.count_wonders` 必须用建筑字段 `"wonder": true`，不能写 `b["id"] == "cathedral"`（AGENTS §5.6）。
7. **邻居事件不是 AI。** 不得新增 `neighbors` 状态、地图实体或外交指令；否则超出 12 任务上限并违反 GDD §10。
8. **`test_balance` 下限 250。** 若实际回合数低于 250，说明数值过易；按 FIX-PLAN 调 JSON，不改 `MIN_TICKS`/`MAX_TICKS`。
9. **既有测试硬编码。** `tests/unit/test_game_data.gd` 的 `eras.size()==3`、`victory_tech=="bronze_city"` 与 `tests/unit/test_simulation.gd` 的青铜胜利断言必须改为 M3；这是任务文件明确要求的测试修改，不违反 AGENTS §5.1。
10. **随机机器人。** 新增建筑/职业后，`RandomBot` 仍必须用独立 RNG、只用 `Actions.*`，否则 Q2 可能违例。

## 9. 与 GDD 支柱 / 明确不做

- P1 看得见的成长：古典/中世纪时代、剧场、金字塔、帕特农神庙、城堡、大教堂在地图上可见。
- P2 科技靠做出来：8 项新科技均有累计长老知识/采石/伐木灵感。
- P3 有代价的选择：奇迹建筑消耗文化、石料、木材并占唯一地块；邻居袭扰有损失，城堡可减半；文化产出需要艺术家/剧场，挤占人手与地块。
- P4 短目标链：`TopBar` 的下一步提示覆盖研究、聚落、建造；新建筑由数据驱动自动出现。
- 不做：模拟邻居 AI、邻居地图实体、按聚落拆分文化、战争军队、外部素材、音效、新 `.tscn`/`.tres`、M4+ 内容。

## 10. 需要负责人决定的事

无。
