# T11 全量验证

> 开始前先读 `AGENTS.md`。依赖：T10。分支：`task/T11-verify`。

**目标：** 不新增代码；运行全量测试、冒烟和 M2 自动试玩，确认验收指标。

**为什么：** SPEC §5、§6；AUTONOMOUS §4.4。

**文件：**
- 无：`—`

## 步骤

- [ ] **步骤 1：确认基线并建分支**

```bash
git status --short          # 预期：无输出
git switch main
bash scripts/test.sh | tail -1   # 预期：ALL TESTS PASSED
git switch -c task/T11-verify
```

- [ ] **步骤 2：写测试**

- [ ] **步骤 3：运行测试，确认失败（红）**

```bash
bash scripts/test.sh; echo "exit=$?"
```

预期：—（无代码块，`verify_plan.py` 跳过本任务）

- [ ] **步骤 4：写实现**

- [ ] **步骤 5：运行测试，确认通过（绿）**

```bash
bash scripts/test.sh; echo "exit=$?"
```

预期最后两行：`RESULT passed=102 failed=0` / `ALL TESTS PASSED`，`exit=0`。输出中不得出现 `SCRIPT ERROR` 或 `ERROR:`。

- [ ] **步骤 6：额外验证**

```bash
bash scripts/test.sh | tail -2   # 预期：RESULT passed=102 failed=0 / ALL TESTS PASSED
bash scripts/smoke.sh | tail -1   # 预期：SMOKE PASSED
godot --headless --path . --script res://tools/playtest.gd -- --seeds=1-10 --out=docs/playtests/m2-1.md
# 预期：Q1–Q9 达标；报告写入 docs/playtests/m2-1.md
```

- [ ] **步骤 7：提交并合并**

```bash
git add -A
git status --short   # 核对：只有本任务的文件及其 .uid
git commit -m "<type>(<scope>): <描述>"
git switch main
git merge --no-ff task/T11-verify -m "merge: T11 全量验证"
bash scripts/test.sh | tail -2
```

## 完成标准

- [ ] `bash scripts/test.sh` 输出 `RESULT passed=102 failed=0` 与 `ALL TESTS PASSED`
- [ ] 本任务列出的验证命令输出与预期一致
- [ ] `git status` 干净，已合并，README 状态已更新
- [ ] 按 AGENTS.md §8 报告

## 常见错误

- 试玩工具在种子 1–10 上运行较慢，建议后台运行或分批跑。
- 报告中的 Q9 下限必须 ≥15 分钟；若低于 15，按 FIX-PLAN 调 JSON 数值，不改阈值。
