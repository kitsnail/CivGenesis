# T04 地图生成 WorldMap

> 开始前先读 `AGENTS.md`。依赖：T02, T03。分支：`task/T04-world-map`。
> 本文件中的代码已于 2026-12-12 在 Godot 4.7.2 / M1 Max 上按任务顺序逐个验证（先红后绿）。**原样抄写，不要改进。**

**目标：** 确定性地生成 64×40 的岛屿大陆地图：海洋包围，内有平原、草原、森林、丘陵、高山与河流；并找出最佳起始格。

**为什么：** 同一种子必须生成同一张地图，存档才可以只存种子（ADR-0003）。用 Godot 内置 FastNoiseLite 生成高度与湿度两层噪声，再加岛屿衰减，河流从丘陵沿高度下降流向海。

**文件：**
- 新建：`src/core/world_map.gd`
- 新建：`tools/ascii_map.gd`
- 测试：`tests/unit/test_world_map.gd`

## 步骤

- [ ] **步骤 1：确认基线并建分支**

```bash
git status --short          # 预期：无输出
git switch main
bash scripts/test.sh | tail -1   # 预期：ALL TESTS PASSED
git switch -c task/T04-world-map
```

- [ ] **步骤 2：写测试 `tests/unit/test_world_map.gd`**

文件 `tests/unit/test_world_map.gd`（完整内容，原样写入）：

```gdscript
extends TestCase

var data := GameData.load_from_dir("res://data")


func _make(seed: int) -> WorldMap:
	var m := WorldMap.new(data, 64, 40, seed)
	m.generate()
	return m


func test_same_seed_same_map() -> void:
	assert_eq(_make(42).tiles, _make(42).tiles)


func test_different_seed_different_map() -> void:
	assert_true(_make(1).tiles != _make(2).tiles)


func test_map_has_all_major_terrains() -> void:
	for seed in [1, 2, 3, 4, 5]:
		var m := _make(seed)
		var all := m.cells_in_radius(Vector2i(32, 20), 100)
		for t in ["ocean", "plains", "forest", "hills", "mountain", "river"]:
			assert_true(m.count_terrain(all, [t]) > 0, "seed %d missing %s" % [seed, t])


func test_map_edges_are_water() -> void:
	var m := _make(3)
	for x in m.width:
		assert_true(not m.is_land(Vector2i(x, 0)), "top edge %d" % x)


func test_cells_in_radius_count() -> void:
	var m := _make(1)
	assert_eq(m.cells_in_radius(Vector2i(30, 20), 1).size(), 7)
	assert_eq(m.cells_in_radius(Vector2i(30, 20), 2).size(), 19)


func test_start_cell_is_land_near_water() -> void:
	for seed in [1, 2, 3, 4, 5]:
		var m := _make(seed)
		var s := m.find_start_cell()
		assert_true(["plains", "grassland"].has(m.get_terrain(s)), "seed %d start %s" % [seed, m.get_terrain(s)])
```


- [ ] **步骤 3：运行测试，确认失败（红）**

```bash
bash scripts/test.sh; echo "exit=$?"
```
预期：输出中含有

```
SCRIPT ERROR: Parse Error: Could not find type "WorldMap" in the current scope.
```
最后一行为 `TESTS FAILED: ...`，`exit=1`。这证明测试确实在检查尚不存在的代码。若失败信息不同，先查明原因再继续。

- [ ] **步骤 4：写实现 `src/core/world_map.gd`**

文件 `src/core/world_map.gd`（完整内容，原样写入）：

```gdscript
class_name WorldMap
extends RefCounted
## Hex terrain grid. Fully deterministic: same (seed, width, height, data) => same map.
## Terrain is stored as a byte per cell: the index into GameData.terrains.

var width: int
var height: int
var map_seed: int
var tiles: PackedByteArray
var _data: GameData


func _init(p_data: GameData, p_width: int, p_height: int, p_seed: int) -> void:
	_data = p_data
	width = p_width
	height = p_height
	map_seed = p_seed
	tiles = PackedByteArray()
	tiles.resize(width * height)


func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < width and cell.y < height


func get_terrain(cell: Vector2i) -> String:
	return _data.terrains[tiles[cell.y * width + cell.x]]["id"]


func set_terrain(cell: Vector2i, terrain_id: String) -> void:
	tiles[cell.y * width + cell.x] = _data.terrain_index[terrain_id]


func is_land(cell: Vector2i) -> bool:
	return bool(_data.terrains[tiles[cell.y * width + cell.x]]["land"])


## In-bounds neighbours of `cell`.
func neighbors(cell: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for n in HexMath.neighbors(cell):
		if in_bounds(n):
			out.append(n)
	return out


## All in-bounds cells within `radius` steps of `center` (including center).
func cells_in_radius(center: Vector2i, radius: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in range(center.y - radius, center.y + radius + 1):
		for x in range(center.x - radius - 1, center.x + radius + 2):
			var c := Vector2i(x, y)
			if in_bounds(c) and HexMath.distance(center, c) <= radius:
				out.append(c)
	return out


func count_terrain(cells: Array[Vector2i], terrain_ids: Array) -> int:
	var n := 0
	for c in cells:
		if terrain_ids.has(get_terrain(c)):
			n += 1
	return n


## Fill the map: an island continent surrounded by sea, with forests, hills, mountains and rivers.
func generate() -> void:
	var elevation := FastNoiseLite.new()
	elevation.seed = map_seed
	elevation.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	elevation.frequency = 0.06
	elevation.fractal_octaves = 4
	var moisture := FastNoiseLite.new()
	moisture.seed = map_seed + 7919
	moisture.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	moisture.frequency = 0.08

	var heights := PackedFloat32Array()
	heights.resize(width * height)
	var center := Vector2(width / 2.0, height / 2.0)
	for y in height:
		for x in width:
			var e := (elevation.get_noise_2d(x, y) + 1.0) * 0.5
			# Island falloff: edges of the map sink into the ocean.
			var dx := (x - center.x) / (width / 2.0)
			var dy := (y - center.y) / (height / 2.0)
			var falloff := clampf(sqrt(dx * dx + dy * dy), 0.0, 1.0)
			e = e * 1.1 - pow(falloff, 3.0) * 0.9 + 0.2
			heights[y * width + x] = e
			var m := (moisture.get_noise_2d(x, y) + 1.0) * 0.5
			var t := "plains"
			if e < 0.32:
				t = "ocean"
			elif e < 0.40:
				t = "coast"
			elif e > 0.80:
				t = "mountain"
			elif e > 0.68:
				t = "hills"
			elif m > 0.56:
				t = "forest"
			elif m > 0.44:
				t = "grassland"
			set_terrain(Vector2i(x, y), t)
	_carve_rivers(heights)


func _carve_rivers(heights: PackedFloat32Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = map_seed + 104729
	var sources: Array[Vector2i] = []
	for y in height:
		for x in width:
			var c := Vector2i(x, y)
			if get_terrain(c) == "hills":
				sources.append(c)
	var river_count := mini(6, sources.size())
	for i in river_count:
		var cell: Vector2i = sources[rng.randi_range(0, sources.size() - 1)]
		var visited := {cell: true}
		for step in 80:
			# Flow to the lowest unvisited neighbour (may climb slightly out of a sink).
			var next := Vector2i(-1, -1)
			for n in neighbors(cell):
				if visited.has(n):
					continue
				if next.x < 0 or heights[n.y * width + n.x] < heights[next.y * width + next.x]:
					next = n
			if next.x < 0 or not is_land(next):
				break  # boxed in, or reached the sea
			if get_terrain(next) != "mountain":
				set_terrain(next, "river")
			visited[next] = true
			cell = next


## Best starting cell: land, next to river or coast, with many useful tiles in radius 2.
## Deterministic (ties broken by scan order).
func find_start_cell() -> Vector2i:
	var best := Vector2i(width / 2, height / 2)
	var best_score := -1
	for y in range(2, height - 2):
		for x in range(2, width - 2):
			var c := Vector2i(x, y)
			if not ["plains", "grassland"].has(get_terrain(c)):
				continue
			var near_water := false
			for n in neighbors(c):
				if ["river", "coast"].has(get_terrain(n)):
					near_water = true
			if not near_water:
				continue
			var area := cells_in_radius(c, 2)
			var score := count_terrain(area, ["forest"]) * 2 + count_terrain(area, ["plains", "grassland", "river"]) + count_terrain(area, ["hills"])
			if score > best_score:
				best_score = score
				best = c
	return best
```


- [ ] **步骤 5：写实现 `tools/ascii_map.gd`**

文件 `tools/ascii_map.gd`（完整内容，原样写入）：

```gdscript
extends SceneTree
## Debug tool: print the generated map as text. Run:
##   godot --headless --path . --script res://tools/ascii_map.gd -- 42   (42 = seed)
## Legend: ~ ocean, - coast, . plains, , grassland, T forest, n hills, A mountain, = river, @ start
func _initialize() -> void:
	var data := GameData.load_from_dir("res://data")
	var args := OS.get_cmdline_user_args()
	var map_seed := int(args[0]) if args.size() > 0 else 1
	var m := WorldMap.new(data, 64, 40, map_seed)
	m.generate()
	var sym := {"ocean": "~", "coast": "-", "plains": ".", "grassland": ",", "forest": "T", "hills": "n", "mountain": "A", "river": "="}
	var s := m.find_start_cell()
	var counts := {}
	for y in m.height:
		var line := " " if (y & 1) == 1 else ""
		for x in m.width:
			var t := m.get_terrain(Vector2i(x, y))
			counts[t] = counts.get(t, 0) + 1
			line += "@" if Vector2i(x, y) == s else sym[t]
		print(line)
	print(counts)
	quit()
```


- [ ] **步骤 6：运行测试，确认通过（绿）**

```bash
bash scripts/test.sh; echo "exit=$?"
```
预期最后两行：

```
RESULT passed=18 failed=0
ALL TESTS PASSED
```
`exit=0`。输出中**不得**出现任何 `SCRIPT ERROR` 或 `ERROR:` 行。

- [ ] **额外验证：用文本"看"地图。**

```bash
godot --headless --path . --script res://tools/ascii_map.gd -- 1 2>&1 | tail -41
```
预期：40 行字符画，外圈是 `~`（海），中间是大陆，能看到 `T`（森林）、`n`（丘陵）、`A`（高山）、`=`（河流）和一个 `@`（起始点）；最后一行是各地形计数字典，`ocean` 约 1300–1400。

- [ ] **步骤 7：提交并合并**

```bash
git add -A
git status --short   # 核对：只应出现本任务的文件 src/core/world_map.gd tools/ascii_map.gd tests/unit/test_world_map.gd 及其 .uid（A 开头）
git commit -m "feat(core): add deterministic WorldMap generation"
git switch main
git merge --no-ff task/T04-world-map -m "merge: T04 world-map"
bash scripts/test.sh | tail -2
```
预期：合并后最后一行仍为 `ALL TESTS PASSED`。然后按 AGENTS.md §3 第 8 步更新 `docs/plans/mvp/README.md` 的任务状态并单独提交。

## 完成标准

- [ ] `bash scripts/test.sh` 输出 `RESULT passed=18 failed=0` 与 `ALL TESTS PASSED`
- [ ] 上方「额外验证」各项的实际输出与预期一致
- [ ] `git status` 干净，任务已合并到 main，README 状态已更新
- [ ] 按 AGENTS.md §8 输出报告，贴出真实命令输出

## 常见错误

- `FastNoiseLite` 的参数（种子偏移 7919、104729，频率 0.06/0.08，阈值）都影响地图，原样抄写，否则 `test_map_has_all_major_terrains` 可能在某个种子上失败。
- 河流在洼地附近会摊成一小片，这是已知的视觉问题，登记在 `docs/backlog.md`，本任务**不要**修。

- 任何问题先看第一个 `SCRIPT ERROR` 的文件与行号；再与本文件代码逐行比对（Tab 缩进、漏行、拼写）。
- 同一问题 3 次未解决 → 按 AGENTS.md §7 写 `docs/blocked/T04.md` 并停止。
