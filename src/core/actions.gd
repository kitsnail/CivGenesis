class_name Actions
extends RefCounted
## Player commands. Each returns "" on success or a Chinese error message for the UI.
## Commands validate first and only mutate the game when valid.


static func assign_job(g: Game, job_id: String, delta: int) -> String:
	if not Rules.available_jobs(g).has(job_id):
		return "尚未掌握该职业"
	var current := int(g.jobs.get(job_id, 0))
	if delta > 0 and g.idle_workers() < delta:
		return "没有空闲的族人"
	if delta < 0 and current < -delta:
		return "该职业人数不足"
	g.jobs[job_id] = current + delta
	return ""


static func set_research(g: Game, tech_id: String) -> String:
	if not Rules.researchable_techs(g).has(tech_id):
		return "无法研究该科技"
	g.current_research = tech_id
	return ""


static func can_build(g: Game, building_id: String, cell: Vector2i) -> String:
	if not Rules.available_buildings(g).has(building_id):
		return "尚未解锁该建筑"
	var b: Dictionary = g.data.buildings[building_id]
	if not Rules.territory_cells(g).has(cell):
		return "只能建在领地内"
	if not b.get("terrains", []).has(g.map.get_terrain(cell)):
		return "地形不适合"
	for existing in g.buildings:
		if existing["x"] == cell.x and existing["y"] == cell.y:
			return "该地块已有建筑"
	var limit := int(b.get("limit", 0))
	if limit > 0 and Rules.count_buildings(g, building_id) >= limit:
		return "已达到数量上限"
	var cost: Dictionary = b.get("cost", {})
	for res in cost:
		if float(g.resources.get(res, 0.0)) < float(cost[res]):
			return "资源不足"
	return ""


static func build(g: Game, building_id: String, cell: Vector2i) -> String:
	var err := can_build(g, building_id, cell)
	if err != "":
		return err
	var cost: Dictionary = g.data.buildings[building_id].get("cost", {})
	for res in cost:
		g.resources[res] = float(g.resources[res]) - float(cost[res])
	g.buildings.append({"id": building_id, "x": cell.x, "y": cell.y})
	g.add_log("建成了%s。" % g.data.buildings[building_id]["name"])
	return ""


static func found_settlement(g: Game, cell: Vector2i) -> String:
	if g.settlements.size() >= Rules.settlement_limit(g):
		return "聚落数量已达上限"
	if not g.map.in_bounds(cell) or not g.map.is_land(cell):
		return "只能在陆地上建立聚落"
	for existing in g.buildings:
		if existing["x"] == cell.x and existing["y"] == cell.y:
			return "该地块已有建筑"
	for s in g.settlements:
		var center := Vector2i(int(s["x"]), int(s["y"]))
		if HexMath.distance(center, cell) != 4:
			return "新聚落必须距已有聚落恰好 4 格"
	var wood := Rules.sum_effect_entry(g, "settlement_cost", "wood")
	var stone := Rules.sum_effect_entry(g, "settlement_cost", "stone")
	if float(g.resources.get("wood", 0.0)) < wood or float(g.resources.get("stone", 0.0)) < stone:
		return "资源不足"
	g.resources["wood"] = float(g.resources["wood"]) - wood
	g.resources["stone"] = float(g.resources["stone"]) - stone
	g.settlements.append({"id": "settlement_%d" % g.settlements.size(), "x": cell.x, "y": cell.y})
	g.add_log("建立了新的聚落。")
	return ""
