extends GutTest
## One enabled honey button per screen (#932); lists of claims excepted.

const NOW := 1796083200
const TEAM := ["ember_fox", "tide_sprite", "granite_ram", "lantern_wisp", "storm_hare"]

var _main: Control


func before_each() -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	data["storyteller"]["rank"] = 40
	var stars := {}
	for i in range(1, 21):
		stars["dunes_%02d" % i] = 3
	data["campaign"]["stars"] = stars
	for i in TEAM.size():
		var monster := PlayerState._new_monster(NOW)
		data["monsters"][TEAM[i]] = monster
		data["team"].append({"monster_id": TEAM[i], "row": floori(i / 3.0), "col": i % 3})
	_main = load("res://scenes/main.tscn").instantiate()
	_main.player = PlayerState.from_dict(data)
	_main.clock = func() -> int: return NOW
	_main.quit_app = func() -> void: pass
	add_child_autofree(_main)


func _honey() -> Array:
	return _main.find_children("*", "Button", true, false).filter(func(button: Button) -> bool:
		return button.theme_type_variation == &"PrimaryButton" and button.is_visible_in_tree() \
				and not button.disabled)


func test_each_main_screen_has_at_most_one() -> void:
	var screens := {
		"home": func() -> void: _main.show_home(),
		"team": func() -> void: _main.show_team_editor("home"),
		"placement": func() -> void: _main.show_placement(),
		"sheet": func() -> void:
			_main.show_tab("grimoire")
			_main.find_children("*", "Control", true, false).filter(func(node: Node) -> bool:
				return node is GrimoireScreen)[0].open_sheet("tide_sprite"),
		"leaderboard": func() -> void: _main.show_leaderboard("well", "events"),
		"storyteller": func() -> void: _main.show_tab("storyteller"),
		"grimoire": func() -> void: _main.show_tab("grimoire"),
		"events": func() -> void: _main.show_tab("events"),
		"shop": func() -> void: _main.show_tab("shop"),
		"catch_up": func() -> void: _main.show_tab("catch_up"),
		"well": func() -> void: _main.show_tab("well"),
		"titan": func() -> void: _main.show_tab("titan"),
		"echo": func() -> void: _main.show_tab("echo"),
		"arena": func() -> void: _main.show_tab("arena"),
		"mine": func() -> void: _main.show_tab("mine"),
		"garden": func() -> void: _main.show_tab("garden"),
		"fishing": func() -> void: _main.show_tab("fishing"),
		"race": func() -> void: _main.show_tab("race"),
		"challenge": func() -> void: _main.show_tab("challenge"),
		"campaign": func() -> void: _main.show_campaign(),
		"dailies": func() -> void: _main.show_dailies(),
		"profile": func() -> void: _main.show_profile(),
	}
	for screen: String in screens:
		_main.show_home()
		screens[screen].call()
		await wait_process_frames(3)
		var texts := _honey().map(func(b: Button) -> String: return "%s:%s" % [b.name, b.text])
		assert_lte(texts.size(), 1, "%s %s" % [screen, texts])
