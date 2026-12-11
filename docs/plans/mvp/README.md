# M1 MVP 实施计划

> **给 Agent：** 先读 `AGENTS.md`（硬性规则）和 `docs/design/GDD.md`。然后**按顺序**一次执行一个任务文件。每个任务文件都包含完整代码、先失败后通过的测试和验证命令。步骤用 `- [ ]` 复选框跟踪。

**目标：** 一个可在 M1 Mac 上游玩的原始→农业时代文明模拟：随机六边形地图、职业分配、人口增长、21 项科技（含灵感机制）、7 种建筑、随机事件、存读档，以「发明文字」为通关。

**架构：** `src/core/` 是纯 GDScript 逻辑（无 Node，可无头测试，种子确定性），`src/ui/` 用代码构建 Godot 界面，`data/*.json` 存放全部内容数值。自研极简测试框架 + `scripts/test.sh` 守门，自动玩家 + 平衡测试守护可玩性。

**技术栈：** Godot 4.7.2（`brew install --cask godot`）、GDScript、macOS Apple Silicon。

**验证状态：** 2026-12-12 在 Godot 4.7.2 / Apple M1 Max 上，把 T01–T11 的代码按顺序逐个应用到空目录：每个任务的测试在实现前失败、实现后全套通过；最终 51 个测试通过、冒烟测试通过、窗口截图人工确认界面正常。

---

## 任务表

| # | 任务 | 依赖 | 完成后测试数 | 状态 | 提交 |
|---|---|---|---|---|---|
| T01 | [项目骨架与测试运行器](T01-scaffold-test-runner.md) | — | 2 | ✅ 完成 | 91ba3c7 |
| T02 | [六边形坐标数学 HexMath](T02-hex-math.md) | T01 | 7 | ✅ 完成 | 48eb4ac |
| T03 | [内容数据与加载校验 GameData](T03-game-data.md) | T01 | 12 | ✅ 完成 | 0a506a7 |
| T04 | [地图生成 WorldMap](T04-world-map.md) | T02, T03 | 18 | ✅ 完成 | 0df7220 |
| T05 | [游戏状态 Game](T05-game-state.md) | T04 | 22 | ✅ 完成 | 1e918ae |
| T06 | [规则计算 Rules 与玩家指令 Actions](T06-rules-actions.md) | T05 | 31 | ✅ 完成 | 8be91ba |
| T07 | [回合模拟 Simulation](T07-simulation.md) | T06 | 43 | ✅ 完成 | 9f098be |
| T08 | [自动玩家与平衡测试](T08-auto-player-balance.md) | T07 | 44 | ✅ 完成 | 03e24ba |
| T09 | [存档系统 SaveSystem](T09-save-system.md) | T08 | 47 | ✅ 完成 | 34cbcca |
| T10 | [UI 面板](T10-ui-panels.md) | T09 | 51 | ✅ 完成 | af6bae5 |
| T11 | [地图渲染、镜头与主场景](T11-map-view-main.md) | T10 | 51 + 冒烟 | ✅ 完成 | fa06cdd |
| T12 | [人工试玩检查点](T12-human-playtest.md) | 项目完成 | — | ⏸ 推迟到项目最终验收（不阻塞） | |

状态取值：`⬜ 待办` / `🔄 进行中` / `✅ 完成` / `⛔ BLOCKED`。任务严格串行执行：上一个任务合并到 main 并全绿后，才开始下一个。

「完成后测试数」是累计值，是一个强校验：数量不对说明漏写或多写了测试。

## 执行方式（给 Agent 团队的编排者）

推荐「一任务一新 Agent」：

1. 编排者把一个任务文件路径交给一个全新的实现 Agent，提示词：
   > 你在 CivGenesis 仓库工作。先完整阅读 AGENTS.md，然后执行 docs/plans/mvp/T0X-xxx.md 中的全部步骤，结束时按 AGENTS.md §8 输出报告。
2. 实现 Agent 结束后，编排者**自己**运行 `git log --oneline -3`、`bash scripts/test.sh | tail -2`，核对报告中的证据是真实的。
3. （可选，推荐）再交给一个全新的审查 Agent：
   > 审查 main 上最近一次合并（git show --stat HEAD^2 与 git diff HEAD^1 HEAD）。对照 docs/plans/mvp/T0X-xxx.md 检查：代码是否与任务文件逐字一致；是否修改了任务范围外的文件；是否违反 AGENTS.md §5。只报告问题，不要修改代码。
4. 报告 BLOCKED 或审查发现问题 → 按 `docs/process/AUTONOMOUS.md` §8 的升级阶梯处理（调试者 → 重新规划 → 仅在 L4 停下找负责人）。**不要**让下一个任务在红色基线上开始。

完整的全自主流程与各角色提示词见 `docs/process/AUTONOMOUS.md` 与 `docs/process/PROMPTS.md`。

## 里程碑验收（M1 完成的定义）

- [ ] T01–T11 全部 ✅，`bash scripts/test.sh` → `RESULT passed=51 failed=0` + `ALL TESTS PASSED`
- [ ] `bash scripts/smoke.sh` → `SMOKE PASSED`
- [ ] M1 的可玩性指标由 M1.5 交付的自动试玩工具补测（见 `docs/process/AUTONOMOUS.md` §5–§6）
- [ ] T12 人工试玩推迟到项目最终验收，不阻塞后续里程碑

## 之后

M1 完成后，按 `docs/process/AUTONOMOUS.md` 进入 M1.5（自动试玩工具与体验修复），由设计者、规划者自主产出后续计划。执行本计划的任务时**不要**提前实现 GDD 中 M2+ 的任何内容。
