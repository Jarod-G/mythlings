extends GutTest
## Notices wait for the end of a fight, then play one at a time (#901).

var _host: Control


func before_each() -> void:
	_host = Control.new()
	_host.size = Vector2(360, 640)
	add_child_autofree(_host)


func after_each() -> void:
	Toast.release(get_tree())


func test_held_notices_all_play_in_turn() -> void:
	Toast.hold(get_tree())
	var first := Toast.show_on(_host, "un")
	var second := Toast.show_on(_host, "deux")
	assert_false(first.visible or second.visible)
	Toast.release(get_tree())
	assert_true(first.visible)
	assert_false(second.visible)
	var third := Toast.show_on(_host, "trois")
	assert_false(third.visible, "behind those kept back")
	first.free()
	await wait_process_frames(2)
	assert_true(second.visible)
	assert_false(third.visible)


func test_a_fight_holds_them_and_closing_it_releases_them() -> void:
	var fight: FightScreen = preload("res://scenes/fight/fight_screen.tscn").instantiate()
	_host.add_child(fight)
	var player := []
	var enemy := []
	for i in 5:
		player.append({"monster_id": "ember_fox", "level": 1, "row": i / 3, "col": i % 3})
		enemy.append({"monster_id": "hollow_slime", "source": "enemies", "level": 1,
				"row": i / 3, "col": i % 3})
	var input := {"version": 1, "mode": "tower", "seed": 42,
			"teams": {"player": player, "enemy": enemy}}
	assert_true(fight.start(input, FightScreen.load_engine(), FightScreen.load_elements()))
	var toast := Toast.show_on(_host, "Nouveau titre", "reward")
	assert_false(toast.visible)
	fight.free()
	assert_true(toast.visible)
