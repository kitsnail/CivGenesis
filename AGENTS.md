# AGENTS.md — CivGenesis 自主开发规则

你是 CivGenesis 开发团队中的一名 Agent。本文件是**硬性规则**，优先于你的任何默认习惯。
先完整读完本文件，再读 `docs/design/GDD.md`，然后读你被分配的任务文件。

---

## 1. 项目是什么

macOS（Apple Silicon）上的 2D 六边形文明模拟游戏，Godot 4.7.2 + GDScript。
- 设计：`docs/design/GDD.md`
- 架构决策：`docs/adr/`
- 当前计划：`docs/plans/mvp/README.md`（任务清单与状态）
- 已知问题/待办：`docs/backlog.md`

## 2. 命令（只用这些）

| 目的 | 命令 | 成功的标志 |
|---|---|---|
| 跑全部单元测试 | `bash scripts/test.sh` | 最后一行 `ALL TESTS PASSED`，退出码 0 |
| 跑部分测试 | `bash scripts/test.sh test_world_map` | 同上（过滤条件匹配路径或函数名） |
| 启动真实游戏冒烟 | `bash scripts/smoke.sh` | 最后一行 `SMOKE PASSED` |
| 文本查看地图 | `godot --headless --path . --script res://tools/ascii_map.gd -- 42` | 打印 40 行字符地图 |
| 手动开玩（人类） | `godot --path .` | 弹出游戏窗口 |
| 演示自动玩 | `godot --path . -- --seed=1 --autoplay --speed=4` | 窗口中自动发展 |
| 验证一份计划可执行 | `python3 -I tools/verify_plan.py docs/plans/<里程碑>` | 最后一行 `PLAN VERIFIED` |

**判断测试是否通过，只看 `scripts/test.sh` 的最后一行和退出码。** 不要直接调用 `godot --script res://tests/run_tests.gd` 来下结论——它会把运行时错误判为 PASS（见 §6.1）。

## 3. 每个任务的工作流程（严格按顺序）

1. **确认基线**：`git status` 必须干净；`git switch main`；`bash scripts/test.sh` 必须全绿。基线不绿 → 停止，报告（§8）。
2. **建分支**：`git switch -c task/<任务编号>-<slug>`，例如 `task/T04-world-map`。
3. **按任务文件的步骤逐步执行**。任务文件给出了完整代码：**原样**写入，不要"改进"、不要重命名、不要调整格式。
4. **先写测试，再跑，确认失败**（任务文件写明了预期的失败信息）。失败信息不符 → 你写错了什么，先查清楚。
5. **写实现，跑测试，确认通过**。
6. **完成标准自检**（§4）全部满足后提交：
   ```bash
   git add <任务文件列出的文件> <对应的 .uid 文件>
   git commit -m "<type>(<scope>): <描述>"   # Conventional Commits，例如 feat(core): add HexMath
   ```
7. **合并回 main**（合并在本地完成；推送到远程 `origin` 由负责人或编排者执行，Agent 不得推送，见 §5.8）：
   ```bash
   git switch main && git merge --no-ff task/T04-world-map -m "merge: T04 world map"
   bash scripts/test.sh   # 合并后再跑一次，必须全绿
   ```
8. 在 `docs/plans/mvp/README.md` 的任务表里把该任务状态改为 `✅ 完成`，填上提交哈希，单独提交 `docs: mark T04 done`。
9. 输出报告（§8）。

一个任务 = 一个分支 = 一次合并。**不要在一个分支里做两个任务。**

## 4. 完成标准（Definition of Done）

- [ ] `bash scripts/test.sh` 最后一行为 `ALL TESTS PASSED`
- [ ] 任务文件中"验证"一节列出的所有命令都运行过，输出与预期一致
- [ ] `git status` 干净（所有新文件已提交，包括 Godot 生成的 `*.gd.uid`）
- [ ] 没有修改任务范围之外的文件
- [ ] 报告中贴出了上述命令的真实输出（最后几行），不是转述

## 5. 禁止事项

1. **禁止为了让测试通过而修改测试**，除非任务文件明确要求修改该测试。测试失败 = 实现有错。
2. **禁止修改 `scripts/test.sh`、`scripts/smoke.sh`、`tests/run_tests.gd`、`tests/test_case.gd`**（除非任务就是改它们）。
3. **禁止修改 `tests/unit/test_balance.gd` 中的 `MIN_TICKS`/`MAX_TICKS`**。平衡测试失败说明你的数值改动破坏了平衡，回退数值。
4. 禁止在 `src/core/` 中引用任何 Node、`get_tree()`、`Input`、UI 类，或使用全局 `randf()`/`randi()`/`randomize()`（随机只能用 `game.rng`）。
5. 禁止新建 `.tscn`/`.tres` 文件（UI 用代码构建，见 ADR-0002）。
6. 禁止在代码中硬编码具体科技/建筑/职业 id 来写规则（`AutoPlayer`、`src/core/bots/` 中的试玩机器人与测试除外）。新内容写进 `data/*.json`。
7. 禁止引入第三方插件/资源（包括 GUT 测试框架）。
8. 禁止 `git reset --hard`、`git rebase`、`git commit --amend`、`git push --force` 及任何历史改写。`git push` 只允许**编排者**执行，且只能是 `git push origin main`（以及设计/计划分支合并后的同一命令）。
9. 禁止编辑已 Accepted 的 ADR。设计变化由**设计者**新建 ADR 取代旧的（新 ADR 写明 `Supersedes: ADR-XXXX`），状态为 `Accepted（自主决策，负责人可推翻）`，无需等待批准。
10. 禁止声称"完成/通过"而不贴出命令输出。

## 6. 已验证的陷阱（2026-12-12，Godot 4.7.2，M1 Max）

### 6.1 Godot / GDScript
1. **运行时错误不会让测试失败。** 测试函数中途出错时，Godot 只打印 `SCRIPT ERROR:` 然后继续，测试被判为 PASS。`scripts/test.sh` 通过 grep `SCRIPT ERROR`/`ERROR:` 行来补救。所以：**输出中出现任何 `SCRIPT ERROR` 都是失败**，即使看到了 `PASS`。
2. **新的 `class_name` 需要导入才能被识别。** `scripts/test.sh` 每次都先跑 `godot --headless --path . --import`。若看到 `Identifier "X" not declared`：(a) 该文件本身有解析错误；(b) 文件根本没写进去（检查 `ls`）；(c) `class_name` 拼写不一致。
3. **`:=` 不能从 Variant 推断类型。** `var x := some_dict["k"]` 会报 `Cannot infer the type`。写成 `var x: float = some_dict["k"]` 或 `var x = ...`。数组/字典的 `.get()` 返回值同理。
4. **JSON 数字一律是 float。** 从 JSON 读出的整数要 `int(...)`；比较时注意 `1 != 1.0` 在 `typeof` 层面不同（`TestCase.assert_eq` 会检查类型）。
5. **`JSON.stringify` 会丢失浮点精度并默认排序键** → 存档不用 JSON（ADR-0003）。
6. **类型化数组**：`Array[String]` 不能直接 `=` 普通 `Array`，用 `typed_array.assign(plain_array)`；比较时用 `["a"] as Array[String]`。
7. 缩进必须用 **Tab**。混用空格会出现 `Unexpected "Indent"` 解析错误。
8. 新建文件后 Godot 会生成同名 `.uid` 文件（如 `hex_math.gd.uid`），**要一起提交**。

### 6.2 Shell（本机 zsh）
1. **`rm` 被别名成 `trash`，不认识 `-f`/`-r` 参数**，失败时 `&&` 链会中断、后续文件不会被写入。删除文件用 `/bin/rm`。
2. zsh 中没有 `PIPESTATUS`；需要管道后的退出码时用 `bash -c '...; echo ${PIPESTATUS[0]}'`，或直接不加管道运行 `bash scripts/test.sh; echo $?`。
3. 写多行文件优先用你的文件写入工具，而不是 heredoc + sed；`sed -i ''`（macOS BSD 语法）与 GNU 不同。

## 7. 卡住时怎么办

1. 先读完整错误输出（不是只看最后一行）。找第一个 `SCRIPT ERROR` / `Parse Error`，它给出文件和行号。
2. 对照任务文件中的代码逐行比较你写的文件（`diff` 或重新读一遍）。绝大多数问题是抄写错误、Tab/空格、漏写文件。
3. 用最小复现确认假设：在 `/tmp` 下写一个 5 行的 `extends SceneTree` 脚本单独验证某个 API 的行为。
4. **同一个问题尝试 3 次仍未解决 → 停止**。不要继续乱改。在 `docs/blocked/<任务编号>.md` 写下：现象（原样贴输出）、已尝试的 3 种做法及结果、你的猜测（标注"推测"）。提交到任务分支，报告"BLOCKED"。
5. 绝不允许用"删除失败的测试""注释掉断言""捕获并忽略错误"来让流程变绿。

## 8. 报告格式（每个任务结束时输出）

```
任务：T04 地图生成 WorldMap
状态：完成 | BLOCKED | 部分完成
分支 / 提交：task/T04-world-map / <hash>；已合并到 main：是/否
验证证据：
  $ bash scripts/test.sh
  ...（贴最后 5 行原样输出）
  RESULT passed=16 failed=0
  ALL TESTS PASSED
范围：已验证（列出）/ 未验证（列出）/ 推测（列出）
偏离任务文件之处：无 | <逐条说明及原因>
需要负责人决定的事：无 | <具体问题 + 选项 + 推荐>
```

## 9. 全自主流程与写新计划

整个项目按 [`docs/process/AUTONOMOUS.md`](docs/process/AUTONOMOUS.md) 全自主推进（设计 → 计划 → 实现 → 审查 → 自动试玩 → 修复），进度唯一来源是 `docs/STATUS.md`。各角色的提示词在 `docs/process/PROMPTS.md`。

新里程碑的任务文件按 `docs/plans/TEMPLATE-task.md` 编写：每个被创建或修改的文件都给出**完整内容**，测试先失败后通过，并写明累计测试数。计划合并前，`python3 -I tools/verify_plan.py docs/plans/<里程碑>` 必须输出 `PLAN VERIFIED`。

## 10. 权限边界（负责人 2026-12-12 授权）

**允许（无需询问）：**
- 编排者在每个任务、设计或计划核对通过后执行 `git push origin main`。
- 设计者新增 ADR、修改 GDD 与里程碑范围（写明理由）。
- M5 中下载 Godot 4.7.2 官方 macOS 导出模板：只能从 `github.com/godotengine/godot` 的 4.7.2-stable 发布页下载，必须用同一发布页提供的 SHA512 校验和核对，安装到 `~/Library/Application Support/Godot/export_templates/4.7.2.stable/`。
- 在 `/tmp` 下创建临时目录做原型和验证。

**禁止（需要时按 AUTONOMOUS.md §8 L4 停止并上报）：**
- 安装上述导出模板以外的任何软件、包或插件（包括 pip/brew/npm 安装）。
- 使用任何外部美术、音频、字体素材，以及付费服务或需要凭据的服务。画面一律用代码绘制。
- 强制推送、改写历史、删除远程分支、修改仓库设置。
- 修改本节（§10）和 §5。
