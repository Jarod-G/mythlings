class_name ElementBackdrop
extends Control
## A soft element-colored backdrop with a small motif (E10-40): flames, waves, leaves, rock chunks,
## sparks or frost, in the palette color of the element. Static. An empty or unknown element draws
## nothing, so unmet monsters stay neutral. Display only.

const TINT_ALPHA := 0.2
const MOTIF_ALPHA := 0.38
const RADIUS := 8
## One motif per element, drawn by `_draw_motif`.
const MOTIFS: Array[String] = ["flame", "tide", "sylve", "rock", "storm", "frost", "light", "mist"]

## Only the two top motifs: the bottom one would sit on a card's text.
var top_only := false
## Lower it where text lies over the motifs.
var motif_alpha := MOTIF_ALPHA
var element_id := "":
	set(value):
		element_id = value
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


## The backdrop color of `element`, neutral gray-brown for none or an unknown one.
static func tint(element: String) -> Color:
	return UiPalette.ELEMENTS.get(element, UiPalette.MUTED)


## True when `element` has a style of its own.
static func has_style(element: String) -> bool:
	return element in MOTIFS


func _draw() -> void:
	if not has_style(element_id):
		return
	var color := tint(element_id)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(color, TINT_ALPHA)
	box.set_corner_radius_all(RADIUS)
	draw_style_box(box, Rect2(Vector2.ZERO, size))
	_draw_motif(Color(color, motif_alpha))


## The motif in the top corners and bottom, away from the center where the sprite stands.
func _draw_motif(color: Color) -> void:
	var unit := minf(size.x, size.y) / 6.0
	var spots: Array[Vector2] = [Vector2(unit, unit * 1.2), Vector2(size.x - unit, unit * 1.2),
			Vector2(size.x * 0.5, size.y - unit * 0.9)]
	if top_only:
		spots.resize(2)
	for spot in spots:
		match element_id:
			"flame":
				draw_colored_polygon(PackedVector2Array([spot + Vector2(0, -unit * 0.9),
						spot + Vector2(unit * 0.55, unit * 0.2), spot + Vector2(0, unit * 0.7),
						spot + Vector2(-unit * 0.55, unit * 0.2)]), color)
			"tide":
				var wave := PackedVector2Array()
				for i in 9:
					wave.append(spot + Vector2(-unit + i * unit / 4.0, sin(i * 1.2) * unit * 0.25))
				draw_polyline(wave, color, 2.0)
			"sylve":
				draw_colored_polygon(PackedVector2Array([spot + Vector2(0, -unit * 0.8),
						spot + Vector2(unit * 0.5, 0), spot + Vector2(0, unit * 0.8),
						spot + Vector2(-unit * 0.5, 0)]), color)
				draw_line(spot + Vector2(0, unit * 0.8), spot + Vector2(0, unit * 1.1), color, 2.0)
			"rock":
				draw_colored_polygon(PackedVector2Array([spot + Vector2(-unit * 0.6, unit * 0.4),
						spot + Vector2(-unit * 0.2, -unit * 0.5), spot + Vector2(unit * 0.5, -unit * 0.3),
						spot + Vector2(unit * 0.6, unit * 0.4)]), color)
			"storm":
				draw_polyline(PackedVector2Array([spot + Vector2(unit * 0.2, -unit * 0.8),
						spot + Vector2(-unit * 0.3, 0), spot + Vector2(unit * 0.2, 0),
						spot + Vector2(-unit * 0.2, unit * 0.8)]), color, 3.0)
			"frost":
				for i in 3:
					var way := Vector2.from_angle(i * PI / 3.0) * unit * 0.7
					draw_line(spot - way, spot + way, color, 2.0)
			"light":
				for i in 8:
					var way := Vector2.from_angle(i * PI / 4.0)
					draw_line(spot + way * unit * 0.4, spot + way * unit * 0.8, color, 2.0)
			"mist":
				draw_circle(spot, unit * 0.5, Color(color, color.a * 0.6))
				draw_circle(spot + Vector2(unit * 0.4, unit * 0.1), unit * 0.35, Color(color, color.a * 0.6))
