class_name TypeChart
extends RefCounted
## Element matchups (GDD §4): primal triangle Flame > Sylve > Tide > Flame, celestial triangle
## Rock > Storm > Frost > Rock, neutral between the triangles; Light and Mist fight each other
## (mutual advantage, human decision on #10) and are neutral against everything else.
## Multipliers are read from `balance.csv`.

const ADVANTAGE := "advantage"
const NEUTRAL := "neutral"
const DISADVANTAGE := "disadvantage"

const ADVANTAGE_ID := "type_advantage_multiplier"
const DISADVANTAGE_ID := "type_disadvantage_multiplier"

## Attacker element -> the elements it has the advantage against.
const BEATS := {
	"flame": ["sylve"],
	"sylve": ["tide"],
	"tide": ["flame"],
	"rock": ["storm"],
	"storm": ["frost"],
	"frost": ["rock"],
	"light": ["mist"],
	"mist": ["light"],
}

var advantage_multiplier := 1.0
var disadvantage_multiplier := 1.0


func _init(loader: DataLoader, balance: Dictionary) -> void:
	advantage_multiplier = _value(loader, balance, ADVANTAGE_ID)
	disadvantage_multiplier = _value(loader, balance, DISADVANTAGE_ID)


## The C1 `effectiveness` of an attack from `attacker` on `defender` (element ids).
func relation(attacker: String, defender: String) -> String:
	if defender in BEATS.get(attacker, []):
		return ADVANTAGE
	if attacker in BEATS.get(defender, []):
		return DISADVANTAGE
	return NEUTRAL


## Damage multiplier of an attack from `attacker` on `defender`.
func multiplier(attacker: String, defender: String) -> float:
	match relation(attacker, defender):
		ADVANTAGE:
			return advantage_multiplier
		DISADVANTAGE:
			return disadvantage_multiplier
	return 1.0


static func _value(loader: DataLoader, balance: Dictionary, id: String) -> float:
	if not balance.has(id):
		loader.errors.append("balance: missing value \"%s\"" % id)
		return 1.0
	return balance[id]["value"]
