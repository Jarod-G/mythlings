class_name WinterSnow
extends Control
## Snow falling over the Home scene (E10-70) in two layers, the near one bigger and faster.
## Seeded; still and sparser with reduce motion. Display only.

const SEED := 1225
## [flakes, side in px, fall px/s, drift px, alpha].
const LAYERS := [[50, 2.0, 18.0, 6.0, 0.55], [24, 3.0, 32.0, 12.0, 0.85]]
const SNOW := Color("f4f8ff")

var _time := 0.0
var _still := false


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func set_still(still: bool) -> void:
	_still = still
	set_process(not still)
	queue_redraw()


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_time += delta
		queue_redraw()


func _draw() -> void:
	var rng := Rng.new(SEED)
	for layer: Array in LAYERS:
		for i in (layer[0] / 2 if _still else layer[0]):
			var home := Vector2(rng.next_float(), rng.next_float()) * size
			var at := Vector2(home.x + sin(_time * 0.7 + i) * layer[3],
					fposmod(home.y + _time * layer[2], maxf(size.y, 1.0)))
			draw_rect(Rect2(at.round(), Vector2(layer[1], layer[1])), Color(SNOW, layer[4]))
