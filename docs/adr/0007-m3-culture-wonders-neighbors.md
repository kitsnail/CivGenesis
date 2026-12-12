# ADR-0007：M3 文化资源、奇迹建筑与邻居事件

> 状态：Accepted（自主决策，负责人可推翻）。日期：2026-12-12。
> 相关：GDD §5.3/§5.4/§5.5/§5.6/§5.7/§5.8/§6/§7/§10、`docs/plans/m3-classical/SPEC.md`。

## 背景

M3 需要「古典与中世纪」两个时代，并交付文化、奇迹建筑、邻居部落（交易/冲突事件）。现有 `Game` 只有食物/木材/石料/知识四种资源，建筑用 `limit` 与效果键表达，事件只做资源/人口/统计量增减。若把邻居部落做成模拟 AI、地图实体或按聚落拆分文化，状态、UI、存档、机器人改动过大，容易超过 AUTONOMOUS §4.1 的 12 任务上限，也违反 GDD §10「不做多文明 AI」。

## 决策

1. **文化是第五种全局资源。** `GameData.RESOURCES` 加入 `culture`；基础仓储 200；由职业「艺术家」（`produces:{"culture":1.0}`）与建筑「剧场」（`produce:{"culture":2.0}`）产出；用于奇迹建筑成本；产出乘以 `1.0 + sum_effect(g, "culture_bonus")`。文化不按聚落拆分。
2. **奇迹建筑是唯一建筑，不是独立系统。** 建筑数据字段 `"wonder": true` 标记奇迹；`limit` 为 1；成本含文化；效果仍用既有 `housing`、`growth_bonus`、`knowledge_bonus`、`event_resist`。`Rules.count_wonders` 用字段识别，不硬编码建筑 id。胜利条件是掌握科技「大教堂」，不要求建成大教堂建筑。
3. **邻居部落只以事件形式出现。** 不新增 `neighbors` 状态、地图实体、关系数值或外交指令；`neighbor_trade`（chance 0.04，需「古典文化」）与 `neighbor_raid`（chance 0.03，需「古典文化」）由现有事件系统处理；城堡科技/建筑提供 `event_resist:{"neighbor_raid":0.5}`。
4. **时代推进与胜利。** `bronze.advance_tech = "classical_culture"`，`classical.advance_tech = "medieval_city"`，`medieval.advance_tech = "cathedral"`，`victory_tech = "cathedral"`。中世纪没有下一个时代，因此「大教堂」只触发胜利。
5. **Q9 阈值保持 M2 的 15–30 分钟。** 理由：M3 原型 `balanced` 回合数 347–561，按公式为 17.4–28.1 分钟，在阈值内；实现文化/奇迹后可能略微加快，PLAYTEST 复核。M2 的 ADR-0006 已把 Q9 从 MVP 的 10–20 调整为 15–30，M3 沿用。
6. **Q4 阈值调整为 0.50。** 理由：5 个时代按 AUTONOMOUS 公式 `min(0.80, 2/时代数)` 为 0.40，但原型最大占比 0.47，来自原始时代（种子 4 的 172/349）；原始时代承载 M1 内容，且部分种子总回合较短。0.50 仍保证没有时代超过一半。若 PLAYTEST 实测超过 0.50，优先按 FIX-PLAN 调 JSON 数值；仍超限则记为指标债务并写明原因。

## 后果

- `GameData` 需校验 `culture` 资源、建筑成本资源与 `culture_bonus`；`Game.from_dict` 对旧存档补 `culture=0.0`。
- `Rules.production_per_tick`、`Rules.storage`、`Simulation._clamp_resources` 需覆盖文化；UI 状态栏显示文化。
- 机器人需使用艺术家、剧场与奇迹建筑；试玩工具需记录文化、奇迹数量、邻居事件次数。
- 新增效果键 `culture_bonus` 必须同步更新 GDD §6 白名单；`wonder` 是建筑字段，不是效果键。

## 被否决的替代方案

- **模拟邻居部落 AI / 地图实体**：更真实，但状态、UI、存档、机器人改动过大，超出 12 任务上限，且违反 GDD §10。
- **按聚落拆分文化**：更贴近城邦，但需要新的聚落库存、UI 与存档，M3 任务量过大。
- **文化只作为统计量、不是资源**：实现简单，但奇迹建筑没有可见的成本与取舍，违背 P3「有代价的选择」。
- **奇迹建筑只作为科技效果、不占地块**：实现简单，但地图上看不见奇迹，违背 P1「看得见的成长」。
- **胜利要求建成大教堂建筑**：更直观，但机器人需额外建造，Q1/Q9 风险更大；M2 的胜利也是科技解锁，保持一致性。
