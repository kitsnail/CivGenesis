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
