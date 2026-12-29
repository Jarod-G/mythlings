extends GutTest
## E4 #736: the Grimoire sheet switches between the two colours of a monster that has both.

const GRIMOIRE := preload("res://scenes/grimoire/grimoire_screen.tscn")


func test_the_switch_and_the_counter() -> void:
	var state := PlayerState.new_game(1000)
	var data := state.to_dict()
	var monster := PlayerState._new_monster(1000)
	monster.merge({"rare_colours": true, "rare_shown": true}, true)
	data["monsters"]["ember_fox"] = monster
	state = PlayerState.from_dict(data)
	assert_not_null(state)
	var screen: GrimoireScreen = GRIMOIRE.instantiate()
	add_child_autofree(screen)
	screen.setup(DataLoader.new())
	screen.show_state(state)
	assert_eq(screen.get_rare_count_text(), tr("ui.grimoire.rare_count") % [1, 36])
	screen.open_sheet("ember_fox")
	var button: Button = screen.get_sheet().get_colours_button()
	assert_true(button.visible)
	assert_eq(button.text, tr("ui.grimoire.colours_rare"))
	button.button_pressed = false
	assert_false(state.get_monster("ember_fox")["rare_shown"])
	assert_eq(button.text, tr("ui.grimoire.colours_usual"))


## #889: the switch of the awakened form comes with the last star.
func test_the_form_switch_at_the_last_star() -> void:
	var data := PlayerState.new_game(1000).to_dict()
	var monster := PlayerState._new_monster(1000)
	monster["stars"] = PlayerState.STARS_MAX
	data["monsters"]["ember_fox"] = monster
	var state := PlayerState.from_dict(data)
	var screen: GrimoireScreen = GRIMOIRE.instantiate()
	add_child_autofree(screen)
	screen.setup(DataLoader.new())
	screen.show_state(state)
	screen.open_sheet("ember_fox")
	var button: Button = screen.get_sheet().get_form_button()
	assert_true(button.visible)
	button.button_pressed = false
	assert_false(state.get_monster("ember_fox")["awakened_shown"])
	assert_eq(button.text, tr("ui.grimoire.form_hidden"))
