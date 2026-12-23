extends GutTest
## E10-37: no hover look on a touch screen, for every themed control type.

const THEME := "res://ui/themes/main_theme.tres"


func _types_with_hover(theme: Theme) -> Array:
	return Array(theme.get_type_list()).filter(func(type: String) -> bool:
		return theme.has_stylebox("hover", type) and theme.has_stylebox("normal", type))


func test_the_desktop_theme_has_a_hover_look() -> void:
	var theme: Theme = load(THEME)
	var differs := _types_with_hover(theme).filter(func(type: String) -> bool:
		return theme.get_stylebox("hover", type) != theme.get_stylebox("normal", type))
	assert_gt(differs.size(), 0, "else the touch test proves nothing")


func test_on_touch_hover_looks_like_normal_for_every_type() -> void:
	var theme: Theme = (load(THEME) as Theme).duplicate(true)
	var types := _types_with_hover(theme)
	assert_gt(types.size(), 5)
	assert_gt(TouchTheme.flatten_hover(theme), 0)
	for type: String in types:
		assert_eq(theme.get_stylebox("hover", type), theme.get_stylebox("normal", type), type)
		if theme.has_stylebox("hover_pressed", type) and theme.has_stylebox("pressed", type):
			assert_eq(theme.get_stylebox("hover_pressed", type),
					theme.get_stylebox("pressed", type), type)
		if theme.has_color("font_hover_color", type) and theme.has_color("font_color", type):
			assert_eq(theme.get_color("font_hover_color", type), theme.get_color("font_color", type), type)


func test_selected_states_keep_their_highlight() -> void:
	var original: Theme = load(THEME)
	var theme: Theme = original.duplicate(true)
	TouchTheme.flatten_hover(theme)
	for type: String in _types_with_hover(theme):
		if theme.has_stylebox("pressed", type):
			var before := original.get_stylebox("pressed", type) as StyleBoxTexture
			var after := theme.get_stylebox("pressed", type) as StyleBoxTexture
			if before:
				assert_eq(after.texture, theme.get_stylebox("hover_pressed", type).texture \
						if theme.has_stylebox("hover_pressed", type) else before.texture, type)
				assert_eq(after.modulate_color, before.modulate_color, type)


func test_flattening_twice_changes_nothing() -> void:
	var theme: Theme = (load(THEME) as Theme).duplicate(true)
	TouchTheme.flatten_hover(theme)
	assert_eq(TouchTheme.flatten_hover(theme), 0)
