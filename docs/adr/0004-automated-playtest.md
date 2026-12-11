# ADR-0004 自动试玩工具与机器人策略

> 状态：Accepted（自主决策，负责人可推翻）
> 日期：2026-12-12
> Supersedes：无

## 背景

Agent 看不到屏幕，M1.5 必须交付可测量的“试玩”。AUTONOMOUS §5 要求入口、至少 4 种策略、逐局记录、不变量与 Markdown 报告；§6 用 Q1–Q9 作为“好玩”的可测量替身。

## 决策

1. **工具形态**：`tools/playtest.gd` 是 `extends SceneTree` 的无头脚本，加载 `GameData`，按种子逐局运行，写 Markdown 报告。入口固定为：
   `godot --headless --path . --script res://tools/playtest.gd -- --seeds=1-10 --out=<报告路径>`
2. **机器人位置**：四种策略放在 `src/core/bots/`，均为 `RefCounted`，只调用 `Actions.*`，不引用 Node/UI。`balanced` 直接复用现有 `AutoPlayer`；`expand`/`hoard` 是新的规则型策略；`random` 用独立 `RandomNumberGenerator`（种子 `seed × 1000 + 7`），不得使用 `game.rng`。
3. **不变量**：每回合检查人口 ≥2、已分配工人 ≤人口、资源在 [0, 仓储上限]、年份单调、`techs` 无重复；违例写入报告并使退出码为 1。
4. **报告**：每策略汇总表 + AUTONOMOUS §6 阈值对照表 + 违例明细。PLAYTEST 阶段由试玩者运行工具并提交 `docs/playtests/m1.5-1.md`。
5. **新效果键**：`job_capacity_bonus`（`{职业: 整数}`）由 `Rules.job_capacity` 加到原有容量；`GameData._validate` 校验职业 id。首个使用者是 `hunting_camp`（每座 +2 猎人上限）。

## 后果

- 试玩可无头、可重复、可 CI；不依赖窗口或人工观察。
- 机器人不是游戏规则，不改变 `Simulation` 的确定性；`random` 的独立 RNG 保证每局可复现。
- 新增效果键需要同步更新 GDD §6 白名单与 `GameData` 校验，否则数据错误会静默通过。
- 本 ADR 不调整 AUTONOMOUS §6 的阈值；若实测不达标，按 §4.5 FIX-PLAN 处理。
