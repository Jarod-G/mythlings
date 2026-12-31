class_name CombatUnit
extends RefCounted
## The changing state of one monster during a fight. Its stats come from a MonsterDef, which
## it never changes; each unit of the same monster has its own state.

var definition: MonsterDef
var max_hp: int
var hp: int
var energy := 0
var max_energy: int
var shield := 0

## Set by CombatEngine for a fight: C1 uid (`p0`…`e4`), side, cell `Vector2i(col, row)` (Grid),
## input level, action gauge points, and the seeded tie-break rank (lower acts first).
var uid := ""
var side := ""
var cell := Vector2i(-1, -1)
var level := 1
var gauge := 0
var tie_rank := 0
## C1 pre-combat orders (CombatOrders values).
var target_order := "closest"
var ultimate_order := "asap"
## Running statuses: status -> {"until": tick it expires at, "cause": C1 cause}.
var statuses := {}
## Lineage synergy of the unit (Lineages): effect -> value. The next three are what is left of its
## one-time bonuses: a hit to cancel, a control to dodge, the energy its next ultimate costs.
var synergy := {}
## Unit bonuses of its talents (Talents.combat_effects), same effect names.
## effect -> value of its unique relic (UniqueRelics), like `talent_effects`.
var relic_effects := {}
var talent_effects := {}
## Titan phase from 1, 0 for any other unit; BossRules effect -> value from the phases and affix.
var phase := 0
var boss_bonus := {}
var cancels_hit := false
var dodges_control := false
## Cannot be targeted (the `hidden` level rule).
var hidden := false
var ultimate_cost: int


## `max_energy` is the energy needed for the ultimate, read from data (MonsterCatalog.energy_max).
func _init(p_definition: MonsterDef, p_max_energy: int) -> void:
	definition = p_definition
	max_hp = definition.hp
	hp = max_hp
	max_energy = p_max_energy
	ultimate_cost = p_max_energy


func is_alive() -> bool:
	return hp > 0


func is_energy_full() -> bool:
	return energy >= max_energy


func has_status(status: String) -> bool:
	return statuses.has(status)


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


## C1 unit reference: `{"uid", "side", "row", "col"}`.
func ref() -> Dictionary:
	return {"uid": uid, "side": side, "row": cell.y, "col": cell.x}
