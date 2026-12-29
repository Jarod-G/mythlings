class_name FriendshipCard
extends GamePopup
## The friendship of one monster (#862, `friendship_card.png`): hearts, the way to the next one,
## what it opens, the petting of the day, its page and "Caresser". Display only.

signal pet_requested
signal page_requested

var _hearts := HeartsRow.new(28.0)
var _bar := ProgressBar.new()
var _way := GamePopup.make_line(&"SmallLabel")
var _next := GamePopup.make_line()
var _petting := GamePopup.make_line(&"SmallLabel")
var _page := Button.new()
var _pet := Button.new()


func _init() -> void:
	super()
	_hearts.alignment = BoxContainer.ALIGNMENT_CENTER
	_bar.show_percentage = false
	_bar.custom_minimum_size.y = 10
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("e5707f")
	_bar.add_theme_stylebox_override(&"fill", fill)
	for control: Control in [_hearts, _bar, _way, _next, _petting]:
		add_content(control)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	add_content(row)
	for button: Button in [_page, _pet]:
		button.custom_minimum_size.y = 48
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(button)
	_page.text = tr("ui.friendship.read_page")
	_page.pressed.connect(page_requested.emit)
	_pet.text = tr("ui.friendship.pet")
	_pet.theme_type_variation = &"PrimaryButton"
	_pet.pressed.connect(pet_requested.emit)
	add_button(tr("ui.friendship.close")).pressed.connect(hide)
	hide()


func show_friendship(rules: Friendship, state: PlayerState, id: String, now: int) -> void:
	set_title(tr("ui.friendship.title"))
	var reached := rules.hearts(state, id)
	var progress := rules.progress(state, id)
	var full := reached == Friendship.HEARTS
	_hearts.show_hearts(reached, not full and progress["points"] > progress["current"])
	_bar.max_value = 1.0 if full else float(progress["next"] - progress["current"])
	_bar.value = 1.0 if full else float(progress["points"] - progress["current"])
	if full:
		_way.text = tr("ui.friendship.most_loyal")
	else:
		_way.text = tr("ui.friendship.way") % [reached + 1,
				NumberFormat.compact(progress["points"]), NumberFormat.compact(progress["next"])]
	_next.visible = not full
	var opens := rules.next_opens(state, id)
	_next.text = "" if full else tr("ui.friendship.next") % tr("ui.friendship.opens.%s" % opens)
	var can := rules.can_pet(state, id, now)
	_petting.text = tr("ui.friendship.petting_left") % rules.petting_points() if can \
			else tr("ui.friendship.petting_done")
	_page.visible = "page" in rules.opened(state, id)
	_pet.disabled = not can
	show()


func get_hearts() -> HeartsRow:
	return _hearts


func get_way_text() -> String:
	return _way.text


func get_next_text() -> String:
	return _next.text


func get_pet_button() -> Button:
	return _pet


func get_page_button() -> Button:
	return _page
