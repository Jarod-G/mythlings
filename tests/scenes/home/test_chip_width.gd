extends GutTest
## The camp's currency chips hold on 360 wide (#921).

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200


func test_three_digit_thousands_stay_on_screen() -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	for currency: String in data["currencies"]:
		if currency != "essences":
			data["currencies"][currency] = 899900
	var main: Control = load(MAIN).instantiate()
	main.player = PlayerState.from_dict(data)
	main.clock = func() -> int: return NOW
	main.quit_app = func() -> void: pass
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(main)
	await wait_process_frames(3)
	for currency: String in data["currencies"]:
		var chip: CurrencyChip = main.get_home().get_chip(currency)
		if chip and chip.is_visible_in_tree():
			assert_lte(chip.get_global_rect().end.x - frame.global_position.x, 360.0, currency)
