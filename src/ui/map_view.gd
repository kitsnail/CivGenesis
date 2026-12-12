class_name MapView
extends Node2D
## Draws the hex map, territory, roads, buildings and the selected cell.
## Emits cell_clicked when the player left-clicks a map cell.
## Call redraw_map() after the game state changes.

signal cell_clicked(cell: Vector2i)

const HEX_SIZE := 22.0
const BUILDING_COLORS := {
	"campfire": Color(1.0, 0.55, 0.1), "hut": Color(0.85, 0.7, 0.4),
	"hunting_camp": Color(0.6, 0.35, 0.2), "granary": Color(0.95, 0.85, 0.5),
	"farm": Color(0.95, 0.9, 0.3), "pasture": Color(0.75, 0.95, 0.55),
	"brick_house": Color(0.8, 0.4, 0.3),
	"bronze_workshop": Color(0.55, 0.45, 0.35), "city": Color(0.7, 0.7, 0.8),
	"road": Color(0.25, 0.25, 0.25), "market": Color(0.9, 0.65, 0.3),
}

var game: Game
var selected_cell := Vector2i(-1, -1)
var _terrain_colors: Array[Color] = []


func setup(p_game: Game) -> void:
	game = p_game
	_terrain_colors.clear()
	for t in game.data.terrains:
		_terrain_colors.append(Color.html(t["color"]))
	redraw_map()


func redraw_map() -> void:
	queue_redraw()


## Pixel size of the whole map (used by the camera to clamp/centre).
func map_pixel_size() -> Vector2:
	return HexMath.cell_to_pixel(Vector2i(game.map.width, game.map.height), HEX_SIZE)


func cell_center(cell: Vector2i) -> Vector2:
	return HexMath.cell_to_pixel(cell, HEX_SIZE)


## Pairs (territory cell, neighbour outside the territory) for the outer boundary.
func territory_boundary_edges() -> Array:
	var cells := Rules.territory_cells(game)
	var inside := {}
	for c in cells:
		inside[c] = true
	var edges: Array = []
	for c in cells:
		for n in HexMath.neighbors(c):
			if not inside.has(n):
				edges.append([c, n])
	return edges


func _draw() -> void:
	if game == null:
		return
	var map := game.map
	for y in map.height:
		for x in map.width:
			var c := Vector2i(x, y)
			var pts := HexMath.corners(cell_center(c), HEX_SIZE + 0.5)
			draw_colored_polygon(pts, _terrain_colors[map.tiles[y * map.width + x]])
	_draw_territory()
	_draw_roads()
	var font := ThemeDB.fallback_font
	for b in game.buildings:
		if bool(game.data.buildings[b["id"]].get("road", false)):
			continue
		var center := cell_center(Vector2i(b["x"], b["y"]))
		draw_circle(center, HEX_SIZE * 0.55, BUILDING_COLORS.get(b["id"], Color.WHITE))
		var label: String = game.data.buildings[b["id"]]["name"].substr(0, 1)
		draw_string(font, center + Vector2(-7, 6), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.BLACK)
	if game.map.in_bounds(selected_cell):
		var sel := HexMath.corners(cell_center(selected_cell), HEX_SIZE)
		sel.append(sel[0])
		draw_polyline(sel, Color.WHITE, 3.0)


func _draw_territory() -> void:
	for c in Rules.territory_cells(game):
		var pts := HexMath.corners(cell_center(c), HEX_SIZE)
		draw_colored_polygon(pts, Color(1, 1, 1, 0.12))
	for edge in territory_boundary_edges():
		var c: Vector2i = edge[0]
		var n: Vector2i = edge[1]
		var pts := HexMath.corners(cell_center(c), HEX_SIZE)
		var edge_mid := (cell_center(c) + cell_center(n)) / 2.0
		var best_i := -1
		var best_d := INF
		for i in 6:
			var a := pts[i]
			var b := pts[(i + 1) % 6]
			var mid := (a + b) / 2.0
			var d := mid.distance_squared_to(edge_mid)
			if d < best_d:
				best_d = d
				best_i = i
		draw_line(pts[best_i], pts[(best_i + 1) % 6], Color(1, 1, 0.7, 0.85), 2.0)
	for s in game.settlements:
		var center := cell_center(Vector2i(int(s["x"]), int(s["y"])))
		draw_circle(center, HEX_SIZE * 0.35, Color(1, 0.9, 0.3, 0.9))


func _draw_roads() -> void:
	var roads := Rules.road_cells(game)
	for c in roads:
		var pts := HexMath.corners(cell_center(c), HEX_SIZE)
		draw_colored_polygon(pts, Color(0.25, 0.25, 0.25, 0.85))
	for c in roads:
		for n in game.map.neighbors(c):
			if roads.has(n):
				draw_line(cell_center(c), cell_center(n), Color(0.15, 0.15, 0.15, 0.9), 2.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var cell := HexMath.pixel_to_cell(get_global_mouse_position(), HEX_SIZE)
		if game != null and game.map.in_bounds(cell):
			selected_cell = cell
			cell_clicked.emit(cell)
			queue_redraw()
