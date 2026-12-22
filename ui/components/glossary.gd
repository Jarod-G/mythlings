class_name Glossary
extends RefCounted
## The glossary terms (E10-6): `glossary.<term>.title` and `.text` in `strings.csv`.

const TERMS: Array[String] = [
	"flame",
	"tide",
	"sylve",
	"rock",
	"storm",
	"frost",
	"guardian",
	"blade",
	"arcanist",
	"support",
	"binder",
	"stalker",
	"totem_beast",
	"colossus",
	"wandering_spirit",
	"sylph",
	"drac",
	"hollow",
	"hp",
	"atk",
	"def",
	"spd",
	"energy",
	"ultimate",
	"stars",
	"relics",
	"talents",
	"gold",
	"essences",
	"fragments",
	"scales",
	"mist_shards",
	"awakening_shards",
	"souls",
	"cloth",
	"mist_thread",
	"storyteller_bonus",
	"xp_storyteller",
	"thread_of_fate",
	"hidden_links",
	"rarity",
	"arena",
]


static func title_key(term: String) -> String:
	return "glossary.%s.title" % term


static func text_key(term: String) -> String:
	return "glossary.%s.text" % term
