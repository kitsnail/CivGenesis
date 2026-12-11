class_name TechPanel
extends VBoxContainer
## Current research + one button per tech (era order). Unlocked techs show ✓,
## researchable techs are clickable, locked ones are disabled and list prerequisites.

signal research_selected(tech_id: String)

var _current := Label.new()
var _bar := ProgressBar.new()
var _buttons: Dictionary = {}  # tech id -> Button


func setup(data: GameData) -> void:
	_current.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_current)
	add_child(_bar)
	for t_id in data.tech_order:
		var b := Button.new()
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(research_selected.emit.bind(t_id))
		add_child(b)
		_buttons[t_id] = b


func refresh(g: Game) -> void:
	var researchable := Rules.researchable_techs(g)
	if g.current_research == "":
		_current.text = "当前未研究任何科技，请选择一项。"
		_bar.value = 0
	else:
		var t: Dictionary = g.data.techs[g.current_research]
		_current.text = "正在研究：%s" % t["name"]
		_bar.max_value = float(t["cost"])
		_bar.value = float(g.research_progress.get(g.current_research, 0.0))
	for t_id in _buttons:
		var t: Dictionary = g.data.techs[t_id]
		var btn: Button = _buttons[t_id]
		var progress := int(g.research_progress.get(t_id, 0.0))
		var insp: Dictionary = t.get("inspiration", {})
		var tip: String = t.get("desc", "")
		if not insp.is_empty():
			tip += "\n灵感：%s（%s）" % [insp["hint"], "已触发" if g.inspired.has(t_id) else "未触发"]
		btn.tooltip_text = tip
		if g.has_tech(t_id):
			btn.text = "✓ %s" % t["name"]
			btn.disabled = true
		elif researchable.has(t_id):
			btn.text = "%s  %d/%d" % [t["name"], progress, int(t["cost"])]
			btn.disabled = false
		else:
			var names := []
			for r in t.get("requires", []):
				names.append(g.data.techs[r]["name"])
			btn.text = "🔒 %s（需要：%s）" % [t["name"], "、".join(names)]
			btn.disabled = true
