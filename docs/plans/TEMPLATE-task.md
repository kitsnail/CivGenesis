# T<编号> <任务标题>

> 模板说明（写完后删除本段）：给 Flash 级模型执行的任务必须**自包含**。执行者只读 AGENTS.md、GDD 和本文件。
> 规则：① 完整代码，不许出现"类似 T3""TODO""自行处理边界情况"；② 先失败后通过的测试，写明预期失败信息；③ 每条验证命令都写明预期输出；④ 一个任务只改一个关注点，2–6 个文件；⑤ 写计划者必须先在临时目录**亲自跑通**全部步骤，再把预期输出（含累计测试数）填进来。

> 开始前先读 `AGENTS.md`。依赖：<T..>。分支：`task/T<编号>-<slug>`。

**目标：** <一句话>

**为什么：** <与 GDD 哪一节对应；为什么这样设计>

**文件：**
- 新建：`<路径>`
- 修改：`<路径>`（只改 `<函数名>`）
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

```gdscript
<完整代码；若为修改，给出修改后的完整函数，并说明替换哪一段>
```

- [ ] **步骤 5：运行测试，确认通过（绿）**

```bash
bash scripts/test.sh; echo "exit=$?"
```
预期最后两行：`RESULT passed=<累计数> failed=0` / `ALL TESTS PASSED`。

- [ ] **步骤 6：额外验证**（平衡测试输出、冒烟、ascii 地图等，按需）

- [ ] **步骤 7：提交并合并**

```bash
git add -A
git status --short
git commit -m "<type>(<scope>): <描述>"
git switch main
git merge --no-ff task/T<编号>-<slug> -m "merge: T<编号> <slug>"
bash scripts/test.sh | tail -2
```

## 完成标准

- [ ] <可验证的断言 1>
- [ ] `git status` 干净，已合并，README 状态已更新
- [ ] 按 AGENTS.md §8 报告

## 常见错误

- <本任务特有的坑>
