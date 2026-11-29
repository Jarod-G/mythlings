extends Control
## Dev-only preview of the style guide: palette, element colors, fonts, buttons, bars.
## Run it with: godot res://scenes/style_guide/style_guide.tscn
## Add `-- --screenshot=<path.png> [--scroll=<px>]` to save a capture and quit.

const PLACEHOLDER_SCENE := preload("res://ui/components/monster_placeholder.tscn")

@onready var _elements: GridContainer = %Elements
@onready var _placeholders: GridContainer = %Placeholders
@onready var _ui_colors: GridContainer = %UiColors


func _ready() -> void:
	RenderingServer.set_default_clear_color(UiPalette.BACKGROUND)
	for element_id in UiPalette.ELEMENTS:
		_elements.add_child(_swatch(element_id, UiPalette.element(element_id)))
	var i := 0
	for element_id in UiPalette.ELEMENTS:
		var placeholder: MonsterPlaceholder = PLACEHOLDER_SCENE.instantiate()
		placeholder.element_id = element_id
		_placeholders.add_child(placeholder)
		# Sample values only, to show the bars.
		placeholder.set_hp(8 - i, 8)
		placeholder.set_energy(i, 7)
		i += 1
	for key in UiPalette.UI:
		_ui_colors.add_child(_swatch(key, UiPalette.UI[key]))
	_add_kit(_elements.get_parent())
	_save_screenshot_if_asked()


func _swatch(label_text: String, color: Color) -> Control:
	var box := VBoxContainer.new()
	var rect := ColorRect.new()
	rect.color = color
	rect.custom_minimum_size = Vector2(32, 24)
	box.add_child(rect)
	var label := Label.new()
	label.theme_type_variation = &"SmallLabel"
	label.text = label_text
	box.add_child(label)
	return box


func _save_screenshot_if_asked() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--scroll="):
			await get_tree().process_frame
			var scroll: ScrollContainer = find_children("Scroll", "ScrollContainer", true, false)[0]
			scroll.scroll_vertical = int(arg.trim_prefix("--scroll="))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--screenshot="):
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(arg.trim_prefix("--screenshot="))
			get_tree().quit()


## Every component of the UI kit (E10-1), at the top of the page.
func _add_kit(page: Container) -> void:
	var kit := VBoxContainer.new()
	kit.add_theme_constant_override(&"separation", 8)
	page.add_child(kit)
	page.move_child(kit, 0)
	var header := func(title: String) -> void:
		var section := SectionHeader.new()
		section.set_title(title)
		kit.add_child(section)
	var banner := HeaderBanner.new()
	banner.set_title("Bannière")
	kit.add_child(banner)
	var row := LabelValueRow.new()
	kit.add_child(row)
	row.setup("Nom", _text("Conteur-4821"))
	header.call("Panels")
	for variation: String in ["OrnatePanel", "PanelContainer", "Card"]:
		var panel := PanelContainer.new()
		panel.theme_type_variation = variation
		panel.add_child(_text(variation))
		kit.add_child(panel)
	header.call("Boutons")
	for variation: String in ["PrimaryButton", "Button", "ConfirmButton", "DangerButton",
			"GhostButton", "Disabled"]:
		var button := Button.new()
		button.text = variation
		button.custom_minimum_size = Vector2(0, 48)
		button.disabled = variation == "Disabled"
		button.theme_type_variation = &"" if variation == "Disabled" else StringName(variation)
		kit.add_child(button)
	header.call("Monnaies et badges")
	var chips := HFlowContainer.new()
	for currency: String in ["gold", "essences", "scales", "mist_shards", "awakening_shards",
			"fragments"]:
		var chip := CurrencyChip.new()
		chips.add_child(chip)
		chip.show_amount(currency, 12400)
	kit.add_child(chips)
	var badges := HBoxContainer.new()
	for i in 3:
		var badge := Badge.new()
		badges.add_child(badge)
		[badge.show_lock, badge.show_new, badge.show_count.bind(3)][i].call()
	var alert := Badge.new()
	badges.add_child(alert)
	alert.show_alert()
	badges.add_child(InfoButton.new("thread_of_fate"))
	kit.add_child(badges)
	header.call("Barre d'onglets")
	kit.add_child(NavBar.new())
	header.call("Icônes 24 et 16")
	for size: int in [24, 16]:
		var icons := HFlowContainer.new()
		for id in UiIcons.IDS:
			var icon := TextureRect.new()
			icon.texture = UiIcons.texture(id, size)
			icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
			icons.add_child(icon)
		kit.add_child(icons)
	header.call("Couleurs et éléments")


func _text(value: String) -> Label:
	var label := Label.new()
	label.text = value
	return label
