class_name JobsPanel
extends VBoxContainer
## One row per job: name, workers/capacity, [-] [+]. Rows for locked jobs are hidden.

signal job_delta(job_id: String, delta: int)

var _idle := Label.new()
var _rows: Dictionary = {}  # job id -> {"row": HBoxContainer, "label": Label}


func setup(data: GameData) -> void:
	add_child(_idle)
	for job_id in data.jobs:
		var row := HBoxContainer.new()
		var label := Label.new()
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		for delta in [-1, 1]:
			var b := Button.new()
			b.text = "-" if delta < 0 else "+"
			b.custom_minimum_size = Vector2(32, 0)
			b.pressed.connect(job_delta.emit.bind(job_id, delta))
			row.add_child(b)
		add_child(row)
		_rows[job_id] = {"row": row, "label": label}


func refresh(g: Game) -> void:
	_idle.text = "空闲族人：%d" % g.idle_workers()
	var available := Rules.available_jobs(g)
	for job_id in _rows:
		var row: HBoxContainer = _rows[job_id]["row"]
		row.visible = available.has(job_id)
		if not row.visible:
			continue
		var cap := Rules.job_capacity(g, job_id)
		var cap_text := "∞" if cap >= Rules.UNLIMITED else str(cap)
		var job: Dictionary = g.data.jobs[job_id]
		var label: Label = _rows[job_id]["label"]
		label.text = "%s  %d / %s" % [job["name"], int(g.jobs.get(job_id, 0)), cap_text]
		label.tooltip_text = "产出：%s ×%.2f；上限由领地地形或建筑决定" % [str(job["produces"]), Rules.job_multiplier(g, job_id)]
