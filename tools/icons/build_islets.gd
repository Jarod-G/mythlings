extends SceneTree
## Draws the floating islets under the monster of the sheet (E10-71), one per element, 64×32 px in
## Endesga 32: godot --headless -s res://tools/icons/build_islets.gd

const OUTPUT := "res://assets/sprites/ui/islets/%s.png"
const STORYTELLER_OUTPUT := "res://assets/sprites/ui/islets/islet_storyteller.png"
const SIZE := Vector2i(64, 32)
## Row of the top surface where the monster stands, and its half width and depth.
const SURFACE := 12
const HALF_WIDTH := 28
const HALF_DEPTH := 5
const OUTLINE := Color("181425")
## Half widths of the hanging rock, row by row under the surface: ragged on purpose.
const UNDER: Array[int] = [28, 27, 24, 23, 20, 16, 15, 11, 9, 6, 5, 3, 1]
## Surface, its light, the side, its shade.
const GROUND := {
	"flame": ["733e39", "a22633", "3e2731", "262b44"],
	"tide": ["e4a672", "ead4aa", "b86f50", "733e39"],
	"sylve": ["63c74d", "fee761", "733e39", "3e2731"],
	"rock": ["8b9bb4", "c0cbdc", "5a6988", "3a4466"],
	"storm": ["ffffff", "ffffff", "c0cbdc", "8b9bb4"],
	"frost": ["ffffff", "ffffff", "2ce8f5", "0099db"],
}

var _image: Image


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT.get_base_dir()))
	for element: String in GROUND:
		_image = Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8)
		if element == "storm":
			_cloud()
		else:
			_rock(GROUND[element])
		_decorate(element)
		_outline()
		_sparks(element)
		_image.save_png(OUTPUT % element)
	_image = Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8)
	_books()
	_outline()
	_mist()
	_image.save_png(STORYTELLER_OUTPUT)
	quit()


func _rock(colors: Array) -> void:
	var middle := SIZE.x / 2
	for row in UNDER.size():
		var half: int = UNDER[row]
		for x in range(middle - half, middle + half):
			# Light from the left: the right third is in the shade.
			var shaded := x > middle + half / 3 or (x + row * 3) % 11 == 0
			_dot(x, SURFACE + 1 + row, colors[3] if shaded else colors[2])
	_ellipse(middle, SURFACE, HALF_WIDTH, HALF_DEPTH, colors[0])
	_ellipse(middle - 4, SURFACE - 2, HALF_WIDTH - 12, 2, colors[1])


## The Storyteller's islet: a giant open book on stacked old books, a lantern, an ink pot and a
## quill, above the Mist. Candle and moss palette.
func _books() -> void:
	var middle := SIZE.x / 2
	# Five stacked books of 3 rows each: cover, its shade.
	var books: Array = [["733e39", "3e2731"], ["3e8948", "265c3e"], ["3a4466", "262b44"],
			["a22633", "5a1a2a"], ["b86f50", "733e39"]]
	var half_widths: Array[int] = [27, 27, 26, 27, 26, 25, 24, 25, 23, 21, 19, 17, 13, 8, 3]
	for row in half_widths.size():
		# Each book sticks out a little more or less than the one above it.
		var half := clampi(half_widths[row] + [0, 2, -1, 1, 0][row / 3], 1, 29)
		var book: Array = books[row / 3]
		for x in range(middle - half, middle + half):
			var shaded := x > middle + half / 3 or (x + row * 3) % 13 == 0
			var edge := row % 3 == 0 and row > 0 and absi(x - middle) > half - 4
			_dot(x, SURFACE + 1 + row, "ead4aa" if edge else book[1] if shaded else book[0])
	_ellipse(middle, SURFACE, HALF_WIDTH, HALF_DEPTH, "ead4aa")
	_ellipse(middle - 3, SURFACE - 2, HALF_WIDTH - 10, 2, "f4e6c4")
	for y in range(SURFACE - 4, SURFACE + 5):
		_dot(middle, y, "b86f50")
	for line: Array in [[9, 11, 9], [10, 13, 8], [38, 10, 9], [37, 12, 9], [38, 14, 8]]:
		for i in line[2]:
			if i % 4 != 3:
				_dot(line[0] + i, line[1], "c4a46c")
	_stamp(10, 4, [".kkk.", "fyyyf", "fywyf", "fyyyf", ".fff."],
			{"k": "181425", "f": "b86f50", "y": "fee761", "w": "ffffff"})
	_stamp(47, 8, ["ddddd", "dhddd", "ddddd"], {"d": "262b44", "h": "5a6988"})
	_stamp(48, 2, ["..ww", "..ww", ".ww.", "ww..", "k..."], {"w": "ffffff", "k": "181425"})
	for page: Array in [[20, 3], [42, 1], [55, 6]]:
		_stamp(page[0], page[1], ["ee", "ee"], {"e": "ead4aa"})


## Wisps of Mist curling under and around the islet, translucent and not outlined.
func _mist() -> void:
	var tint := Color(0.78, 0.84, 0.92)
	for wisp: Array in [[2, 24, 16, 1.0], [46, 23, 16, -1.0], [20, 29, 24, 1.0], [8, 18, 8, -1.0]]:
		for i in wisp[2]:
			var curl: float = sin(i * 0.5) * 1.5 * wisp[3]
			for thick in 2:
				var x: int = wisp[0] + i
				var y: int = wisp[1] + int(round(curl)) + thick
				if x >= 0 and y >= 0 and x < SIZE.x and y < SIZE.y and _image.get_pixel(x, y).a == 0.0:
					_image.set_pixel(x, y, Color(tint, 0.75 - 0.25 * thick))


func _cloud() -> void:
	var puffs := [[14, 15, 9], [24, 12, 11], [38, 11, 12], [50, 15, 9], [32, 17, 12], [20, 18, 8],
			[45, 18, 8]]
	for puff: Array in puffs:
		_ellipse(puff[0], puff[1] + 3, puff[2], puff[2] * 2 / 3, "8b9bb4")
	for puff: Array in puffs:
		_ellipse(puff[0], puff[1] + 1, puff[2] - 1, puff[2] / 2, "c0cbdc")
	for puff: Array in puffs.slice(0, 5):
		_ellipse(puff[0] - 1, puff[1] - 1, puff[2] - 3, puff[2] / 3, "ffffff")


## What grows, burns or drips on and under each islet, away from the middle where the feet are.
func _decorate(element: String) -> void:
	match element:
		"flame":
			for crack: Array in [[16, 18], [17, 19], [18, 19], [19, 20], [40, 16], [41, 17],
					[41, 18], [42, 19], [27, 22], [28, 21]]:
				_dot(crack[0], crack[1], "f77622")
			for x: int in [8, 52]:
				_stamp(x, 4, ["..r..", "..rr.", ".rrr.", ".rorr", "rooor", "royor", ".oyo."],
						{"r": "e43b44", "o": "f77622", "y": "fee761"})
			_stamp(17, 6, [".r.", ".or", "oyo"], {"r": "e43b44", "o": "f77622", "y": "fee761"})
		"tide":
			_ellipse(32, SURFACE, HALF_WIDTH - 4, HALF_DEPTH - 1, "0099db")
			for ripple: Array in [[12, 11, 7], [40, 10, 9], [20, 14, 9], [45, 13, 6]]:
				for i in ripple[2]:
					_dot(ripple[0] + i, ripple[1], "2ce8f5")
			for drip: Array in [[9, 20], [9, 22], [52, 21], [52, 24]]:
				_dot(drip[0], drip[1], "2ce8f5")
		"sylve":
			for x: int in [5, 11, 47, 55]:
				_stamp(x, 7, ["g...g", ".g.g.", ".ggg."], {"g": "3e8948"})
			for flower: Array in [[15, 9], [50, 12], [21, 15]]:
				_dot(flower[0], flower[1], "fee761")
			for strand: Array in [[7, 17, 5], [20, 18, 3], [44, 18, 6], [55, 16, 4]]:
				for i in strand[2]:
					_dot(strand[0], strand[1] + i, "3e8948" if i % 2 == 0 else "63c74d")
		"rock":
			for x: int in [6, 51]:
				_stamp(x, 5, ["..ll..", ".lllm.", "lllmmm", "llmmmm"],
						{"l": "c0cbdc", "m": "5a6988"})
			_stamp(16, 8, [".ll.", "llmm"], {"l": "c0cbdc", "m": "5a6988"})
		"frost":
			for x: int in [7, 51]:
				_stamp(x, 3, ["..w..", "..c..", ".wcb.", ".wcb.", "wwcbb", "wwcbb"],
						{"w": "ffffff", "c": "2ce8f5", "b": "0099db"})
			for icicle: Array in [[11, 18, 4], [20, 21, 5], [40, 21, 4], [50, 18, 3]]:
				for i in icicle[2]:
					_dot(icicle[0], icicle[1] + i, "ffffff" if i == 0 else "2ce8f5")


## Little bolts under and beside the storm cloud, after the outline so that they stay thin.
func _sparks(element: String) -> void:
	if element != "storm":
		return
	for bolt: Array in [[12, 24], [47, 23], [5, 6]]:
		_stamp(bolt[0], bolt[1], ["..y", ".y.", "yyo", ".o.", "o.."], {"y": "fee761", "o": "feae34"})


func _ellipse(cx: int, cy: int, rx: int, ry: int, color: String) -> void:
	for y in range(cy - ry, cy + ry + 1):
		for x in range(cx - rx, cx + rx + 1):
			var dx := float(x - cx) / (rx + 0.5)
			var dy := float(y - cy) / (ry + 0.5)
			if dx * dx + dy * dy <= 1.0:
				_dot(x, y, color)


func _stamp(left: int, top: int, rows: Array, colors: Dictionary) -> void:
	for y in rows.size():
		for x in rows[y].length():
			if colors.has(rows[y][x]):
				_dot(left + x, top + y, colors[rows[y][x]])


func _dot(x: int, y: int, color: String) -> void:
	if x >= 0 and y >= 0 and x < SIZE.x and y < SIZE.y:
		_image.set_pixel(x, y, Color(color))


func _outline() -> void:
	var source := _image.duplicate() as Image
	for y in SIZE.y:
		for x in SIZE.x:
			if source.get_pixel(x, y).a > 0.0:
				continue
			for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var near := Vector2i(x, y) + way
				if Rect2i(Vector2i.ZERO, SIZE).has_point(near) and source.get_pixelv(near).a > 0.0:
					_image.set_pixel(x, y, OUTLINE)
					break
