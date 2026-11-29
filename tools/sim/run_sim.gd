extends SceneTree
## Headless command of the mass simulator (E9-1):
##   godot --headless -s res://tools/sim/run_sim.gd -- --spec=<spec.json> --out=<fights.csv>
## Relative paths start at the project folder. Exit code 0 on success, 1 on any error.

const USAGE := "usage: godot --headless -s res://tools/sim/run_sim.gd -- --spec=<spec.json> --out=<fights.csv>"


func _init() -> void:
	quit(_main(OS.get_cmdline_user_args()))


func _main(args: PackedStringArray) -> int:
	var options := {}
	for arg in args:
		var parts := arg.split("=", true, 1)
		if parts.size() == 2:
			options[parts[0]] = parts[1]
	if not options.has("--spec") or not options.has("--out"):
		printerr(USAGE)
		return 1
	var spec_path := _path(options["--spec"])
	if not FileAccess.file_exists(spec_path):
		printerr("no such file: %s" % spec_path)
		return 1
	var spec: Variant = JSON.parse_string(FileAccess.get_file_as_string(spec_path))
	if not spec is Dictionary:
		printerr("cannot read a JSON object from %s" % spec_path)
		return 1
	var loader := DataLoader.new()
	var simulator := MassSimulator.load_from(loader)
	if not loader.errors.is_empty():
		printerr("data errors:\n%s" % "\n".join(loader.errors))
		return 1
	var out_path := _path(options["--out"])
	_prepare_folder(out_path.get_base_dir())
	var file := FileAccess.open(out_path, FileAccess.WRITE)
	if file == null:
		printerr("cannot write %s: %s" % [out_path, error_string(FileAccess.get_open_error())])
		return 1
	var rows := [0]
	var ok := simulator.run(spec, func(row: PackedStringArray) -> void:
		file.store_string(MassSimulator.csv_line(row) + "\n")
		rows[0] += 1)
	file.close()
	if not ok:
		DirAccess.remove_absolute(out_path)  # no half-written result
		printerr("\n".join(simulator.errors))
		return 1
	print("%d fights written to %s" % [rows[0] - 1, out_path])
	return 0


## Creates the output folder. Inside the project it also gets a `.gdignore`, otherwise Godot would
## import the CSV as a translation.
static func _prepare_folder(folder: String) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	var project := ProjectSettings.globalize_path("res://").simplify_path()
	if folder.simplify_path().begins_with(project + "/"):
		var ignore := folder.path_join(".gdignore")
		if not FileAccess.file_exists(ignore):
			FileAccess.open(ignore, FileAccess.WRITE)


static func _path(path: String) -> String:
	return ProjectSettings.globalize_path("res://").path_join(path) if path.is_relative_path() else path
