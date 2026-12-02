extends GutTest
## E10-36: the two element triangles, from the matchup data.

var _chart: ElementChart


func before_each() -> void:
	_chart = ElementChart.new()
	add_child_autofree(_chart)
	_chart.setup(DataLoader.new())
	await wait_process_frames(2)


func _pairs(triangle: ElementTriangle) -> Array:
	return triangle.arrows().map(func(a: Dictionary) -> String: return "%s>%s" % [a["from"], a["to"]])


func test_the_arrows_match_the_matchup_data() -> void:
	assert_eq(_pairs(_chart.get_triangle(0)), ["flame>sylve", "sylve>tide", "tide>flame"])
	assert_eq(_pairs(_chart.get_triangle(1)), ["rock>storm", "storm>frost", "frost>rock"])
	for i in 2:
		for arrow in _chart.get_triangle(i).arrows():
			assert_true(arrow["to"] in TypeChart.BEATS[arrow["from"]], str(arrow))


func test_the_legend_gives_the_multipliers_and_the_neutral_line() -> void:
	assert_string_contains(_chart.get_legend_text(), "+25 %")
	assert_string_contains(_chart.get_legend_text(), "−20 %")
	assert_string_contains(_chart.get_neutral_text(), "neutres")


func test_lighting_an_element_marks_exactly_its_strong_and_weak_pair() -> void:
	_chart.highlight("sylve")
	var lit: Dictionary = {}
	for arrow in _chart.get_triangle(0).arrows():
		lit["%s>%s" % [arrow["from"], arrow["to"]]] = arrow["state"]
	assert_eq(lit, {"flame>sylve": "weak", "sylve>tide": "strong", "tide>flame": ""})
	for arrow in _chart.get_triangle(1).arrows():
		assert_eq(arrow["state"], "", "the other triangle stays dark")


func test_a_tap_lights_and_a_second_tap_puts_it_out() -> void:
	var button := _chart.get_triangle(1).get_button("storm")
	button.pressed.emit()
	assert_eq(_chart.get_triangle(1).get_highlighted(), "storm")
	assert_eq(_chart.get_triangle(0).get_highlighted(), "")
	button.pressed.emit()
	assert_eq(_chart.get_triangle(1).get_highlighted(), "")


func test_every_icon_is_a_big_enough_target() -> void:
	for i in 2:
		for element: String in ElementChart.cycle_from(ElementChart.STARTS[i]):
			assert_gte(_chart.get_triangle(i).get_button(element).size.x, 48.0, element)
