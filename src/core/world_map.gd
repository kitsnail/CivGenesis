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
