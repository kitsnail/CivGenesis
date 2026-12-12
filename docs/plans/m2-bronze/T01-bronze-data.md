# T01 青铜数据

> 开始前先读 `AGENTS.md`。依赖：无。分支：`task/T01-bronze-data`。

**目标：** 把 `data/*.json` 扩展到青铜时代：新增 `bronze` 时代、7 项青铜科技、4 项建筑、1 项事件、2 位伟人，并把全局胜利科技改为 `bronze_city`。同时修改 `tests/unit/test_simulation.gd` 的胜利断言，否则 T01 完成后既有测试会红。

**为什么：** SPEC §3、§4.5。T01 只改数据；`test_simulation` 的胜利断言必须从 `writing` 改为 `bronze_city`，这是 SPEC 明确允许的既有测试修改。

**文件：**
- 新建：`data/great_people.json`
- 修改：`data/eras.json`
- 修改：`data/techs.json`
- 修改：`data/buildings.json`
- 修改：`data/events.json`
- 修改：`tests/unit/test_simulation.gd`

## 步骤

- [ ] **步骤 1：确认基线并建分支**

```bash
git status --short          # 预期：无输出
git switch main
bash scripts/test.sh | tail -1   # 预期：ALL TESTS PASSED
git switch -c task/T01-bronze-data
```

- [ ] **步骤 2：写测试**

文件 `tests/unit/test_simulation.gd`（完整内容，原样写入）：

```gdscript
extends TestCase

var data := GameData.load_from_dir("res://data")


func _game() -> Game:
	return Game.new_game(data, 1)


func test_tick_advances_year_by_era_rate() -> void:
	var g := _game()
	Simulation.tick(g)
	assert_eq(g.year, -12000 + 20)
	assert_eq(g.tick_count, 1)


func test_production_counts_job_stat() -> void:
	var g := _game()
	Simulation._produce(g)
	assert_true(float(g.stats.get("gather_total", 0.0)) > 0.0)


func test_starvation_kills_but_keeps_two() -> void:
	var g := _game()
	g.jobs = {"gatherer": 0}
	g.resources["food"] = 0.0
	for i in 30:
		Simulation._eat_and_grow(g)
	assert_eq(g.population, 2)
	assert_true(g.workers_assigned() <= g.population)


func test_growth_capped_by_housing() -> void:
	var g := _game()
	for i in 50:
		g.resources["food"] = 1000.0
		Simulation._eat_and_grow(g)
	assert_eq(g.population, Rules.housing(g))
	assert_eq(g.workers_assigned(), g.population)


func test_remove_people_takes_specialists_first() -> void:
	var g := _game()
	g.jobs = {"gatherer": 6, "woodcutter": 4}
	Simulation.remove_people(g, 3)
	assert_eq(g.population, 7)
	assert_eq(g.jobs["woodcutter"], 1)
	assert_eq(g.jobs["gatherer"], 6)


func test_research_completes_and_unlocks() -> void:
	var g := _game()
	assert_eq(Actions.set_research(g, "stone_tools"), "")
	g.resources["knowledge"] = 45.0
	Simulation._research(g)
	Simulation._unlock_completed(g)
	assert_true(g.has_tech("stone_tools"))
	assert_eq(g.current_research, "")
	assert_true(Rules.available_jobs(g).has("woodcutter"))


func test_inspiration_grants_progress_once() -> void:
	var g := _game()
	g.stats["lightning_seen"] = 1.0
	Simulation._inspirations(g)
	Simulation._inspirations(g)
	assert_eq(g.research_progress.get("fire", 0.0), 40.0)
	Simulation._unlock_completed(g)
	assert_true(g.has_tech("fire"), "full-bonus inspiration unlocks fire immediately")


func test_era_advances_on_agriculture() -> void:
	var g := _game()
	g.techs.assign(["fire", "foraging"])
	g.research_progress["agriculture"] = 300.0
	Simulation._unlock_completed(g)
	assert_eq(g.era, "agricultural")
	Simulation.tick(g)
	assert_eq(g.year, -12000 + 10, "agricultural era: 10 years per tick")


func test_victory_on_bronze_city_stops_time() -> void:
	var g := _game()
	g.techs.assign(data.tech_order.filter(func(t): return t != "bronze_city"))
	g.research_progress["bronze_city"] = 1000.0
	Simulation._unlock_completed(g)
	assert_true(g.victory)
	var year := g.year
	Simulation.tick(g)
	assert_eq(g.year, year, "no ticks after victory")


func test_event_effects() -> void:
	var g := _game()
	g.resources["food"] = 100.0
	var winter := {"id": "harsh_winter", "name": "严冬", "effects": {"resources_per_pop": {"food": -2.0}}}
	Simulation.apply_event(g, winter)
	assert_eq(g.resources["food"], 80.0)
	g.techs.assign(["clothing"])  # resist 0.5
	Simulation.apply_event(g, winter)
	assert_eq(g.resources["food"], 70.0)
	Simulation.apply_event(g, {"id": "x", "name": "x", "effects": {"population": 3}})
	assert_eq(g.population, 13)
	assert_eq(g.workers_assigned(), 13)


func test_resources_clamped_to_storage() -> void:
	var g := _game()
	g.resources["wood"] = 9999.0
	Simulation._clamp_resources(g)
	assert_eq(g.resources["wood"], Rules.BASE_STORAGE)


func test_simulation_is_deterministic() -> void:
	var a := _game()
	var b := _game()
	for i in 100:
		Simulation.tick(a)
		Simulation.tick(b)
	assert_eq(a.to_dict(), b.to_dict())


func test_assign_new_people_prefers_hunter() -> void:
	var g := _game()
	g.techs.assign(["stone_tools", "hunting"])
	g.jobs = {"gatherer": 10}
	g.population = 13
	Simulation.assign_new_people(g, 3)
	assert_eq(g.jobs["hunter"], 3)
	assert_eq(g.jobs["gatherer"], 10)
	assert_eq(g.workers_assigned(), 13)
```

- [ ] **步骤 3：运行测试，确认失败（红）**

```bash
bash scripts/test.sh; echo "exit=$?"
```

预期：含 `FAIL ... test_victory_on_bronze_city_stops_time -> expected true.`，`exit=1`。

- [ ] **步骤 4：写实现**

文件 `data/eras.json`（完整内容，原样写入）：

```json
{
  "eras": [
    {"id": "primitive",    "name": "原始时代", "years_per_tick": 20, "advance_tech": "agriculture"},
    {"id": "agricultural", "name": "农业时代", "years_per_tick": 10, "advance_tech": "writing"},
    {"id": "bronze",       "name": "青铜时代", "years_per_tick": 8,  "advance_tech": "bronze_city"}
  ],
  "start_year": -12000,
  "victory_tech": "bronze_city"
}
```

文件 `data/techs.json`（完整内容，原样写入）：

```json
{
  "techs": [
    {
      "id": "fire",
      "name": "火",
      "era": "primitive",
      "cost": 40,
      "requires": [],
      "desc": "掌控火焰：取暖、驱兽、照明。",
      "inspiration": {
        "stat": "lightning_seen",
        "threshold": 1,
        "bonus": 1.0,
        "hint": "目睹一次雷击起火"
      },
      "effects": {
        "unlock_buildings": [
          "campfire"
        ],
        "growth_bonus": 0.01
      }
    },
    {
      "id": "stone_tools",
      "name": "石器",
      "era": "primitive",
      "cost": 40,
      "requires": [],
      "desc": "打制石片，提高采集效率。",
      "inspiration": {
        "stat": "gather_total",
        "threshold": 60,
        "bonus": 0.5,
        "hint": "累计采集 60 份食物"
      },
      "effects": {
        "unlock_jobs": [
          "woodcutter"
        ],
        "job_bonus": {
          "gatherer": 0.25
        }
      }
    },
    {
      "id": "foraging",
      "name": "采集知识",
      "era": "primitive",
      "cost": 50,
      "requires": [],
      "desc": "辨识可食用的植物与果实。",
      "inspiration": {
        "stat": "gather_total",
        "threshold": 120,
        "bonus": 0.5,
        "hint": "累计采集 120 份食物"
      },
      "effects": {
        "job_bonus": {
          "gatherer": 0.25
        }
      }
    },
    {
      "id": "hunting",
      "name": "狩猎",
      "era": "primitive",
      "cost": 80,
      "requires": [
        "stone_tools"
      ],
      "desc": "集体围猎大型动物。",
      "inspiration": {
        "stat": "gather_total",
        "threshold": 100,
        "bonus": 0.7,
        "hint": "累计采集 100 份食物"
      },
      "effects": {
        "unlock_jobs": [
          "hunter"
        ],
        "unlock_buildings": [
          "hunting_camp"
        ]
      }
    },
    {
      "id": "spear",
      "name": "石矛",
      "era": "primitive",
      "cost": 120,
      "requires": [
        "hunting"
      ],
      "desc": "带石尖的长矛，狩猎更安全。",
      "inspiration": {
        "stat": "hunt_total",
        "threshold": 50,
        "bonus": 0.5,
        "hint": "累计狩猎 50 份食物"
      },
      "effects": {
        "job_bonus": {
          "hunter": 0.5
        }
      }
    },
    {
      "id": "thatch_hut",
      "name": "茅草屋",
      "era": "primitive",
      "cost": 100,
      "requires": [
        "stone_tools"
      ],
      "desc": "用树枝与茅草搭建居所。",
      "inspiration": {
        "stat": "wood_total",
        "threshold": 25,
        "bonus": 0.7,
        "hint": "累计伐木 25"
      },
      "effects": {
        "unlock_buildings": [
          "hut"
        ]
      }
    },
    {
      "id": "cooking",
      "name": "烹饪",
      "era": "primitive",
      "cost": 120,
      "requires": [
        "fire"
      ],
      "desc": "熟食更易消化，人口增长更快。",
      "inspiration": {},
      "effects": {
        "growth_bonus": 0.02,
        "job_bonus": {
          "gatherer": 0.1,
          "hunter": 0.1
        }
      }
    },
    {
      "id": "clothing",
      "name": "兽皮衣物",
      "era": "primitive",
      "cost": 140,
      "requires": [
        "hunting"
      ],
      "desc": "抵御严寒。",
      "inspiration": {},
      "effects": {
        "event_resist": {
          "harsh_winter": 0.5
        }
      }
    },
    {
      "id": "oral_tradition",
      "name": "口述传统",
      "era": "primitive",
      "cost": 160,
      "requires": [
        "fire"
      ],
      "desc": "围着篝火讲述经验与故事。",
      "inspiration": {
        "stat": "gather_total",
        "threshold": 150,
        "bonus": 0.6,
        "hint": "累计采集 150 份食物"
      },
      "effects": {
        "unlock_jobs": [
          "elder"
        ],
        "knowledge_bonus": 0.25
      }
    },
    {
      "id": "quarrying",
      "name": "采石",
      "era": "primitive",
      "cost": 120,
      "requires": [
        "stone_tools"
      ],
      "desc": "从山丘开采石料。",
      "inspiration": {},
      "effects": {
        "unlock_jobs": [
          "stonecutter"
        ]
      }
    },
    {
      "id": "bow",
      "name": "弓箭",
      "era": "primitive",
      "cost": 300,
      "requires": [
        "spear"
      ],
      "desc": "远程狩猎。",
      "inspiration": {
        "stat": "hunt_total",
        "threshold": 300,
        "bonus": 0.5,
        "hint": "累计狩猎 300 份食物"
      },
      "effects": {
        "job_bonus": {
          "hunter": 0.5
        }
      }
    },
    {
      "id": "tribal_council",
      "name": "部落议事",
      "era": "primitive",
      "cost": 240,
      "requires": [
        "oral_tradition"
      ],
      "desc": "长老议事，部落可管理更大的领地。",
      "inspiration": {},
      "effects": {
        "territory_radius": 1
      }
    },
    {
      "id": "canoe",
      "name": "独木舟",
      "era": "primitive",
      "cost": 200,
      "requires": [
        "stone_tools"
      ],
      "desc": "掏空树干做船，在水边捕鱼。",
      "inspiration": {},
      "effects": {
        "unlock_jobs": [
          "fisher"
        ]
      }
    },
    {
      "id": "agriculture",
      "name": "农业",
      "era": "agricultural",
      "cost": 300,
      "requires": [
        "foraging",
        "fire"
      ],
      "desc": "播种与收获，人类定居的开端。",
      "inspiration": {
        "stat": "gather_total",
        "threshold": 600,
        "bonus": 0.3,
        "hint": "累计采集 600 份食物"
      },
      "effects": {
        "unlock_jobs": [
          "farmer"
        ],
        "unlock_buildings": [
          "farm"
        ]
      }
    },
    {
      "id": "pottery",
      "name": "陶器",
      "era": "agricultural",
      "cost": 440,
      "requires": [
        "agriculture"
      ],
      "desc": "烧制陶罐储存粮食。",
      "inspiration": {},
      "effects": {
        "unlock_buildings": [
          "granary"
        ]
      }
    },
    {
      "id": "animal_husbandry",
      "name": "畜牧",
      "era": "agricultural",
      "cost": 500,
      "requires": [
        "agriculture",
        "hunting"
      ],
      "desc": "驯养动物。",
      "inspiration": {
        "stat": "hunt_total",
        "threshold": 500,
        "bonus": 0.3,
        "hint": "累计狩猎 500 份食物"
      },
      "effects": {
        "unlock_buildings": [
          "pasture"
        ]
      }
    },
    {
      "id": "irrigation",
      "name": "灌溉",
      "era": "agricultural",
      "cost": 600,
      "requires": [
        "agriculture"
      ],
      "desc": "引河水灌溉农田。",
      "inspiration": {
        "stat": "farm_total",
        "threshold": 200,
        "bonus": 0.4,
        "hint": "累计耕种收获 200 份食物"
      },
      "effects": {
        "job_bonus": {
          "farmer": 0.5
        }
      }
    },
    {
      "id": "mud_brick",
      "name": "泥砖",
      "era": "agricultural",
      "cost": 540,
      "requires": [
        "pottery",
        "thatch_hut"
      ],
      "desc": "晒制泥砖，建造更坚固的房屋。",
      "inspiration": {},
      "effects": {
        "unlock_buildings": [
          "brick_house"
        ]
      }
    },
    {
      "id": "weaving",
      "name": "纺织",
      "era": "agricultural",
      "cost": 500,
      "requires": [
        "agriculture",
        "clothing"
      ],
      "desc": "织布制衣。",
      "inspiration": {},
      "effects": {
        "growth_bonus": 0.01,
        "event_resist": {
          "harsh_winter": 0.25
        }
      }
    },
    {
      "id": "calendar",
      "name": "历法",
      "era": "agricultural",
      "cost": 700,
      "requires": [
        "agriculture",
        "oral_tradition"
      ],
      "desc": "观察天象，把握农时。",
      "inspiration": {
        "stat": "elder_total",
        "threshold": 150,
        "bonus": 0.4,
        "hint": "长老累计产出 150 知识"
      },
      "effects": {
        "job_bonus": {
          "farmer": 0.25
        }
      }
    },
    {
      "id": "writing",
      "name": "文字",
      "era": "agricultural",
      "cost": 1200,
      "requires": [
        "calendar",
        "pottery",
        "tribal_council"
      ],
      "desc": "刻画符号记录语言——文明的曙光。",
      "inspiration": {
        "stat": "elder_total",
        "threshold": 200,
        "bonus": 0.5,
        "hint": "长老累计产出 200 知识"
      },
      "effects": {
        "knowledge_bonus": 0.5
      }
    },
    {
      "id": "settlement",
      "name": "聚落",
      "era": "bronze",
      "cost": 950,
      "requires": [
        "writing"
      ],
      "desc": "在合适的地点建立新的聚落。",
      "inspiration": {
        "stat": "wood_total",
        "threshold": 200,
        "bonus": 0.5,
        "hint": "累计伐木 200"
      },
      "effects": {
        "settlement_limit": 1,
        "settlement_cost": {
          "wood": 30,
          "stone": 20
        }
      }
    },
    {
      "id": "bronze_working",
      "name": "青铜冶炼",
      "era": "bronze",
      "cost": 1000,
      "requires": [
        "writing",
        "quarrying"
      ],
      "desc": "冶炼青铜，制作更精良的工具。",
      "inspiration": {
        "stat": "stone_total",
        "threshold": 300,
        "bonus": 0.5,
        "hint": "累计采石 300"
      },
      "effects": {
        "job_bonus": {
          "stonecutter": 0.5
        },
        "unlock_buildings": [
          "bronze_workshop"
        ]
      }
    },
    {
      "id": "roads",
      "name": "道路",
      "era": "bronze",
      "cost": 1000,
      "requires": [
        "settlement"
      ],
      "desc": "铺设道路，把聚落连成一体。",
      "inspiration": {
        "stat": "stone_total",
        "threshold": 250,
        "bonus": 0.5,
        "hint": "累计采石 250"
      },
      "effects": {
        "unlock_buildings": [
          "road"
        ]
      }
    },
    {
      "id": "city",
      "name": "城市",
      "era": "bronze",
      "cost": 1500,
      "requires": [
        "settlement",
        "bronze_working"
      ],
      "desc": "建造城市，容纳更多人口。",
      "inspiration": {
        "stat": "wood_total",
        "threshold": 400,
        "bonus": 0.4,
        "hint": "累计伐木 400"
      },
      "effects": {
        "settlement_limit": 1,
        "unlock_buildings": [
          "city"
        ],
        "growth_bonus": 0.02
      }
    },
    {
      "id": "trade",
      "name": "贸易",
      "era": "bronze",
      "cost": 1400,
      "requires": [
        "roads",
        "city"
      ],
      "desc": "聚落之间交换货物。",
      "inspiration": {
        "stat": "wood_total",
        "threshold": 500,
        "bonus": 0.4,
        "hint": "累计伐木 500"
      },
      "effects": {
        "unlock_buildings": [
          "market"
        ],
        "trade_bonus": 0.5
      }
    },
    {
      "id": "great_people",
      "name": "伟人",
      "era": "bronze",
      "cost": 1900,
      "requires": [
        "city",
        "trade"
      ],
      "desc": "杰出人物推动文明。",
      "inspiration": {
        "stat": "elder_total",
        "threshold": 400,
        "bonus": 0.5,
        "hint": "长老累计产出 400 知识"
      },
      "effects": {}
    },
    {
      "id": "bronze_city",
      "name": "青铜城市",
      "era": "bronze",
      "cost": 1000,
      "requires": [
        "great_people",
        "trade",
        "roads"
      ],
      "desc": "青铜时代的城市，文明的里程碑。",
      "inspiration": {
        "stat": "stone_total",
        "threshold": 600,
        "bonus": 0.7,
        "hint": "累计采石 600"
      },
      "effects": {
        "housing": 10,
        "growth_bonus": 0.02,
        "knowledge_bonus": 0.2
      }
    }
  ]
}
```

文件 `data/buildings.json`（完整内容，原样写入）：

```json
{
  "buildings": [
    {"id": "campfire",      "name": "篝火",   "cost": {"wood": 10},              "terrains": ["plains", "grassland", "forest", "hills"], "limit": 1, "effects": {"growth_bonus": 0.02}},
    {"id": "hut",           "name": "茅草屋", "cost": {"wood": 20},              "terrains": ["plains", "grassland", "forest", "hills"], "limit": 0, "effects": {"housing": 5}},
    {"id": "hunting_camp",  "name": "狩猎营地", "cost": {"wood": 15},            "terrains": ["forest", "grassland"], "limit": 3, "effects": {"job_bonus": {"hunter": 0.2}, "job_capacity_bonus": {"hunter": 2}}},
    {"id": "granary",       "name": "粮仓",   "cost": {"wood": 20, "stone": 20}, "terrains": ["plains", "grassland", "hills"], "limit": 0, "effects": {"storage": {"food": 200}}},
    {"id": "farm",          "name": "农田",   "cost": {"wood": 10},              "terrains": ["plains", "grassland"], "limit": 0, "effects": {}},
    {"id": "pasture",       "name": "牧场",   "cost": {"wood": 20},              "terrains": ["plains", "grassland", "hills"], "limit": 0, "effects": {"produce": {"food": 3.0}}},
    {"id": "brick_house",   "name": "泥砖房", "cost": {"wood": 10, "stone": 15}, "terrains": ["plains", "grassland", "hills"], "limit": 0, "effects": {"housing": 10}},
    {"id": "bronze_workshop", "name": "青铜工坊", "cost": {"wood": 20, "stone": 30}, "terrains": ["plains", "grassland", "hills"], "limit": 0, "effects": {"job_bonus": {"stonecutter": 0.2}}},
    {"id": "city",          "name": "城市",   "cost": {"wood": 40, "stone": 50}, "terrains": ["plains", "grassland"], "limit": 1, "effects": {"housing": 20, "growth_bonus": 0.02, "storage": {"food": 100}}},
    {"id": "road",          "name": "道路",   "cost": {"wood": 5, "stone": 5},   "terrains": ["plains", "grassland", "hills"], "limit": 0, "road": true, "effects": {}},
    {"id": "market",        "name": "集市",   "cost": {"wood": 20, "stone": 10}, "terrains": ["plains", "grassland"], "limit": 0, "effects": {"trade_bonus": 0.25}}
  ]
}
```

文件 `data/events.json`（完整内容，原样写入）：

```json
{
  "events": [
    {"id": "lightning_fire", "name": "雷击森林起火", "chance": 0.06, "requires_tech": "", "forbids_tech": "fire",
     "text": "雷电劈中了森林，族人第一次近距离看到了火焰。", "effects": {"stats": {"lightning_seen": 1}}},
    {"id": "harsh_winter", "name": "严冬", "chance": 0.04, "requires_tech": "", "forbids_tech": "",
     "text": "严冬来袭，食物储备大量消耗。", "effects": {"resources_per_pop": {"food": -2.0}}},
    {"id": "bountiful_season", "name": "丰饶之季", "chance": 0.05, "requires_tech": "", "forbids_tech": "",
     "text": "果实累累，猎物丰盛。", "effects": {"resources": {"food": 30}}},
    {"id": "sickness", "name": "疾病", "chance": 0.02, "requires_tech": "", "forbids_tech": "",
     "text": "一场疾病在部落中蔓延。", "effects": {"population_fraction": -0.1}},
    {"id": "wandering_family", "name": "流浪的家族", "chance": 0.03, "requires_tech": "fire", "forbids_tech": "",
     "text": "被篝火吸引，一个流浪家族加入了部落。", "effects": {"population": 3}},
    {"id": "trade_caravan", "name": "商队来访", "chance": 0.03, "requires_tech": "trade", "forbids_tech": "",
     "text": "一支商队带来了货物与消息。", "effects": {"resources": {"food": 20, "wood": 10}}}
  ]
}
```

文件 `data/great_people.json`（完整内容，原样写入）：

```json
{
  "great_people": [
    {"id": "architect", "name": "建筑师", "unlock_tech": "great_people",
     "desc": "设计城市与道路，住房与人口增长提高。", "effects": {"housing": 5, "growth_bonus": 0.01}},
    {"id": "merchant", "name": "商人", "unlock_tech": "trade",
     "desc": "组织聚落间贸易，贸易收益提高。", "effects": {"trade_bonus": 0.5}}
  ]
}
```

- [ ] **步骤 5：运行测试，确认通过（绿）**

```bash
bash scripts/test.sh; echo "exit=$?"
```

预期最后两行：`RESULT passed=65 failed=0` / `ALL TESTS PASSED`，`exit=0`。输出中不得出现 `SCRIPT ERROR` 或 `ERROR:`。

- [ ] **步骤 6：额外验证**

```bash
bash scripts/test.sh test_game_data | tail -3   # 预期：RESULT passed=5 failed=0 / ALL TESTS PASSED
```

- [ ] **步骤 7：提交并合并**

```bash
git add -A
git status --short   # 核对：只有本任务的文件及其 .uid
git commit -m "<type>(<scope>): <描述>"
git switch main
git merge --no-ff task/T01-bronze-data -m "merge: T01 青铜数据"
bash scripts/test.sh | tail -2
```

## 完成标准

- [ ] `bash scripts/test.sh` 输出 `RESULT passed=65 failed=0` 与 `ALL TESTS PASSED`
- [ ] 本任务列出的验证命令输出与预期一致
- [ ] `git status` 干净，已合并，README 状态已更新
- [ ] 按 AGENTS.md §8 报告

## 常见错误

- JSON 数字一律是 float；`cost` 等比较时用 `float()`。
- `great_people.json` 在 T01 只是写入文件，`GameData` 尚未加载它（T02 才加载）。
- 不要修改 `tests/unit/test_balance.gd` 的 `MIN_TICKS`/`MAX_TICKS`。
