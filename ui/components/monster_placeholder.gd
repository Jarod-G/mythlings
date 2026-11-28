@tool
class_name MonsterPlaceholder
extends VBoxContainer
## Placeholder for a monster until the sprites exist (E8-4): element badge, HP bar and
## energy bar. The bars show the ratio current / max as 0 to 100; the values come from the
## combat log (contract C1 `hp` / `max_hp`, `energy` / `max_energy`). Display only.

@export var element_id := "":
	set(value):
		element_id = value
		if is_node_ready():
			_badge.element_id = value

@onready var _badge: ElementBadge = $Badge
@onready var _hp_bar: ProgressBar = $HpBar
@onready var _energy_bar: ProgressBar = $EnergyBar


func _ready() -> void:
	_badge.element_id = element_id


func set_hp(hp: int, max_hp: int) -> void:
	_hp_bar.value = ratio_percent(hp, max_hp)


func set_energy(energy: int, max_energy: int) -> void:
	_energy_bar.value = ratio_percent(energy, max_energy)


func get_hp_percent() -> float:
	return _hp_bar.value


func get_energy_percent() -> float:
	return _energy_bar.value


## `value / max_value` as 0 to 100, clamped; 0 when `max_value` is not positive.
static func ratio_percent(value: int, max_value: int) -> float:
	if max_value <= 0:
		return 0.0
	return clampf(100.0 * value / max_value, 0.0, 100.0)
