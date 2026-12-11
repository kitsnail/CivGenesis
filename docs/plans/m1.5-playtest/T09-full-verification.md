# T09 全量验证

> 开始前先读 `AGENTS.md`。依赖：T08。分支：`task/T09-full-verification`（无代码，可不建分支；按编排者流程运行）。
> 本任务不新增或修改代码，`tools/verify_plan.py` 会把它当作“无代码块”跳过。

**目标：** 在 main 上运行全部测试、冒烟测试与正式自动试玩，产出 `docs/playtests/m1.5-1.md`，逐条核对 AUTONOMOUS §6 阈值。

**为什么：** 对应 SPEC §5 与 AUTONOMOUS §4.4/§6：M1.5 的验收不是“代码写完”，而是工具真实运行并给出指标对照。

**文件：**
- 新建（由工具生成）：`docs/playtests/m1.5-1.md`
- 不修改 `src/`、`tests/`、`data/`。

## 步骤

- [ ] **步骤 1：确认基线**

```bash
git status --short          # 预期：无输出
git switch main
bash scripts/test.sh | tail -2
```

预期：

```
RESULT passed=64 failed=0
ALL TESTS PASSED
```

- [ ] **步骤 2：冒烟测试**

```bash
bash scripts/smoke.sh | tail -2
```

预期：

```
CivGenesis started: seed=1 tick=260 year=-7780 pop=131 techs=21
SMOKE PASSED
```

（`tick`/`pop` 数值可能随数据校准略有变化，但必须出现 `CivGenesis started:` 与 `SMOKE PASSED`。）

- [ ] **步骤 3：正式自动试玩（种子 1–10）**

```bash
mkdir -p docs/playtests
godot --headless --path . --script res://tools/playtest.gd -- --seeds=1-10 --out=docs/playtests/m1.5-1.md
echo "exit=$?"
```

预期：打印 `playtest wrote docs/playtests/m1.5-1.md (40 records, 0 violations)`，`exit=0`。

- [ ] **步骤 4：核对阈值表**

```bash
grep -E '^\| Q[1-9]' docs/playtests/m1.5-1.md
```

预期：Q1–Q9 全部为 `✅`；若某项 `❌`，按 AUTONOMOUS §4.5 FIX-PLAN 处理，不在本任务改阈值。

- [ ] **步骤 5：提交报告**

```bash
git add docs/playtests/m1.5-1.md
git status --short   # 核对：只有该报告文件
git commit -m "docs(playtest): add M1.5 auto-playtest report"
git switch main
git merge --no-ff task/T09-full-verification -m "merge: T09 full verification"
bash scripts/test.sh | tail -2
```

预期：合并后最后一行仍为 `ALL TESTS PASSED`。然后更新 README 状态并单独提交。

## 完成标准

- [ ] `bash scripts/test.sh` 输出 `RESULT passed=64 failed=0` 与 `ALL TESTS PASSED`
- [ ] `bash scripts/smoke.sh` 输出 `SMOKE PASSED`
- [ ] `docs/playtests/m1.5-1.md` 存在，含每策略汇总表、Q1–Q9 阈值对照表、违例明细
- [ ] 试玩工具退出码 0（无违例）
- [ ] `git status` 干净，任务已合并到 main，README 状态已更新
- [ ] 按 AGENTS.md §8 输出报告，贴出真实命令输出

## 常见错误

- 试玩 40 局 × 最多 1500 回合可能耗时数分钟；不要用 `--seeds=1-2` 代替正式验收。
- `docs/playtests/` 目录若不存在，先 `mkdir -p`；工具也会尝试创建父目录。
- 报告中的 Q5 需要同时看 `balanced` 每局饥荒次数与 `expand` 经历饥荒的种子比例。
- 若 Q3 实测 >25，说明 T04 数据校准未生效或试玩工具统计有误，先查报告明细，不要改阈值。
