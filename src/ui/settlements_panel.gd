class_name SettlementsPanel
extends VBoxContainer
## Lists settlements and the limit, and offers a "found settlement" placement mode.
## Built in code (no .tscn), like the other panels.

signal found_requested

var _hint := Label.new()
var _list := Label.new()
var _button := Button.new()


func _init() -> void:
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_hint)
	_list.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_list)
	_button.text = "建立聚落"
	_button.pressed.connect(found_requested.emit)
	add_child(_button)


func refresh(g: Game) -> void:
	_hint.text = "聚落上限：%d；已建立：%d。点击「建立聚落」后，再点击地图上的合法地块。" % [
		Rules.settlement_limit(g), g.settlements.size()]
	var lines: Array[String] = []
	for s in g.settlements:
		lines.append("%s  (%d, %d)" % [s["id"], int(s["x"]), int(s["y"])])
	_list.text = "\n".join(lines)
	_button.disabled = g.settlements.size() >= Rules.settlement_limit(g)
