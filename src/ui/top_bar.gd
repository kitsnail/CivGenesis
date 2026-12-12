class_name TopBar
extends PanelContainer
## Year / era / population / resources / settlements / trade, plus speed and save/load buttons.
## Controls are created once in _init(); refresh() only updates text (never rebuilds,
## so buttons are not freed while the player is clicking them).

signal speed_selected(speed: int)
signal save_pressed
signal load_pressed

const SPEEDS := [0, 1, 2, 4]
const SPEED_LABELS := ["暂停", "1x", "2x", "4x"]

var _status := Label.new()
var goal_label := Label.new()
var _speed_buttons: Array[Button] = []


func _init() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	add_child(row)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.add_theme_font_size_override("font_size", 16)
	row.add_child(_status)
	goal_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	goal_label.add_theme_font_size_override("font_size", 14)
	row.add_child(goal_label)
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
	var trade := Rules.trade_income(g)
	_status.text = "%s · %s    人口 %d/%d    食物 %d (%+.1f)    木材 %d (%+.1f)    石料 %d (%+.1f)    知识 %+.1f/回合    聚落 %d    贸易 +%.1f 食物/+%.1f 木材" % [
		Game.format_year(g.year), g.era_data()["name"], g.population, Rules.housing(g),
		int(g.resources["food"]), food_net, int(g.resources["wood"]), float(prod["wood"]),
		int(g.resources["stone"]), float(prod["stone"]), float(prod["knowledge"]),
		g.settlements.size(), float(trade["food"]), float(trade["wood"]),
	]
	goal_label.text = _next_goal(g)
	for i in SPEEDS.size():
		_speed_buttons[i].button_pressed = SPEEDS[i] == speed


## Read-only hint for the next useful step.
func _next_goal(g: Game) -> String:
	if g.current_research != "":
		var tech: Dictionary = g.data.techs[g.current_research]
		var progress := float(g.research_progress.get(g.current_research, 0.0))
		return "下一步：完成「%s」（进度 %d/%d）" % [tech["name"], int(progress), int(tech["cost"])]
	var researchable := Rules.researchable_techs(g)
	if not researchable.is_empty():
		var best := ""
		var best_remaining := INF
		for t in researchable:
			var remaining := float(g.data.techs[t]["cost"]) - float(g.research_progress.get(t, 0.0))
			if remaining < best_remaining:
				best_remaining = remaining
				best = t
		return "下一步：研究「%s」（剩余 %d）" % [g.data.techs[best]["name"], int(best_remaining)]
	if Rules.settlement_limit(g) > g.settlements.size():
		return "下一步：建立聚落"
	var buildable: Array[String] = []
	for b in Rules.available_buildings(g):
		for cell in Rules.territory_cells(g):
			if Actions.can_build(g, b, cell) == "":
				buildable.append(b)
				break
	if not buildable.is_empty():
		var cheapest := ""
		var cheapest_total := INF
		for b in buildable:
			var total := 0.0
			for res in g.data.buildings[b].get("cost", {}):
				total += float(g.data.buildings[b]["cost"][res])
			if total < cheapest_total:
				cheapest_total = total
				cheapest = b
		return "下一步：建造「%s」" % g.data.buildings[cheapest]["name"]
	return "下一步：积累资源（食物/木材/石料）"
