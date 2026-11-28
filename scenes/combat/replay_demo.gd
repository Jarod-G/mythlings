extends CombatReplay
## Dev-only demo of the replay scene with the contract C1 example log (fake log, no engine).
## Run it with: godot res://scenes/combat/replay_demo.tscn

const DEMO_LOG_PATH := "res://tests/fixtures/combat/c1_example_log.json"
## Sample elements for the example's monster ids, only so the badges differ.
const DEMO_ELEMENTS := {
	"ember_fox": "flame", "granite_ram": "rock", "lantern_wisp": "light", "tide_sprite": "tide",
	"storm_hare": "storm", "hollow_moth": "mist", "hollow_crab": "tide", "hollow_wisp": "mist",
	"hollow_owl": "storm",
}


func _ready() -> void:
	super()
	finished.connect(func(_end: Dictionary) -> void: get_tree().create_timer(2.0).timeout.connect(_restart))
	_restart()


func _restart() -> void:
	setup(JSON.parse_string(FileAccess.get_file_as_string(DEMO_LOG_PATH)), DEMO_ELEMENTS, true)
