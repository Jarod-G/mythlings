extends SceneTree
## Device readability pass (E11-8): opens the main screens of a mid-game player and, for the window
## size it runs at, saves a capture of each and prints what breaks the rules: a visible button under
## 48 px, a visible control leaving the screen, a label under 13 px, texts on each other or cut by a
## panel (LayoutCheck). A 30 px status bar is on, like on a phone.
## godot --path . --resolution 360x800 -s res://tools/captures/readability_pass.gd -- <out dir> [calls]
## `calls`: only these instead of the main screens, on `main`: `show_profile,show_tab:shop`.

const NOW := 1796083200
const MIN_TOUCH := 48.0
const STATUS_BAR := 30.0
const MIN_FONT := 13
const TEAM := ["ember_fox", "tide_sprite", "granite_ram", "lantern_wisp", "storm_hare"]

var _main: Control
var _findings := PackedStringArray()


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if not args.is_empty() else "res://docs/ui/readability"
	var size := DisplayServer.window_get_size()
	var folder := out.path_join("%dx%d" % [size.x, size.y])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	_main = load("res://scenes/main.tscn").instantiate()
	_main.player = _player()
	_main.clock = func() -> int: return NOW
	_main.quit_app = func() -> void: pass
	_main.safe_area.mobile = true
	_main.safe_area.source = func() -> Dictionary:
		return {"safe": Rect2(0, STATUS_BAR, size.x, size.y - STATUS_BAR), "window": Vector2(size)}
	root.add_child(_main)
	await _frames(5)
	var screens := {
		"home": func() -> void: _main.show_home(),
		"team": func() -> void: _main.show_team_editor(),
		"grimoire": func() -> void: _main.show_tab("grimoire"),
		"events": func() -> void: _main.show_tab("events"),
		"shop": func() -> void: _main.show_tab("shop"),
		"campaign": func() -> void: _main.show_campaign(),
		"settings": func() -> void: _main.get_home().open_settings(),
		"book": func() -> void: _main.show_book("fight"),
	}
	if args.size() > 1:
		screens.clear()
		for call_text in args[1].split(","):
			var parts := Array(call_text.split(":"))
			var method: String = parts.pop_front()
			screens[call_text.replace(":", "_")] = func() -> void: _main.callv(method, parts)
	for screen: String in screens:
		_main.show_home()
		await _frames(2)
		screens[screen].call()
		await _frames(12)
		root.get_texture().get_image().save_png(folder.path_join("%s.png" % screen))
		_scan(screen)
		for problem in LayoutCheck.run(_main, root.get_visible_rect().size):
			_findings.append("%s: %s" % [screen, problem])
		if _main.get_book():
			_main.get_book().hide()
		if _main.get_home().is_settings_open():
			_main.get_home().get_close_button().pressed.emit()
	print("READABILITY %dx%d: %d findings" % [size.x, size.y, _findings.size()])
	for line in _findings:
		print("  ", line)
	quit()


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _player() -> PlayerState:
	var data := PlayerState.new_game(NOW).to_dict()
	data["storyteller"]["rank"] = 15
	var stars := {}
	for i in range(1, 21):
		stars["dunes_%02d" % i] = 3
	data["campaign"]["stars"] = stars
	for i in TEAM.size():
		data["monsters"][TEAM[i]] = {"level": 20 + i, "stars": i % 3, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
		data["team"].append({"monster_id": TEAM[i], "row": floori(i / 3.0), "col": i % 3})
	return PlayerState.from_dict(data)


func _scan(screen: String) -> void:
	var view := Rect2(Vector2.ZERO, root.get_visible_rect().size)
	for node in root.find_children("*", "Control", true, false):
		var control := node as Control
		if not control.is_visible_in_tree() or control.size == Vector2.ZERO:
			continue
		var rect := control.get_global_rect()
		# Inside a scroll, leaving the screen is normal.
		if _in_scroll(control):
			continue
		var name := "%s %s \"%s\"" % [screen, control.get_class(), _text(control)]
		if control is BaseButton and control.mouse_filter != Control.MOUSE_FILTER_IGNORE \
				and (rect.size.x < MIN_TOUCH - 0.5 or rect.size.y < MIN_TOUCH - 0.5):
			_findings.append("%s touch %dx%d" % [name, rect.size.x, rect.size.y])
		if not view.grow(1.0).encloses(rect) and control.get_parent() is Container:
			_findings.append("%s off screen %s" % [name, rect])
		if control is Label and control.get_theme_font_size(&"font_size") < MIN_FONT:
			_findings.append("%s font %d" % [name, control.get_theme_font_size(&"font_size")])


func _in_scroll(control: Control) -> bool:
	var parent := control.get_parent()
	while parent:
		if parent is ScrollContainer:
			return true
		parent = parent.get_parent()
	return false


func _text(control: Control) -> String:
	if control is Button:
		return (control as Button).text.left(20).replace("\n", " ")
	if control is Label:
		return (control as Label).text.left(20).replace("\n", " ")
	return control.name
