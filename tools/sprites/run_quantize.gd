extends SceneTree
## Headless command of the palette quantizer (E8-4):
##   godot --headless -s res://tools/sprites/run_quantize.gd -- --in=<folder> --out=<folder>
## Rewrites every `monster_<id>_<anim>.png` of `--in` into `--out`. Relative paths start at the
## project folder. Exit code 0 on success, 1 on any error.

const USAGE := "usage: godot --headless -s res://tools/sprites/run_quantize.gd -- --in=<folder> --out=<folder>"


func _init() -> void:
	quit(_main(OS.get_cmdline_user_args()))


func _main(args: PackedStringArray) -> int:
	var options := {}
	for arg in args:
		var parts := arg.split("=", true, 1)
		if parts.size() == 2:
			options[parts[0]] = parts[1]
	if not options.has("--in") or not options.has("--out"):
		printerr(USAGE)
		return 1
	var source := _path(options["--in"])
	var target := _path(options["--out"])
	var loader := DataLoader.new()
	var rows := loader.load_table("monsters")
	rows.merge(loader.load_table("enemies"))
	if not DirAccess.dir_exists_absolute(source) \
			or DirAccess.make_dir_recursive_absolute(target) != OK:
		printerr("cannot read %s or write %s" % [source, target])
		return 1
	var failed := 0
	for file in DirAccess.get_files_at(source):
		if not file.ends_with(".png"):
			continue
		var id := PaletteQuantizer.monster_id_of(file)
		var image := Image.load_from_file(source.path_join(file)) if rows.has(id) else null
		if image == null:
			printerr("skipped %s: not a readable strip of a known monster" % file)
			failed += 1
			continue
		var result := PaletteQuantizer.quantize(image,
				PaletteQuantizer.palette_for(rows[id]["element"], id))
		if result.save_png(target.path_join(file)) != OK:
			printerr("cannot write %s" % file)
			failed += 1
			continue
		print("%s: %s" % [file, rows[id]["element"]])
	return 0 if failed == 0 else 1


func _path(path: String) -> String:
	return path if path.is_absolute_path() else ProjectSettings.globalize_path("res://" + path)
