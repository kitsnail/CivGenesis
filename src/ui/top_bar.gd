class_name TopBar
extends PanelContainer
## Year / era / population / resources, plus speed and save/load buttons.
## Controls are created once in _init(); refresh() only updates text (never rebuilds,
## so buttons are not freed while the player is clicking them).

signal speed_selected(speed: int)
signal save_pressed
signal load_pressed

const SPEEDS := [0, 1, 2, 4]
const SPEED_LABELS := ["暂停", "1x", "2x", "4x"]

var _status := Label.new()
var _speed_buttons: Array[Button] = []


func _init() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	add_child(row)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.add_theme_font_size_override("font_size", 16)
	row.add_child(_status)
	for i in SPEEDS.size():
		var b := Button.new()
		b.text = SPEED_LABELS[i]
		b.toggle_mode = true
		b.pressed.connect(speed_selected.emit.bind(SPEEDS[i]))
		row.add_child(b)
		_speed_buttons.append(b)
	var save := Button.new()
	save.text = "保存"
	save.pressed.connect(save_pressed.emit)
	row.add_child(save)
	var load := Button.new()
	load.text = "读取"
	load.pressed.connect(load_pressed.emit)
	row.add_child(load)


func refresh(g: Game, speed: int) -> void:
	var prod := Rules.production_per_tick(g)
	var food_net := float(prod["food"]) - Rules.food_consumption(g)
	_status.text = "%s · %s    人口 %d/%d    食物 %d (%+.1f)    木材 %d (%+.1f)    石料 %d (%+.1f)    知识 %+.1f/回合" % [
		Game.format_year(g.year), g.era_data()["name"], g.population, Rules.housing(g),
		int(g.resources["food"]), food_net, int(g.resources["wood"]), float(prod["wood"]),
		int(g.resources["stone"]), float(prod["stone"]), float(prod["knowledge"]),
	]
	for i in SPEEDS.size():
		_speed_buttons[i].button_pressed = SPEEDS[i] == speed
