@tool
class_name MonsterEffects
extends ShaderMaterial
## The material of one monster's combat effects (E8-3), see `monster_effects.gdshader`.
## Display only.

const SHADER := preload("res://ui/components/monster_effects.gdshader")

var flash := 0.0:
	set(value):
		flash = 0.0 if Motion.is_reduced() else value
		set_shader_parameter(&"flash", flash)
var dissolve := 0.0:
	set(value):
		dissolve = value
		set_shader_parameter(&"dissolve", value)
var glow := false:
	set(value):
		glow = value
		set_shader_parameter(&"glow", value)
var hollow := false:
	set(value):
		hollow = value
		set_shader_parameter(&"hollow", value)


func _init() -> void:
	shader = SHADER
	set_shader_parameter(&"glow_color", UiPalette.GLOW)
	set_shader_parameter(&"hollow_color", UiPalette.HOLLOW)
	set_shader_parameter(&"edge_color", UiPalette.GOLD)
