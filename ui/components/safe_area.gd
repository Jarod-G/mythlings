class_name SafeArea
extends Node
## Keeps its parent, a full-screen Control, inside the part of the screen that is safe to use
## (E10-23): clear of the notch, the rounded corners and the gesture bar, and never wider than
## `MAX_WIDTH` on a tablet. The margins show the plain background color. Follows every resize.
## Display only.

## The widest the game gets, in interface pixels (the design width is 360).
const MAX_WIDTH := 420.0
## Phones do not report their rounded corners: this much stays free at the bottom of a tall one
## (height over width at least `TALL`); the older 16:9 ones have square corners.
const MOBILE_BOTTOM := 12.0
const TALL := 1.9
## How far a screen opened over another one draws above its top, to hide what the other one shows
## under the status bar.
const BLEED := 96.0

## Returns {"safe": Rect2, "window": Vector2}, in screen pixels; tests set their own.
var source: Callable = _read_screen
var mobile := OS.has_feature("mobile")


func _ready() -> void:
	RenderingServer.set_default_clear_color(UiPalette.BACKGROUND)
	get_viewport().size_changed.connect(apply)
	var parent := get_parent() as Control
	if parent.get_parent() is Control:
		(parent.get_parent() as Control).resized.connect(apply)
	apply()


## The free margins as (left, top, right, bottom) interface pixels, for a `view` interface size
## showing a `window` of screen pixels whose usable part is `safe`.
static func margins(safe: Rect2, window: Vector2, view: Vector2, is_mobile: bool) -> Vector4:
	var result := Vector4.ZERO
	if window.x > 0.0 and window.y > 0.0 and safe.has_area():
		var scale := view / window
		result = Vector4(maxf(safe.position.x, 0.0) * scale.x,
				maxf(safe.position.y, 0.0) * scale.y,
				maxf(window.x - safe.end.x, 0.0) * scale.x,
				maxf(window.y - safe.end.y, 0.0) * scale.y)
	if is_mobile and view.y >= view.x * TALL:
		result.w = maxf(result.w, MOBILE_BOTTOM)
	var extra := maxf(view.x - result.x - result.z - MAX_WIDTH, 0.0) / 2.0
	result.x += extra
	result.z += extra
	return result


## Insets the parent by the current margins.
func apply() -> void:
	var parent := get_parent() as Control
	var view := get_viewport().get_visible_rect().size
	if parent.get_parent() is Control:
		view = (parent.get_parent() as Control).size
	var screen: Dictionary = source.call()
	var free := margins(screen["safe"], screen["window"], view, mobile)
	parent.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.offset_left = ceilf(free.x)
	parent.offset_top = ceilf(free.y)
	parent.offset_right = -ceilf(free.z)
	parent.offset_bottom = -ceilf(free.w)


## A desktop reports the room left by its task bar, which says nothing about the game's window.
func _read_screen() -> Dictionary:
	var window := Vector2(DisplayServer.window_get_size())
	var safe := Rect2(Vector2.ZERO, window)
	if mobile:
		safe = Rect2(DisplayServer.get_display_safe_area())
	return {"safe": safe, "window": window}
