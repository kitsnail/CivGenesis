class_name BuildPanel
extends VBoxContainer
## One toggle button per building. Selecting one puts Main into build mode;
## the next map click places it. Locked buildings are hidden.

signal building_selected(building_id: String)  # "" = cancel build mode

var _hint := Label.new()
var _buttons: Dictionary = {}  # building id -> Button


func setup(data: GameData) -> void:
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_hint)
	for b_id in data.buildings:
		var b := Button.new()
		b.toggle_mode = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(_on_pressed.bind(b_id))
		add_child(b)
		_buttons[b_id] = b


func refresh(g: Game, selected: String) -> void:
	var available := Rules.available_buildings(g)
	_hint.text = "选择建筑后点击领地内的地块建造。" if not available.is_empty() else "尚无可建造的建筑，先研究科技。"
	for b_id in _buttons:
		var btn: Button = _buttons[b_id]
		btn.visible = available.has(b_id)
		var b: Dictionary = g.data.buildings[b_id]
		var cost := []
		for res in b.get("cost", {}):
			cost.append("%s%d" % [{"food": "食", "wood": "木", "stone": "石"}.get(res, res), int(b["cost"][res])])
		btn.text = "%s（%s）" % [b["name"], " ".join(cost)]
		btn.button_pressed = b_id == selected


func _on_pressed(b_id: String) -> void:
	building_selected.emit(b_id if _buttons[b_id].button_pressed else "")
