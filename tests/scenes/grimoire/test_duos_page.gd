extends GutTest
## #800: the "Duos" page of the Grimoire.

const GRIMOIRE := preload("res://scenes/grimoire/grimoire_screen.tscn")
const NOW := 1796083200

var screen: GrimoireScreen
var state: PlayerState


func before_each() -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	for id in ["sun_cobra", "bennu_phoenix", "tanuki_drummer"]:
		data["monsters"][id] = PlayerState._new_monster(NOW)
	data["duos_seen"] = ["solar_court"]
	state = PlayerState.from_dict(data)
	var frame := Control.new()
	frame.size = Vector2(360, 568)
	frame.theme = load("res://ui/themes/main_theme.tres")
	add_child_autofree(frame)
	screen = GRIMOIRE.instantiate()
	frame.add_child(screen)
	screen.setup(DataLoader.new())
	screen.clock = func() -> int: return NOW
	screen.show_state(state)
	screen.get_duos_button().pressed.emit()
	await wait_process_frames(3)


func test_the_count_and_one_card_per_link_the_found_first() -> void:
	var page := screen.get_duos_page()
	assert_eq(screen.get_duos_button().text, "Duos 1/8")
	assert_eq(page.get_count_text(), "1 / 8")
	assert_eq(page.get_card_ids().size(), 8)
	assert_eq(page.get_card_ids()[0], "solar_court")


func test_a_found_duo_is_named_the_others_are_a_hint() -> void:
	var page := screen.get_duos_page()
	assert_eq(page.get_card_texts("solar_court"), ["La cour du soleil", "Soigne toute l'équipe"])
	assert_eq(page.get_card_texts("forest_night"), ["? ? ?",
			"« Quand le tambour résonne, les petits esprits sortent des troncs… »"])


func test_only_owned_monsters_show_their_colours() -> void:
	var page := screen.get_duos_page()
	var portraits := page.get_card("forest_night").find_children("*", "Control", true, false) \
			.filter(func(c: Node) -> bool: return c is MonsterPortrait)
	assert_eq(portraits.map(func(p: MonsterPortrait) -> bool: return p.is_silhouette()),
			[false, true])


func test_cards_fit_the_width_and_back_closes() -> void:
	var page := screen.get_duos_page()
	for id: String in page.get_card_ids():
		var rect := page.get_card(id).get_global_rect()
		assert_between(rect.end.x, 0.0, 360.0, id)
	assert_gte(page.get_close_button().size.x, 44.0)
	assert_true(screen.is_completion_shown())
	screen.go_back()
	assert_false(screen.is_completion_shown())
