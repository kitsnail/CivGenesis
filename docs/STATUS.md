# STATUS — 项目进度（唯一来源）

> 编排者在每一步之后更新本文件，提交 `chore(status): ...` 并推送。任何会话开始时先读本文件。规则见 `docs/process/AUTONOMOUS.md`。

## 当前

- **项目状态：** IN PROGRESS
- **当前里程碑：** M1.5 试玩工具与体验
- **当前阶段：** FIX-PLAN（第 1 轮修复）→ EXECUTE
- **当前任务：** fix1 T01 expand 机器人食物目标 0.9（尚未开始）
- **下一步动作：** 派发实现者执行 `docs/plans/m1.5-playtest-fix1/T01-expand-food-target.md`
- **最近一次核对：** 2026-12-12，main = `2227e79`（与 origin/main 一致），`git status` 干净；`python3 -I tools/verify_plan.py docs/plans/m1.5-playtest-fix1` → `PLAN VERIFIED`；`bash scripts/test.sh` → `RESULT passed=64 failed=0` + `ALL TESTS PASSED`

## 里程碑进度

| 里程碑 | DESIGN | PLAN | EXECUTE | PLAYTEST | 修复轮次 | 状态 |
|---|---|---|---|---|---|---|
| M1 MVP | ✅（负责人） | ✅ 已验证 | ✅ 11/11 | — 由 M1.5 的工具补测 | — | ✅ 完成 |
| M1.5 试玩工具与体验 | ✅ | ✅ 已验证 | ✅ 9/9 | 第 1 轮：Q5 未达标 | 1/2 | 🔄 FIX-PLAN |
| M2 青铜时代与城市 | ⬜ | ⬜ | ⬜ | ⬜ | 0/2 | ⬜ |
| M3 古典与中世纪 | ⬜ | ⬜ | ⬜ | ⬜ | 0/2 | ⬜ |
| M4 工业到信息时代 | ⬜ | ⬜ | ⬜ | ⬜ | 0/2 | ⬜ |
| M5 发布 | ⬜ | ⬜ | ⬜ | ⬜ | 0/2 | ⬜ |

## 任务日志（最新在上）

| 时间 | 里程碑/任务 | 结果 | 提交 | 测试数 | 备注 |
|---|---|---|---|---|---|
| 2026-12-12 | M1.5-fix1 / 计划 | ✅ 完成，门禁通过 | f0e7d06（计划）/ 2227e79（合并） | 64 | 2 个任务；verify_plan → PLAN VERIFIED |
| 2026-12-12 | M1.5-fix1 / 设计 | ✅ 完成 | 6ecde85（设计）/ 04ddabb（合并） | 64 | SPEC：ExpandBot 食物目标 population×0.9；ADR-0005；预期 Q5=70% |
| 2026-12-12 | M1.5 / T09 全量验证 | ✅ 完成，审查通过 | dd58d62（报告）/ 8ffa13e（合并）/ 32db00e（mark done） | 64 + 冒烟 + 试玩 | 40 局 0 违例；Q5 expand 饥荒 0% 未达标 |
| 2026-12-12 | M1.5 / T08 B8 下一个目标提示 | ✅ 完成，审查通过 | f717f62（任务）/ 986b0c0（合并）/ 79657ad（mark done） | 64 | 只读提示；冒烟通过 |
| 2026-12-12 | M1.5 / T07 B4 领地边界线 | ✅ 完成，审查通过 | d21b931（任务）/ cfd2d19（合并）/ 421f392（mark done） | 63 | 外边界线；冒烟通过 |
| 2026-12-12 | M1.5 / T06 B3 日志面板背景 | ✅ 完成，审查通过 | 213dd67（任务）/ 0984a33（合并）/ be35c37（mark done） | 62 | 半透明 PanelContainer；冒烟通过 |
| 2026-12-12 | M1.5 / T05 B2 新生人口分配 | ✅ 完成，审查通过（含 L2 修复） | 9a0a4d8（首次）/ acb7387（修复）/ 578e255 + 1e4ca84（合并）/ 572246a（README） | 61 | 审查发现 core 硬编码 FOOD_JOBS（§5.6）；调试者改为数据推导并记录 docs/blocked/T05.md |
| 2026-12-12 | M1.5 / T04 Q3 数据校准 + job_capacity_bonus | ✅ 完成，审查通过 | 2ebe9a8（任务）/ b32a7e3（合并）/ f419274（mark done） | 60 | Q3=22；平衡种子 260/253/293/254/288 |
| 2026-12-12 | M1.5 / T03 自动试玩工具与报告 | ✅ 完成，审查通过 | 56eae42（任务）/ 0d7223e（合并）/ 26941a8（mark done） | 58 | 一处必要偏离：STRATEGIES 加 Array[String] 类型 |
| 2026-12-12 | M1.5 / T02 hoard 与 random 机器人 | ✅ 完成，审查通过 | c39d2fb（任务）/ 5b20f47（合并）/ 8aede23（mark done） | 56 | RandomBot 独立 RNG，确定性通过 |
| 2026-12-12 | M1.5 / T01 balanced 与 expand 机器人 | ✅ 完成，审查通过 | d5969f0（任务）/ f483a39（合并）/ 1bed46d（mark done） | 54 | 先红后绿 |
| 2026-12-12 | M1.5 / 计划 | ✅ 完成，门禁通过 | c8b87a9（计划）/ cee3d98（合并） | 51 | 9 个任务文件；verify_plan → PLAN VERIFIED |
| 2026-12-12 | M1.5 / 设计 | ✅ 完成 | 7111452（设计）/ c39bb3b（合并） | 51 | SPEC、ADR-0004、GDD/backlog 更新 |
| 2026-12-12 | M1 / T11 地图渲染、镜头与主场景 | ✅ 完成，审查通过 | fa06cdd（任务）/ ef5bcdb（合并）/ 64296c4（mark done） | 51 + 冒烟 | 冒烟自检 exit=1；截图界面正常 |
| 2026-12-12 | M1 / T10 UI 面板 | ✅ 完成，审查通过 | af6bae5（任务）/ 94eda15（合并）/ a9f6291（mark done） | 51 | 无头测试创建并刷新面板 |
| 2026-12-12 | M1 / T09 存档系统 SaveSystem | ✅ 完成，审查通过 | 34cbcca（任务）/ 93748fd（合并）/ d85cd95（mark done） | 47 | 二进制存档往返 + 未来 50 回合一致 |
| 2026-12-12 | M1 / T08 自动玩家 AutoPlayer 与平衡测试 | ✅ 完成，审查通过 | 03e24ba（任务）/ 8da086e（合并）/ 11c9ee0（mark done） | 44 | 种子 1–5 回合数与计划完全一致 |
| 2026-12-12 | M1 / T07 回合模拟 Simulation | ✅ 完成，审查通过 | 9f098be（任务）/ 95a9ef6（合并）/ 84c5f16（mark done） | 43 | 100 回合确定性验证通过 |
| 2026-12-12 | M1 / T06 规则计算 Rules 与玩家指令 Actions | ✅ 完成，审查通过 | 8be91ba（任务）/ 241a189（合并）/ d7408d3（mark done） | 31 | Rules 只读、错误信息逐字保留 |
| 2026-12-12 | M1 / T05 游戏状态 Game | ✅ 完成，审查通过 | 1e918ae（任务）/ 07694ee（合并）/ 39f7357（mark done） | 22 | 字典往返与 rng 状态恢复通过 |
| 2026-12-12 | M1 / T04 地图生成 WorldMap | ✅ 完成，审查通过 | 0df7220（任务）/ 848f347（合并）/ 2135b09（mark done） | 18 | ascii 地图验证 ocean=1356 |
| 2026-12-12 | M1 / T03 内容数据与加载校验 GameData | ✅ 完成，审查通过 | 0a506a7（任务）/ 1d3c115（合并）/ 4e04a3b（mark done） | 12 | 6 个 JSON 语法验证通过 |
| 2026-12-12 | M1 / T02 六边形坐标数学 HexMath | ✅ 完成，审查通过 | 48eb4ac（任务）/ e5db34d（合并）/ 76ad2ad（mark done） | 7 | 先红后绿，失败信息与任务预期一致 |
| 2026-12-12 | M1 / T01 项目骨架与测试运行器 | ✅ 完成，审查通过 | 91ba3c7（任务）/ 04cc3d3（合并）/ 6c6e67c（mark done） | 2 | 额外验证 A/B/C 均符合预期 |

## 升级记录（AUTONOMOUS.md §8）

- 2026-12-12 L2：T05 审查发现 `src/core/simulation.gd` 硬编码 `FOOD_JOBS`（§5.6）。调试者改为从 `data/jobs.json` 推导食物职业，记录 `docs/blocked/T05.md`，审查通过。

## 指标债务

（无；M1.5 Q5 进入第 1 轮 FIX-PLAN，尚未记债）

## 最终报告

（项目完成时填写）
