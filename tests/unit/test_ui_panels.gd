extends TestCase
## UI panels are plain Controls: they can be built and refreshed without a running scene.
## These tests catch script errors and check the visible text reflects game state.

var data := GameData.load_from_dir("res://data")


func test_top_bar_shows_year_and_population() -> void:
	var g := Game.new_game(data, 1)
	var bar := TopBar.new()
	bar.refresh(g, 1)
	assert_true(bar._status.text.contains("公元前 12000 年"), bar._status.text)
	assert_true(bar._status.text.contains("人口 10/12"), bar._status.text)
	bar.free()


func test_top_bar_shows_settlements_and_trade() -> void:
	var g := Game.new_game(data, 1)
	var bar := TopBar.new()
	bar.refresh(g, 1)
	assert_true(bar._status.text.contains("聚落 1"), bar._status.text)
	assert_true(bar._status.text.contains("贸易"), bar._status.text)
	bar.free()


func test_jobs_panel_hides_locked_jobs() -> void:
	var g := Game.new_game(data, 1)
	var p := JobsPanel.new()
	p.setup(data)
	p.refresh(g)
	assert_true(p._rows["gatherer"]["row"].visible)
	assert_true(not p._rows["hunter"]["row"].visible)
	g.techs.assign(["stone_tools", "hunting"])
	p.refresh(g)
	assert_true(p._rows["hunter"]["row"].visible)
	p.free()


func test_build_panel_shows_unlocked_buildings_with_cost() -> void:
	var g := Game.new_game(data, 1)
	var p := BuildPanel.new()
	p.setup(data)
	g.techs.assign(["fire"])
	p.refresh(g, "campfire")
	var btn: Button = p._buttons["campfire"]
	assert_true(btn.visible)
	assert_true(btn.button_pressed)
	assert_true(btn.text.contains("木10"), btn.text)
	assert_true(not p._buttons["hut"].visible)
	p.free()


func test_tech_panel_states() -> void:
	var g := Game.new_game(data, 1)
	var p := TechPanel.new()
	p.setup(data)
	g.techs.assign(["fire"])
	p.refresh(g)
	assert_true(p._buttons["fire"].disabled and p._buttons["fire"].text.begins_with("✓"))
	assert_true(not p._buttons["stone_tools"].disabled)
	assert_true(p._buttons["hunting"].disabled and p._buttons["hunting"].text.contains("石器"))
	p.free()


func test_settlements_panel_lists_and_button() -> void:
	var g := Game.new_game(data, 1)
	var p := SettlementsPanel.new()
	p.refresh(g)
	assert_true(p._list.text.contains("home"), p._list.text)
	assert_true(p._button.disabled, "limit 1 with one settlement")
	g.techs.assign(["writing", "settlement"])
	p.refresh(g)
	assert_true(not p._button.disabled, "settlement tech raises the limit to 2")
	p.free()


func test_main_log_panel_has_background() -> void:
	var m := Main.new()
	var panel := m._make_log_panel()
	assert_true(panel is PanelContainer)
	assert_eq(m.log_label.get_parent(), panel)
	var style = panel.get_theme_stylebox("panel")
	assert_true(style is StyleBoxFlat)
	assert_eq(style.bg_color, Color(0.05, 0.05, 0.08, 0.75))
	panel.free()
	m.info_label.free()
	m.map_view.free()
	m.camera.free()
	m.top_bar.free()
	m.jobs_panel.setup(data)
	m.build_panel.setup(data)
	m.tech_panel.setup(data)
	m.jobs_panel.free()
	m.build_panel.free()
	m.tech_panel.free()
	m.settlements_panel.free()
	m.victory_dialog.free()
	m.free()


func test_map_view_territory_boundary_edges() -> void:
	var g := Game.new_game(data, 1)
	var view := MapView.new()
	view.setup(g)
	var edges := view.territory_boundary_edges()
	assert_true(edges.size() > 0)
	var cells := Rules.territory_cells(g)
	var inside := {}
	for c in cells:
		inside[c] = true
	for e in edges:
		assert_true(inside.has(e[0]))
		assert_true(not inside.has(e[1]))
	view.free()


func test_map_view_road_cells() -> void:
	var g := Game.new_game(data, 1)
	g.techs.assign(["writing", "settlement", "roads"])
	g.resources["wood"] = 10.0
	g.resources["stone"] = 10.0
	assert_eq(Actions.build(g, "road", g.territory_center), "")
	assert_eq(Rules.road_cells(g).size(), 1)
	var view := MapView.new()
	view.setup(g)
	assert_true(view.territory_boundary_edges().size() > 0)
	view.free()


func test_top_bar_shows_next_goal() -> void:
	var g := Game.new_game(data, 1)
	var bar := TopBar.new()
	bar.refresh(g, 1)
	assert_true(bar.goal_label.text.begins_with("下一步："))
	assert_true(bar.goal_label.text.contains("研究"))
	g.current_research = "fire"
	g.research_progress["fire"] = 10.0
	bar.refresh(g, 1)
	assert_true(bar.goal_label.text.contains("完成「火」"))
	bar.free()


func test_top_bar_next_goal_settlement() -> void:
	var g := Game.new_game(data, 1)
	g.techs.assign(data.tech_order)
	var bar := TopBar.new()
	bar.refresh(g, 1)
	assert_true(bar.goal_label.text.contains("建立聚落"), bar.goal_label.text)
	bar.free()


func test_top_bar_next_goal_build_when_settlements_full() -> void:
	var g := Game.new_game(data, 1)
	g.techs.assign(data.tech_order)
	var home := g.territory_center
	g.settlements = [
		{"id": "home", "x": home.x, "y": home.y},
		{"id": "s1", "x": home.x + 4, "y": home.y},
		{"id": "s2", "x": home.x + 8, "y": home.y},
	]
	g.resources["wood"] = 100.0
	g.resources["stone"] = 100.0
	var bar := TopBar.new()
	bar.refresh(g, 1)
	assert_true(bar.goal_label.text.contains("建造"), bar.goal_label.text)
	bar.free()
