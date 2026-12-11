class_name GameData
extends RefCounted
## All static game content, loaded from res://data/*.json.
## Use GameData.load_from_dir("res://data") in the game; tests may use from_raw().
## After loading, check `errors` – it must be empty for valid content.

const FILES := ["terrain", "eras", "jobs", "buildings", "techs", "events"]

var terrains: Array = []          # Array of terrain dicts, index == terrain id byte in WorldMap
var terrain_index: Dictionary = {} # terrain id String -> int index
var eras: Array = []
var start_year: int = 0
var victory_tech: String = ""
var jobs: Dictionary = {}          # id -> dict
var start_jobs: Array = []
var buildings: Dictionary = {}     # id -> dict
var techs: Dictionary = {}         # id -> dict
var tech_order: Array[String] = [] # tech ids in file order (for UI)
var events: Array = []
var errors: Array[String] = []


static func load_from_dir(dir: String) -> GameData:
	var raw := {}
	var load_errors: Array[String] = []
	for name in FILES:
		var path := "%s/%s.json" % [dir, name]
		var text := FileAccess.get_file_as_string(path)
		if text == "":
			load_errors.append("cannot read %s" % path)
			continue
		var parsed = JSON.parse_string(text)
		if typeof(parsed) != TYPE_DICTIONARY:
			load_errors.append("invalid JSON in %s" % path)
			continue
		raw[name] = parsed
	var data := GameData.from_raw(raw)
	data.errors = load_errors + data.errors
	return data


## Build from already-parsed JSON dictionaries keyed by file name (see FILES).
static func from_raw(raw: Dictionary) -> GameData:
	var d := GameData.new()
	for name in FILES:
		if not raw.has(name):
			d.errors.append("missing data file: %s" % name)
			return d
	d.terrains = raw["terrain"].get("terrains", [])
	for i in d.terrains.size():
		d.terrain_index[d.terrains[i]["id"]] = i
	d.eras = raw["eras"].get("eras", [])
	d.start_year = int(raw["eras"].get("start_year", 0))
	d.victory_tech = raw["eras"].get("victory_tech", "")
	for j in raw["jobs"].get("jobs", []):
		d.jobs[j["id"]] = j
	d.start_jobs = raw["jobs"].get("start_jobs", [])
	for b in raw["buildings"].get("buildings", []):
		d.buildings[b["id"]] = b
	for t in raw["techs"].get("techs", []):
		d.techs[t["id"]] = t
		d.tech_order.append(t["id"])
	d.events = raw["events"].get("events", [])
	d._validate()
	return d


func era_index(era_id: String) -> int:
	for i in eras.size():
		if eras[i]["id"] == era_id:
			return i
	return -1


func _validate() -> void:
	for job_id in jobs:
		for t in jobs[job_id].get("terrains", []):
			if not terrain_index.has(t):
				errors.append("job %s: unknown terrain %s" % [job_id, t])
		var b: String = jobs[job_id].get("building", "")
		if b != "" and not buildings.has(b):
			errors.append("job %s: unknown building %s" % [job_id, b])
	for j in start_jobs:
		if not jobs.has(j):
			errors.append("start_jobs: unknown job %s" % j)
	for b_id in buildings:
		for t in buildings[b_id].get("terrains", []):
			if not terrain_index.has(t):
				errors.append("building %s: unknown terrain %s" % [b_id, t])
		for j in buildings[b_id].get("effects", {}).get("job_capacity_bonus", {}):
			if not jobs.has(j):
				errors.append("building %s: job_capacity_bonus for unknown job %s" % [b_id, j])
	for era in eras:
		if not techs.has(era.get("advance_tech", "")):
			errors.append("era %s: unknown advance_tech" % era.get("id", "?"))
	if not techs.has(victory_tech):
		errors.append("unknown victory_tech %s" % victory_tech)
	for tech_id in techs:
		var t: Dictionary = techs[tech_id]
		if era_index(t.get("era", "")) < 0:
			errors.append("tech %s: unknown era" % tech_id)
		if float(t.get("cost", 0)) <= 0:
			errors.append("tech %s: cost must be > 0" % tech_id)
		for r in t.get("requires", []):
			if not techs.has(r):
				errors.append("tech %s: unknown prerequisite %s" % [tech_id, r])
		var fx: Dictionary = t.get("effects", {})
		for j in fx.get("unlock_jobs", []):
			if not jobs.has(j):
				errors.append("tech %s: unlocks unknown job %s" % [tech_id, j])
		for b in fx.get("unlock_buildings", []):
			if not buildings.has(b):
				errors.append("tech %s: unlocks unknown building %s" % [tech_id, b])
		for j in fx.get("job_bonus", {}):
			if not jobs.has(j):
				errors.append("tech %s: job_bonus for unknown job %s" % [tech_id, j])
		for j in fx.get("job_capacity_bonus", {}):
			if not jobs.has(j):
				errors.append("tech %s: job_capacity_bonus for unknown job %s" % [tech_id, j])
	for e in events:
		for key in ["requires_tech", "forbids_tech"]:
			var ref: String = e.get(key, "")
			if ref != "" and not techs.has(ref):
				errors.append("event %s: %s unknown tech %s" % [e.get("id", "?"), key, ref])
	_check_cycles()


func _check_cycles() -> void:
	# 0 = unvisited, 1 = visiting, 2 = done
	var state := {}
	for tech_id in techs:
		if _visit(tech_id, state):
			errors.append("tech prerequisite cycle involving %s" % tech_id)
			return


func _visit(tech_id: String, state: Dictionary) -> bool:
	var s: int = state.get(tech_id, 0)
	if s == 1:
		return true
	if s == 2:
		return false
	state[tech_id] = 1
	for r in techs[tech_id].get("requires", []):
		if techs.has(r) and _visit(r, state):
			return true
	state[tech_id] = 2
	return false
