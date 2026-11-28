class_name CombatUnit
extends RefCounted
## The changing state of one monster during a fight. Its stats come from a MonsterDef, which
## it never changes; each unit of the same monster has its own state.

var definition: MonsterDef
var max_hp: int
var hp: int
var energy := 0
var max_energy: int


## `max_energy` is the energy needed for the ultimate, read from data (MonsterCatalog.energy_max).
func _init(p_definition: MonsterDef, p_max_energy: int) -> void:
	definition = p_definition
	max_hp = definition.hp
	hp = max_hp
	max_energy = p_max_energy


func is_alive() -> bool:
	return hp > 0


func is_energy_full() -> bool:
	return energy >= max_energy


## Removes `amount` HP (never below 0). Returns the HP left.
func take_damage(amount: int) -> int:
	hp = maxi(0, hp - maxi(0, amount))
	return hp


## Restores `amount` HP (never above max_hp). Returns the new HP.
func heal(amount: int) -> int:
	hp = mini(max_hp, hp + maxi(0, amount))
	return hp


## Adds a signed `delta` to the energy, kept within [0, max_energy]. Returns the new energy.
func add_energy(delta: int) -> int:
	energy = clampi(energy + delta, 0, max_energy)
	return energy
