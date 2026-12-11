# ADR-0003：存档使用 Godot 二进制 Variant 格式

- 状态：Accepted
- 日期：2026-12-12

## 背景
原型最初用 JSON 存档，往返测试失败。证据（Godot 4.7.2 实测）：
- `JSON.stringify` 默认按键排序，读回后字典键顺序改变；字典比较与迭代顺序随之改变。
- 即使 `JSON.stringify(d, "\t", false, true)`（保序 + full_precision），浮点仍丢失最后 1–2 个 ulp：
  `98.00000000000003` 写入再读出后位模式由 `...02...` 变为 `...03...`，后续模拟因此分叉。

## 决定
`FileAccess.store_var()` / `get_var()` 存取 `Game.to_dict()`，文件头为 4 字节魔数 `CIVG` + `uint32` 版本号。读取时先校验文件头，不通过直接返回 `null`（避免 `get_var` 在垃圾数据上打印引擎 ERROR）。`get_var` 保持默认 `allow_objects=false`，防止存档注入代码。

## 后果
- 正面：浮点与键顺序完全保真；读档后的未来回合与原局逐位相同（有测试守护）。
- 负面：存档不可读。调试时用 `print(game.to_dict())`。
- 版本升级：改动存档结构时递增 `FORMAT_VERSION` 并写迁移；旧版本存档返回 null 而不是崩溃。
