extends SceneTree
## Regenerates ui/themes/main_theme.tres from UiThemeBuilder.
## godot --headless -s res://ui/themes/build_theme.gd

const OUTPUT_PATH := "res://ui/themes/main_theme.tres"


func _init() -> void:
	var error := ResourceSaver.save(UiThemeBuilder.build(), OUTPUT_PATH)
	if error != OK:
		push_error("Could not save %s: %s" % [OUTPUT_PATH, error_string(error)])
	else:
		print("Saved ", OUTPUT_PATH)
	quit(error)
