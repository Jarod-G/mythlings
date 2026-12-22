class_name BossStage
extends Control
## A boss shown large on a small stage (E10-21): a halo and a platform in the stage color, its
## sprite breathing above, a dark silhouette while the boss is locked. Display only.

## 48 px sprites at three times their size, so their pixels stay square.
const SPRITE_SIDE := 144
const HEIGHT := 160
const PLATFORM := Vector2(176, 36)
const HALO_RADIUS := 80.0
const SEGMENTS := 32
const LOCKED_TINT := Color(0.22, 0.2, 0.2)
## One stage color per Titan affix, none of them an element color.
const AFFIX_COLORS := {
	"frozen_skin": Color("8b9bb4"), "mist_hunger": Color("68386c"),
	"mist_thorns": Color("265c42"), "ancient_roar": Color("a22633"),
	"deaf_storm": Color("3a4466"), "mist_veil": Color("5a6988"),
	"withering_mist": Color("733e39"), "unshaken_mist": Color("124e89"),
}

var _color := UiPalette.MUTED
var _portrait := MonsterPortrait.new()


func _init() -> void:
	custom_minimum_size = Vector2(0, HEIGHT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_portrait.set_anchors_preset(PRESET_CENTER)
	_portrait.offset_left = -SPRITE_SIDE / 2.0
	_portrait.offset_right = SPRITE_SIDE / 2.0
	_portrait.offset_top = -SPRITE_SIDE / 2.0 - 8.0
	_portrait.offset_bottom = SPRITE_SIDE / 2.0 - 8.0
	add_child(_portrait)


static func affix_color(affix: String) -> Color:
	return AFFIX_COLORS.get(affix, UiPalette.MUTED)


func show_boss(boss_id: String, element: String, stage_color: Color, locked: bool) -> void:
	_color = stage_color
	_portrait.usual_colours = true
	_portrait.show_monster(boss_id, element, not locked)
	_portrait.modulate = LOCKED_TINT if locked else Color.WHITE
	queue_redraw()


func get_stage_color() -> Color:
	return _color


func get_portrait() -> MonsterPortrait:
	return _portrait


func _draw() -> void:
	var middle := size / 2.0
	draw_circle(middle, HALO_RADIUS, Color(_color, 0.18))
	var floor_center := Vector2(middle.x, size.y - PLATFORM.y / 2.0 - 4.0)
	for layer: Array in [[Vector2.ZERO, 1.0], [Vector2(0, -4), 0.7]]:
		var points := PackedVector2Array()
		for i in SEGMENTS:
			points.append(floor_center + layer[0]
					+ Vector2.from_angle(TAU * i / SEGMENTS) * PLATFORM / 2.0 * layer[1])
		draw_colored_polygon(points, _color.darkened(0.35 if layer[1] == 1.0 else 0.0))
