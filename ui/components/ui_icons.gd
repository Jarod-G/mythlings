class_name UiIcons
extends RefCounted
## The pixel icons of the interface (E10-1), drawn by `tools/icons/build_icons.gd`: roles, stats,
## currencies, modes and the lock, at 16 and 24 px. Element icons are `ElementBadge`'s.

const PATH := "res://assets/sprites/ui/icons/%s_%d.png"
const SIZES: Array[int] = [16, 24]
const IDS: Array[String] = [
	"role_guardian", "role_blade", "role_arcanist", "role_support", "role_binder", "role_stalker",
	"stat_hp", "stat_atk", "stat_def", "stat_spd",
	"currency_gold", "currency_essences", "currency_scales", "currency_mist_shards",
	"currency_awakening_shards", "currency_souls", "currency_fragments",
	"currency_cloth", "currency_mist_thread", "xp_storyteller", "alert",
	"mode_campaign", "mode_well", "mode_echo", "mode_titan", "mode_expeditions", "mode_quests", "mode_mine", "mode_garden", "mode_fishing", "garden_sprout", "garden_plant",
	"tool_dynamite", "tool_drill", "tool_lantern", "mine_chest", "mine_page",
	"nav_team", "nav_storyteller", "nav_grimoire", "nav_adventure", "nav_home", "nav_events", "nav_shop",
	"menu_settings", "menu_edit", "menu_ranking", "menu_pause", "menu_mark_on", "menu_mark_off",
	"menu_letter", "menu_help", "note_new", "note_improved", "note_fixed",
	"skill_passive", "skill_ultimate", "skill_attack",
	"result_replay",
	"status_stun", "status_slow", "status_taunt",
	"lock", "star_off", "star_awakened", "plus", "mode_race", "mode_auto",
	"atelier_craft", "atelier_fuse", "atelier_forge", "atelier_recycle",
]


## The icon `id` at `size` px, null for an unknown one.
static func texture(id: String, size := 16) -> Texture2D:
	var path := PATH % [id, size]
	return load(path) if ResourceLoader.exists(path) else null
