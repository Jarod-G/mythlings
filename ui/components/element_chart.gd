class_name ElementChart
extends VBoxContainer
## The element matchups as two triangles side by side (E10-36): Primal and Celestial, an arrow from
## each element to the one it is strong against, the multipliers under them, and a line saying the
## two triangles ignore each other. Read from `TypeChart`, so no pair or number lives here.
## Tap an icon to light its two arrows. Display only.

## One element of each triangle; the rest of the cycle follows `TypeChart.BEATS`.
const STARTS: Array[String] = ["flame", "rock"]
const TITLES: Array[String] = ["ui.chart.primal", "ui.chart.celestial"]

var _triangles: Array[ElementTriangle] = []
var _legend := Label.new()
var _neutral := Label.new()


func _init() -> void:
	add_theme_constant_override("separation", 4)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	add_child(row)
	for i in STARTS.size():
		var column := VBoxContainer.new()
		var title := Label.new()
		title.text = tr(TITLES[i])
		title.theme_type_variation = &"SmallLabel"
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(title)
		var triangle := ElementTriangle.new()
		triangle.element_tapped.connect(_on_tapped)
		column.add_child(triangle)
		row.add_child(column)
		_triangles.append(triangle)
	for label: Label in [_legend, _neutral]:
		label.theme_type_variation = &"SmallLabel"
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		add_child(label)
	_neutral.text = tr("ui.chart.neutral")


## Call once: draws the cycles and the legend from the balance data.
func setup(loader: DataLoader) -> void:
	var types := TypeChart.new(loader, loader.load_table("balance"))
	for i in STARTS.size():
		_triangles[i].show_cycle(cycle_from(STARTS[i]))
	_legend.text = tr("ui.chart.legend") % [
			roundi((types.advantage_multiplier - 1.0) * 100.0),
			roundi((1.0 - types.disadvantage_multiplier) * 100.0)]


## The elements met going from `start` to the element it is strong against, until back at `start`.
static func cycle_from(start: String) -> Array[String]:
	var cycle: Array[String] = [start]
	var next: String = TypeChart.BEATS[start][0]
	while next != start and cycle.size() < TypeChart.BEATS.size():
		cycle.append(next)
		next = TypeChart.BEATS[next][0]
	return cycle


## Lights the arrows of `element` in its triangle and none in the other; "" lights none.
func highlight(element: String) -> void:
	for triangle in _triangles:
		triangle.highlight(element if triangle.get_button(element) else "")


## A second tap on the lit icon puts the light out.
func _on_tapped(element: String) -> void:
	var lit := false
	for triangle in _triangles:
		lit = lit or triangle.get_highlighted() == element
	highlight("" if lit else element)


func get_triangle(index: int) -> ElementTriangle:
	return _triangles[index]


func get_legend_text() -> String:
	return _legend.text


func get_neutral_text() -> String:
	return _neutral.text
