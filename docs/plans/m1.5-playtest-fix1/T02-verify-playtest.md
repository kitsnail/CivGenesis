# T02 全量验证与第 2 轮试玩报告

> 开始前先读 `AGENTS.md`。依赖：T01。分支：`task/T02-verify-playtest`。
> 本任务不新增代码，只运行验证命令并提交第 2 轮试玩报告。**原样执行，不要改阈值。**

**目标：** 在 T01 合并后的 main 上运行全套测试、冒烟测试与自动试玩，确认 Q5 达标（`expand` 饥荒种子比例 ≥50%），并把报告写入 `docs/playtests/m1.5-2.md`。

**为什么：** 对应 SPEC §4/§6：Q5 是唯一目标，其余为回归指标；比例必须由 `tools/playtest.gd` 在种子 1–10 上实测，不能只靠单元测试推断。

**文件：**
- 新建：`docs/playtests/m1.5-2.md`（下面给出工具生成后的完整内容）

## 步骤

- [ ] **步骤 1：确认基线并建分支**

```bash
git status --short          # 预期：无输出
git switch main
bash scripts/test.sh | tail -1   # 预期：ALL TESTS PASSED（T01 已合并，65 个测试）
git switch -c task/T02-verify-playtest
```

- [ ] **步骤 2：运行全套测试与冒烟**

```bash
bash scripts/test.sh | tail -2
bash scripts/smoke.sh | tail -1
```

预期：

```
RESULT passed=65 failed=0
ALL TESTS PASSED
SMOKE PASSED
```

- [ ] **步骤 3：运行自动试玩并生成报告**

```bash
godot --headless --path . --script res://tools/playtest.gd -- --seeds=1-10 --out=docs/playtests/m1.5-2.md
```

预期：命令退出码 0，生成 `docs/playtests/m1.5-2.md`。该命令可能耗时约 2 分钟。

- [ ] **步骤 4：核对报告中的 Q5 与阈值表**

```bash
grep -n "Q5" docs/playtests/m1.5-2.md
```

预期输出包含：

```
| Q5 | 饥荒：balanced 每局；expand 种子比例 | balanced 0；expand 70% | balanced ≤3；expand ≥50% | ✅ |
```

同时核对报告末尾的阈值表：Q1–Q9 全部为 `✅`。

- [ ] **步骤 5：写入报告文件（完整内容，原样写入）**

文件 `docs/playtests/m1.5-2.md`（完整内容，原样写入）：

```markdown
# M1.5 自动试玩报告

种子：[1, 2, 3, 4, 5, 6, 7, 8, 9, 10]；策略：balanced, expand, hoard, random；每局最多 1500 回合。

## 每策略汇总
| 策略 | 种子 | 回合 | 胜利 | 饥荒 | 死亡 | 空闲回合 | 最终人口 | 违例 |
|---|---|---|---|---|---|---|---|---|
| balanced | 1 | 260 | 是 | 0 | 0 | 160 | 131 | 0 |
| balanced | 2 | 253 | 是 | 0 | 0 | 151 | 130 | 0 |
| balanced | 3 | 293 | 是 | 0 | 0 | 196 | 122 | 0 |
| balanced | 4 | 254 | 是 | 0 | 0 | 161 | 137 | 0 |
| balanced | 5 | 288 | 是 | 0 | 0 | 182 | 108 | 0 |
| balanced | 6 | 235 | 是 | 0 | 0 | 140 | 116 | 0 |
| balanced | 7 | 251 | 是 | 0 | 0 | 155 | 110 | 0 |
| balanced | 8 | 283 | 是 | 0 | 0 | 192 | 87 | 0 |
| balanced | 9 | 292 | 是 | 0 | 0 | 174 | 97 | 0 |
| balanced | 10 | 254 | 是 | 0 | 0 | 159 | 130 | 0 |
| expand | 1 | 644 | 是 | 9 | 9 | 321 | 53 | 0 |
| expand | 2 | 684 | 是 | 16 | 16 | 375 | 28 | 0 |
| expand | 3 | 1500 | 否 | 0 | 0 | 948 | 5 | 0 |
| expand | 4 | 659 | 是 | 5 | 8 | 349 | 47 | 0 |
| expand | 5 | 690 | 是 | 0 | 0 | 332 | 55 | 0 |
| expand | 6 | 1500 | 否 | 13 | 14 | 912 | 2 | 0 |
| expand | 7 | 1088 | 是 | 12 | 12 | 628 | 12 | 0 |
| expand | 8 | 690 | 是 | 9 | 9 | 403 | 67 | 0 |
| expand | 9 | 701 | 是 | 0 | 0 | 385 | 55 | 0 |
| expand | 10 | 1276 | 是 | 9 | 9 | 749 | 16 | 0 |
| hoard | 1 | 656 | 是 | 0 | 0 | 555 | 130 | 0 |
| hoard | 2 | 723 | 是 | 0 | 0 | 613 | 95 | 0 |
| hoard | 3 | 942 | 是 | 0 | 0 | 827 | 77 | 0 |
| hoard | 4 | 707 | 是 | 0 | 0 | 609 | 120 | 0 |
| hoard | 5 | 812 | 是 | 0 | 0 | 697 | 72 | 0 |
| hoard | 6 | 742 | 是 | 0 | 0 | 649 | 58 | 0 |
| hoard | 7 | 780 | 是 | 0 | 0 | 675 | 67 | 0 |
| hoard | 8 | 770 | 是 | 0 | 0 | 667 | 52 | 0 |
| hoard | 9 | 930 | 是 | 0 | 0 | 812 | 77 | 0 |
| hoard | 10 | 747 | 是 | 0 | 0 | 640 | 90 | 0 |
| random | 1 | 584 | 是 | 2 | 3 | 41 | 128 | 0 |
| random | 2 | 683 | 是 | 0 | 0 | 48 | 95 | 0 |
| random | 3 | 667 | 是 | 0 | 0 | 36 | 130 | 0 |
| random | 4 | 668 | 是 | 0 | 0 | 46 | 132 | 0 |
| random | 5 | 552 | 是 | 0 | 0 | 38 | 130 | 0 |
| random | 6 | 569 | 是 | 0 | 0 | 40 | 119 | 0 |
| random | 7 | 734 | 是 | 0 | 0 | 52 | 95 | 0 |
| random | 8 | 671 | 是 | 0 | 0 | 45 | 109 | 0 |
| random | 9 | 642 | 是 | 0 | 0 | 48 | 105 | 0 |
| random | 10 | 547 | 是 | 0 | 0 | 33 | 82 | 0 |

## 阈值对照（AUTONOMOUS §6）
| 编号 | 指标 | 实测 | 阈值 | 达标 |
|---|---|---|---|---|
| Q1 | balanced 胜率 | 100% | 100% | ✅ |
| Q2 | random 崩溃/不变量违例 | 0 | 0 | ✅ |
| Q3 | 相邻科技解锁最大回合数 | 24 | ≤25 | ✅ |
| Q4 | 任一时代占总回合比例 | 0.66 | ≤0.80 | ✅ |
| Q5 | 饥荒：balanced 每局；expand 种子比例 | balanced 0；expand 70% | balanced ≤3；expand ≥50% | ✅ |
| Q6 | 最快策略回合数 ÷ balanced | 1.00 | ≥0.6 | ✅ |
| Q7 | 至少 2 种策略通关 | 4 种 | ≥2 | ✅ |
| Q8 | 灵感触发科技数 ÷ 有灵感定义科技数 | 0.98 | ≥0.60 | ✅ |
| Q9 | 人类预计时长 | 11.8–14.7 分钟 | 10–20 分钟 | ✅ |

## 不变量违例明细
无。
```

- [ ] **步骤 6：再次运行测试，确认报告写入未影响代码**

```bash
bash scripts/test.sh | tail -2
```

预期：

```
RESULT passed=65 failed=0
ALL TESTS PASSED
```

- [ ] **步骤 7：提交并合并**

```bash
git add -A
git status --short   # 核对：只应出现 docs/playtests/m1.5-2.md（A 开头）
git commit -m "docs(playtest): add M1.5-fix1 round 2 report"
git switch main
git merge --no-ff task/T02-verify-playtest -m "merge: T02 verify playtest"
bash scripts/test.sh | tail -2
```

预期：合并后最后一行仍为 `ALL TESTS PASSED`。然后按 AGENTS.md §3 第 8 步更新 `docs/plans/m1.5-playtest-fix1/README.md` 的任务状态并单独提交。

## 完成标准

- [ ] `bash scripts/test.sh` 输出 `RESULT passed=65 failed=0` 与 `ALL TESTS PASSED`
- [ ] `bash scripts/smoke.sh` 输出 `SMOKE PASSED`
- [ ] `docs/playtests/m1.5-2.md` 中 Q5 为 `balanced 0；expand 70%`，达标 `✅`
- [ ] 报告中 Q1–Q9 全部 `✅`，不变量违例明细为「无」
- [ ] `git status` 干净，任务已合并到 main，README 状态已更新
- [ ] 按 AGENTS.md §8 输出报告，贴出真实命令输出

## 常见错误

- 试玩命令耗时较长（约 2 分钟），不要中途中断；报告必须由工具生成，不要手写数值。
- `--out` 路径是相对仓库根目录的 `docs/playtests/m1.5-2.md`，不要写到 `/tmp`。
- 报告中的数值是种子 1–10 的实测结果；若实现偏离 T01，数值会变，需按 AUTONOMOUS §4.5 再修复。
- 不要修改 `docs/playtests/m1.5-1.md`（第 1 轮报告）。
