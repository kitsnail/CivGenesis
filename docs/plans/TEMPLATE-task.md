# T<编号> <任务标题>

> 模板说明（写完后删除本段）：任务文件给 Flash 级模型执行，必须**自包含**。执行者只读 AGENTS.md、GDD 和本文件。
> 硬性规则：
> 1. 每个被创建**或修改**的文件，都用下面这一行（逐字一致，包括全角标点）引出，后接**完整文件内容**的代码块。不要给片段或 diff：
>    `文件 \`<路径>\`（完整内容，原样写入）：`
>    `tools/verify_plan.py` 靠这一行提取代码，格式不对就等于没写。
> 2. 测试文件放在 `tests/unit/`，先写测试、确认失败，再写实现。
> 3. 在「完成标准」中写明本任务完成后的**累计** `RESULT passed=N failed=0`。
> 4. 一个任务 2–6 个文件、一个关注点。不许出现"类似 T3""TODO""自行处理边界情况"。
> 5. 整个计划目录写完后运行 `python3 -I tools/verify_plan.py docs/plans/<里程碑>`，必须输出 `PLAN VERIFIED`。

> 开始前先读 `AGENTS.md`。依赖：<T..>。分支：`task/T<编号>-<slug>`。

**目标：** <一句话>

**为什么：** <对应 SPEC/GDD 的哪一节；为什么这样设计>

**文件：**
- 新建：`<路径>`
- 修改：`<路径>`（下面给出修改后的完整文件）
- 测试：`tests/unit/test_<name>.gd`

## 步骤

- [ ] **步骤 1：确认基线并建分支**

```bash
git status --short          # 预期：无输出
git switch main
bash scripts/test.sh | tail -1   # 预期：ALL TESTS PASSED
git switch -c task/T<编号>-<slug>
```

- [ ] **步骤 2：写测试 `tests/unit/test_<name>.gd`**

文件 `tests/unit/test_<name>.gd`（完整内容，原样写入）：

```gdscript
extends TestCase


func test_<behaviour>() -> void:
	<完整测试代码>
```

- [ ] **步骤 3：运行测试，确认失败（红）**

```bash
bash scripts/test.sh; echo "exit=$?"
```
预期：含 `<确切的失败信息>`，`exit=1`。

- [ ] **步骤 4：写实现 `<路径>`**

文件 `<路径>`（完整内容，原样写入）：

```gdscript
<完整文件内容>
```

- [ ] **步骤 5：运行测试，确认通过（绿）**

```bash
bash scripts/test.sh; echo "exit=$?"
```
预期最后两行：`RESULT passed=<累计数> failed=0` / `ALL TESTS PASSED`，`exit=0`。

- [ ] **步骤 6：额外验证**（平衡测试输出、冒烟、ascii 地图、试玩报告等，按需写出命令与预期输出）

- [ ] **步骤 7：提交并合并**

```bash
git add -A
git status --short   # 核对：只有本任务的文件及其 .uid
git commit -m "<type>(<scope>): <描述>"
git switch main
git merge --no-ff task/T<编号>-<slug> -m "merge: T<编号> <slug>"
bash scripts/test.sh | tail -2
```

## 完成标准

- [ ] `bash scripts/test.sh` 输出 `RESULT passed=<累计数> failed=0` 与 `ALL TESTS PASSED`
- [ ] <其他可验证的断言>
- [ ] `git status` 干净，已合并，里程碑 README 中的状态已更新
- [ ] 按 AGENTS.md §8 报告

## 常见错误

- <本任务特有的坑>
