extends PlacementScreen
## Dev-only demo of the placement screen with a fake roster built from `monsters.csv` (the real
## roster comes from PlayerState, contract C3). Run it with: godot res://scenes/placement/placement_demo.tscn


func _ready() -> void:
	super()
	var catalog := MonsterCatalog.load_from(DataLoader.new())
	var ids := catalog.ids()
	var roster: Array[Dictionary] = []
	var elements := {}
	for i in CombatLogValidator.PLAYER_TEAM_SIZE:
		var id: String = ids[i % ids.size()]
		roster.append({"monster_id": id, "level": 1})
		elements[id] = catalog.get_def(id).element
	setup(roster, elements)
	team_confirmed.connect(func(team: Array[Dictionary]) -> void: print(JSON.stringify(team)))
