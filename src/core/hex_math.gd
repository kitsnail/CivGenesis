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
