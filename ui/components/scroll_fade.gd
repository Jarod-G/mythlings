class_name ScrollFade
extends RefCounted
## The scrollbars of a list show only while it scrolls, then fade out (E10-32). Their look is the
## theme's. Display only.

## Time a bar stays after the last move, then the length of its fade.
const REST_SECONDS := 0.6
const FADE_SECONDS := 0.3


static func attach(scroll: ScrollContainer) -> void:
	for bar: ScrollBar in [scroll.get_v_scroll_bar(), scroll.get_h_scroll_bar()]:
		bar.modulate.a = 0.0
		bar.value_changed.connect(func(_value: float) -> void: _show(bar))


static func _show(bar: ScrollBar) -> void:
	if bar.has_meta(&"fade"):
		(bar.get_meta(&"fade") as Tween).kill()
	bar.modulate.a = 1.0
	if not bar.is_inside_tree():
		return
	var tween := bar.create_tween()
	tween.tween_interval(REST_SECONDS)
	# "Reduce motion": gone at once rather than fading.
	tween.tween_property(bar, "modulate:a", 0.0, 0.0 if Motion.is_reduced() else FADE_SECONDS)
	bar.set_meta(&"fade", tween)
