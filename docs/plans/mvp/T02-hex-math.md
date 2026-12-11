# T02 六边形坐标数学 HexMath

> 开始前先读 `AGENTS.md`。依赖：T01。分支：`task/T02-hex-math`。
> 本文件中的代码已于 2026-12-12 在 Godot 4.7.2 / M1 Max 上按任务顺序逐个验证（先红后绿）。**原样抄写，不要改进。**

**目标：** 实现六边形格子坐标数学：邻居、距离、格子↔像素互转、六边形顶点。

**为什么：** 地图、领地、点击选择都依赖它。采用 pointy-top + odd-r 偏移坐标：格子是 `Vector2i(列, 行)`，奇数行向右错半格。距离通过转换到立方坐标计算。

**文件：**
- 新建：`src/core/hex_math.gd`
- 测试：`tests/unit/test_hex_math.gd`

## 步骤

- [ ] **步骤 1：确认基线并建分支**

```bash
git status --short          # 预期：无输出
git switch main
bash scripts/test.sh | tail -1   # 预期：ALL TESTS PASSED
git switch -c task/T02-hex-math
```

- [ ] **步骤 2：写测试 `tests/unit/test_hex_math.gd`**

文件 `tests/unit/test_hex_math.gd`（完整内容，原样写入）：

```gdscript
extends TestCase


func test_neighbors_even_row() -> void:
	var n := HexMath.neighbors(Vector2i(2, 2))
	assert_eq(n.size(), 6)
	assert_true(n.has(Vector2i(1, 1)), "even row has up-left (-1,-1)")
	assert_true(n.has(Vector2i(2, 1)), "even row has up-right (0,-1)")


func test_neighbors_odd_row() -> void:
	var n := HexMath.neighbors(Vector2i(2, 3))
	assert_true(n.has(Vector2i(2, 2)), "odd row has up-left (0,-1)")
	assert_true(n.has(Vector2i(3, 2)), "odd row has up-right (+1,-1)")


func test_all_neighbors_have_distance_one() -> void:
	for cell in [Vector2i(5, 4), Vector2i(5, 5)]:
		for n in HexMath.neighbors(cell):
			assert_eq(HexMath.distance(cell, n), 1, "%s -> %s" % [cell, n])


func test_distance() -> void:
	assert_eq(HexMath.distance(Vector2i(0, 0), Vector2i(0, 0)), 0)
	assert_eq(HexMath.distance(Vector2i(0, 0), Vector2i(3, 0)), 3)
	assert_eq(HexMath.distance(Vector2i(0, 0), Vector2i(0, 4)), 4)


func test_pixel_round_trip() -> void:
	for row in range(0, 6):
		for col in range(0, 6):
			var c := Vector2i(col, row)
			var p := HexMath.cell_to_pixel(c, 32.0)
			assert_eq(HexMath.pixel_to_cell(p, 32.0), c)
			# A point slightly off-centre must still map to the same cell.
			assert_eq(HexMath.pixel_to_cell(p + Vector2(10, -8), 32.0), c)
```


- [ ] **步骤 3：运行测试，确认失败（红）**

```bash
bash scripts/test.sh; echo "exit=$?"
```
预期：输出中含有

```
SCRIPT ERROR: Parse Error: Identifier "HexMath" not declared in the current scope.
```
最后一行为 `TESTS FAILED: ...`，`exit=1`。这证明测试确实在检查尚不存在的代码。若失败信息不同，先查明原因再继续。

- [ ] **步骤 4：写实现 `src/core/hex_math.gd`**

文件 `src/core/hex_math.gd`（完整内容，原样写入）：

```gdscript
class_name HexMath
extends RefCounted
## Pointy-top hexes, "odd-r" offset layout: odd rows are shifted right by half a hex.
## A cell is a Vector2i(col, row).

const SQRT3 := 1.7320508075688772

const _EVEN_ROW_DIRS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1),
	Vector2i(-1, -1), Vector2i(0, 1), Vector2i(-1, 1),
]
const _ODD_ROW_DIRS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(-1, 0), Vector2i(1, -1),
	Vector2i(0, -1), Vector2i(1, 1), Vector2i(0, 1),
]


## The 6 neighbours of `cell`. May be outside the map; callers must bounds-check.
static func neighbors(cell: Vector2i) -> Array[Vector2i]:
	var dirs: Array[Vector2i] = _ODD_ROW_DIRS if (cell.y & 1) == 1 else _EVEN_ROW_DIRS
	var out: Array[Vector2i] = []
	for d in dirs:
		out.append(cell + d)
	return out


## Hex distance between two cells (number of steps).
static func distance(a: Vector2i, b: Vector2i) -> int:
	var ac := _to_cube(a)
	var bc := _to_cube(b)
	return maxi(maxi(absi(ac.x - bc.x), absi(ac.y - bc.y)), absi(ac.z - bc.z))


## Pixel centre of a cell for hexes of the given `size` (centre-to-corner radius).
static func cell_to_pixel(cell: Vector2i, size: float) -> Vector2:
	var x := size * SQRT3 * (cell.x + 0.5 * (cell.y & 1))
	var y := size * 1.5 * cell.y
	return Vector2(x, y)


## Inverse of cell_to_pixel: the cell whose hexagon contains `p`.
static func pixel_to_cell(p: Vector2, size: float) -> Vector2i:
	var row_guess := int(round(p.y / (size * 1.5)))
	var best := Vector2i.ZERO
	var best_d := INF
	for row in range(row_guess - 1, row_guess + 2):
		var col_guess := int(round(p.x / (size * SQRT3) - 0.5 * (row & 1)))
		for col in range(col_guess - 1, col_guess + 2):
			var c := Vector2i(col, row)
			var d := cell_to_pixel(c, size).distance_squared_to(p)
			if d < best_d:
				best_d = d
				best = c
	return best


## The 6 corner points of a hexagon centred at `center`.
static func corners(center: Vector2, size: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 6:
		var angle := deg_to_rad(60.0 * i - 30.0)
		pts.append(center + Vector2(cos(angle), sin(angle)) * size)
	return pts


static func _to_cube(cell: Vector2i) -> Vector3i:
	var q := cell.x - (cell.y - (cell.y & 1)) / 2
	var r := cell.y
	return Vector3i(q, r, -q - r)
```


- [ ] **步骤 5：运行测试，确认通过（绿）**

```bash
bash scripts/test.sh; echo "exit=$?"
```
预期最后两行：

```
RESULT passed=7 failed=0
ALL TESTS PASSED
```
`exit=0`。输出中**不得**出现任何 `SCRIPT ERROR` 或 `ERROR:` 行。

- [ ] **步骤 6：提交并合并**

```bash
git add -A
git status --short   # 核对：只应出现本任务的文件 src/core/hex_math.gd tests/unit/test_hex_math.gd 及其 .uid（A 开头）
git commit -m "feat(core): add HexMath for odd-r pointy-top hex grid"
git switch main
git merge --no-ff task/T02-hex-math -m "merge: T02 hex-math"
bash scripts/test.sh | tail -2
```
预期：合并后最后一行仍为 `ALL TESTS PASSED`。然后按 AGENTS.md §3 第 8 步更新 `docs/plans/mvp/README.md` 的任务状态并单独提交。

## 完成标准

- [ ] `bash scripts/test.sh` 输出 `RESULT passed=7 failed=0` 与 `ALL TESTS PASSED`
- [ ] `git status` 干净，任务已合并到 main，README 状态已更新
- [ ] 按 AGENTS.md §8 输出报告，贴出真实命令输出

## 常见错误

- 偶数行与奇数行的邻居方向不同，两张表不要抄反（测试 `test_neighbors_even_row/odd_row` 会抓到）。
- `pixel_to_cell` 用"在附近 3×3 候选中找最近中心"的办法，简单且对任意点正确；不要换成你记忆中的公式。

- 任何问题先看第一个 `SCRIPT ERROR` 的文件与行号；再与本文件代码逐行比对（Tab 缩进、漏行、拼写）。
- 同一问题 3 次未解决 → 按 AGENTS.md §7 写 `docs/blocked/T02.md` 并停止。
