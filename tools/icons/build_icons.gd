extends SceneTree
## Writes the interface icons of `icon_art.json` as 16 px and 24 px PNGs, and the element badges:
## godot --headless -s res://tools/icons/build_icons.gd
## A mask letter is a color of Endesga 32 (COLORS); "." is transparent. A dark outline is added.

const OUTPUT := "res://assets/sprites/ui/icons/%s_%d.png"
const SIZE := 12
## Approved art drawn pixel by pixel (#712, #715), used as is: {palette, transparent, sprites}. A
## sprite named `<icon>_<size>` is one interface icon (the 16 px ones are redrawn, not scaled down);
## a list of frames becomes a horizontal strip.
const HAND_ART: Array[String] = ["res://tools/icons/home_art.json",
		"res://tools/icons/icon_art.json"]
const HAND_ICONS: Array[String] = [
		"role_guardian", "role_blade", "role_arcanist", "role_support", "role_binder",
		"role_stalker", "stat_hp", "stat_atk", "stat_def", "stat_spd", "currency_gold",
		"currency_essences", "currency_scales", "currency_mist_shards", "currency_awakening_shards",
		"currency_souls", "currency_fragments", "currency_cloth", "currency_mist_thread",
		"xp_storyteller", "alert", "mode_campaign", "mode_well", "mode_echo", "mode_titan",
		"mode_expeditions", "mode_quests", "mode_mine", "mode_garden", "mode_fishing",
		"garden_sprout", "garden_plant", "tool_dynamite", "tool_drill", "tool_lantern", "mine_chest",
		"mine_page", "nav_team", "nav_storyteller", "nav_grimoire", "nav_adventure", "nav_home",
		"nav_events", "nav_shop", "menu_settings", "menu_edit", "menu_ranking", "menu_pause",
		"menu_mark_on", "menu_mark_off", "menu_letter", "menu_help", "note_new", "note_improved",
		"note_fixed", "skill_passive", "skill_ultimate", "skill_attack", "result_replay",
		"status_stun", "status_slow", "status_taunt", "lock",
		"star_off", "star_awakened", "plus", "mode_race", "mode_auto",
		"atelier_craft", "atelier_fuse", "atelier_forge", "atelier_recycle"]
const STRIP_OUTPUT := "res://assets/sprites/%s.png"
const OUTLINE := Color("181425")
const COLORS := {
	"w": Color("c0cbdc"), "g": Color("8b9bb4"), "m": Color("5a6988"), "d": Color("3a4466"),
	"o": Color("f77622"), "y": Color("fee761"), "s": Color("e4a672"), "c": Color("c28569"),
	"p": Color("ead4aa"), "r": Color("a22633"), "R": Color("ff0044"), "b": Color("124e89"),
	"K": Color("181425"), "G": Color("3e8948"), "v": Color("68386c"), "k": Color("733e39"), "n": Color("265c42"),
}
## None left: every interface icon is drawn by hand since the redraw.
const ICONS := {}


## Element icons (E10-10): a round badge of the element color, a highlight and one 8×8 symbol
## ("#"), kept at the C2 path for 16 px and suffixed with the size above.
const ELEMENT_OUTPUT := "res://assets/sprites/icon_element_%s.png"
const ELEMENT_SIZED_OUTPUT := "res://assets/sprites/icon_element_%s_%d.png"
## Icon size -> whole scale of the symbol.
const ELEMENT_SIZES := {16: 1, 24: 2, 32: 3}
## element -> [badge, symbol, highlight], Endesga 32.
const ELEMENT_COLORS := {
	"flame": ["e43b44", "fee761", "f6757a"], "tide": ["0099db", "ead4aa", "c0cbdc"],
	"sylve": ["63c74d", "193c3e", "ead4aa"], "rock": ["b86f50", "3e2731", "e4a672"],
	"storm": ["feae34", "3e2731", "fee761"], "frost": ["2ce8f5", "124e89", "c0cbdc"],
	"light": ["ffffff", "f77622", "fee761"], "mist": ["b55088", "ead4aa", "f6757a"],
}
const ELEMENT_SYMBOLS := {
	"flame": ["...#....", "...##...", "..###.#.", ".####.#.", ".######.", "###..###",
		"##....##", ".##..##."],
	"tide": ["...##...", "...##...", "..####..", ".######.", "########", "##.#####",
		".#..###.", "..####.."],
	"sylve": [".....###", "...#####", "..####.#", ".####.##", ".###.###", ".##.###.",
		"..#.##..", ".#......"],
	"rock": ["........", "...##...", "..####..", "..####..", ".##..##.", ".######.",
		"########", "########"],
	"storm": ["....###.", "...###..", "..###...", ".######.", "...###..", "..###...",
		"..##....", ".#......"],
	"frost": ["...##...", ".#.##.#.", "..####..", "###..###", "###..###", "..####..",
		".#.##.#.", "...##..."],
	"light": ["...##...", ".#....#.", "...##...", "#.####.#", "#.####.#", "...##...",
		".#....#.", "...##..."],
	"mist": ["........", ".####...", "......#.", "########", "........", "..######",
		".#......", "...####."],
}

func _init() -> void:
	DirAccess.make_dir_recursive_absolute(OUTPUT.get_base_dir())
	for id: String in ICONS:
		var art := draw(ICONS[id])
		var small := Image.create(16, 16, false, Image.FORMAT_RGBA8)
		small.blit_rect(art, Rect2i(0, 0, SIZE, SIZE), Vector2i(2, 2))
		_outline(small)
		var large := art.duplicate()
		large.resize(24, 24, Image.INTERPOLATE_NEAREST)
		_outline(large)
		small.save_png(OUTPUT % [id, 16])
		large.save_png(OUTPUT % [id, 24])
	for id: String in ELEMENT_SYMBOLS:
		for icon_size: int in ELEMENT_SIZES:
			var path := ELEMENT_OUTPUT % id if icon_size == 16 \
					else ELEMENT_SIZED_OUTPUT % [id, icon_size]
			draw_element(id, icon_size).save_png(path)
	draw_hand_art()
	print("%d icons written" % (ICONS.size() + HAND_ICONS.size() + ELEMENT_SYMBOLS.size()))
	quit()


static func draw_hand_art() -> void:
	for file in HAND_ART:
		var art: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file))
		for id: String in art["sprites"]:
			var sprite: Array = art["sprites"][id]
			var frames: Array = sprite if sprite[0] is Array else [sprite]
			var side: int = frames[0].size()
			var image := Image.create(side * frames.size(), side, false, Image.FORMAT_RGBA8)
			for i in frames.size():
				for y in side:
					for x in side:
						var letter: String = (frames[i][y] as String)[x]
						if letter != art["transparent"]:
							image.set_pixel(i * side + x, y, Color(art["palette"][letter]))
			var path := STRIP_OUTPUT % id
			if id.left(id.rfind("_")) in HAND_ICONS:
				path = OUTPUT.get_base_dir().path_join(id + ".png")
			image.save_png(path)


static func draw_element(id: String, icon_size: int) -> Image:
	var colors: Array = ELEMENT_COLORS[id]
	var image := Image.create(icon_size, icon_size, false, Image.FORMAT_RGBA8)
	var middle := Vector2.ONE * icon_size / 2.0
	var radius := icon_size / 2.0
	for y in icon_size:
		for x in icon_size:
			var from := Vector2(x + 0.5, y + 0.5) - middle
			if from.length() > radius:
				continue
			# The highlight: a short arc near the top left edge.
			var lit := from.length() > radius - 2.2 and from.length() < radius - 0.8 \
					and absf(from.angle() + PI * 0.75) < 0.45
			image.set_pixel(x, y, Color(colors[2] if lit else colors[0]))
	var scale_by: int = ELEMENT_SIZES[icon_size]
	var symbol: Array = ELEMENT_SYMBOLS[id]
	var corner := Vector2i.ONE * ((icon_size - 8 * scale_by) / 2)
	for y in 8:
		for x in 8:
			if (symbol[y] as String)[x] == "#":
				image.fill_rect(Rect2i(corner + Vector2i(x, y) * scale_by, Vector2i.ONE * scale_by),
						Color(colors[1]))
	return image


static func draw(mask: Array) -> Image:
	var image := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for y in SIZE:
		for x in SIZE:
			var letter: String = (mask[y] as String)[x]
			if COLORS.has(letter):
				image.set_pixel(x, y, COLORS[letter])
	return image


## Paints the transparent pixels that touch the drawing.
static func _outline(image: Image) -> void:
	var source := image.duplicate()
	for y in image.get_height():
		for x in image.get_width():
			if source.get_pixel(x, y).a > 0.0:
				continue
			for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var near := Vector2i(x, y) + step
				if Rect2i(Vector2i.ZERO, image.get_size()).has_point(near) \
						and source.get_pixelv(near).a > 0.0:
					image.set_pixel(x, y, OUTLINE)
					break
