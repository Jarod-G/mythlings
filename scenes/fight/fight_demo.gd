extends FightScreen
## Dev-only demo of a full fight with the real engine and data: the same input every time, so
## "Replay" must give the same fight. Run it with: godot res://scenes/fight/fight_demo.tscn

const DEMO_SEED := 20261129
const TEAM := [["ember_fox", 0, 0], ["tide_sprite", 0, 1], ["ember_fox", 0, 2],
		["tide_sprite", 1, 0], ["ember_fox", 1, 1]]
const ENEMIES := [["hollow_slime", 0, 0], ["hollow_slime", 0, 1], ["hollow_slime", 0, 2],
		["hollow_slime", 1, 0], ["hollow_slime", 1, 2]]


func _ready() -> void:
	super()
	start({
		"version": 1, "mode": "tower", "seed": DEMO_SEED,
		"teams": {"player": _units(TEAM, "monsters"), "enemy": _units(ENEMIES, "enemies")},
	}, FightScreen.load_engine(), FightScreen.load_elements())


static func _units(specs: Array, source: String) -> Array:
	return specs.map(func(s: Array) -> Dictionary:
		return {"monster_id": s[0], "source": source, "level": 1, "row": s[1], "col": s[2]})
