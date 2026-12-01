extends SceneTree
## The "Mistling Studio" identity (E10-47), original pixel art in palette A: a mist wisp asleep in
## a storyteller's lantern, on a 48 x 48 grid. Writes the icon and the two lockups with the
## wordmark and the boot splash, all transparent, in `assets/branding/`:
## `godot --headless -s tools/icons/build_studio_logo.gd`.

const GRID := 48
const OUT_DIR := "res://assets/branding"
const ICON_SIZE := 512
const ICON_SCALE := 10
## The boot splash: the icon at 5x on a 256 px square.
const SPLASH_SIZE := 256
const SPLASH_SCALE := 5
const LOGO_SCALE := 8
## Transparent border of the lockups, in grid pixels.
const LOGO_MARGIN := 2

const OUTLINE := Color("120e0c")
const GOLD := Color("f3d08a")
const AMBER := Color("e8a33d")
const AMBER_DARK := Color("b8702c")
const EDGE := Color("3a2417")
const BRONZE := Color("c9a35b")
const BROWN := Color("6b5646")
const CREAM := Color("f6ead2")
const ROSE := Color("d4566a")
const MIST := Color("cfe0d0")
const MIST_SHADE := Color("93b49c")
const MOSS := Color("6f9a5b")
const GLASS := Color("24331d")

## The wordmark letters, 9 rows: ascenders from row 0, small letters from row 2, tails to row 8.
const GLYPHS := {
	"M": ["#...#", "##.##", "#.#.#", "#...#", "#...#", "#...#", "#...#"],
	"S": [".###.", "#...#", "#....", ".###.", "....#", "#...#", ".###."],
	"i": ["#", ".", "#", "#", "#", "#", "#"],
	"s": ["....", "....", ".###", "#...", ".##.", "...#", "###."],
	"t": [".#..", ".#..", "####", ".#..", ".#..", ".#..", "..##"],
	"l": ["#.", "#.", "#.", "#.", "#.", "#.", ".#"],
	"n": ["....", "....", "###.", "#..#", "#..#", "#..#", "#..#"],
	"g": ["....", "....", ".###", "#..#", "#..#", "#..#", ".###", "...#", ".##."],
	"u": ["....", "....", "#..#", "#..#", "#..#", "#..#", ".###"],
	"d": ["...#", "...#", ".###", "#..#", "#..#", "#..#", ".###"],
	"o": ["....", "....", ".##.", "#..#", "#..#", "#..#", ".##."],
}


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var icon := _blank(GRID, GRID)
	_lantern(icon)
	var square := _blank(ICON_SIZE, ICON_SIZE)
	_paste(square, icon, ICON_SCALE, Vector2i.ONE * ((ICON_SIZE - GRID * ICON_SCALE) / 2))
	square.save_png(OUT_DIR + "/icon.png")
	var splash := _blank(SPLASH_SIZE, SPLASH_SIZE)
	_paste(splash, icon, SPLASH_SCALE, Vector2i.ONE * ((SPLASH_SIZE - GRID * SPLASH_SCALE) / 2))
	splash.save_png(OUT_DIR + "/splash.png")
	_lockup(icon, false).save_png(OUT_DIR + "/logo_on_dark.png")
	_lockup(icon, true).save_png(OUT_DIR + "/logo_on_light.png")
	quit()


func _blank(width: int, height: int) -> Image:
	return Image.create(width, height, false, Image.FORMAT_RGBA8)


## "Mistling" over "Studio": gold and cream for a dark background, browns for a light one.
func _wordmark(light: bool) -> Image:
	var image := _blank(40, 23)
	_write(image, "Mistling", Vector2i(1, 1), EDGE if light else GOLD)
	_write(image, "Studio", Vector2i(1, 13), AMBER_DARK if light else CREAM)
	return image


func _write(image: Image, text: String, at: Vector2i, color: Color) -> void:
	var x := at.x
	for letter in text:
		var rows: Array = GLYPHS[letter]
		for y in rows.size():
			for i in (rows[y] as String).length():
				if rows[y][i] == "#":
					image.set_pixel(x + i, at.y + y, color)
		x += (rows[0] as String).length() + 1


## The icon with the wordmark on its right; `light` picks the letters for a light background.
func _lockup(icon: Image, light: bool) -> Image:
	var word := _wordmark(light)
	var grid := _blank(GRID + 3 + word.get_width(), GRID)
	grid.blend_rect(icon, Rect2i(0, 0, GRID, GRID), Vector2i.ZERO)
	grid.blend_rect(word, Rect2i(Vector2i.ZERO, word.get_size()),
			Vector2i(GRID + 3, (GRID - word.get_height()) / 2 + 2))
	var image := _blank((grid.get_width() + LOGO_MARGIN * 2) * LOGO_SCALE,
			(GRID + LOGO_MARGIN * 2) * LOGO_SCALE)
	_paste(image, grid, LOGO_SCALE, Vector2i.ONE * LOGO_MARGIN * LOGO_SCALE)
	return image


func _paste(sheet: Image, image: Image, scale: int, at: Vector2i) -> void:
	var big := image.duplicate() as Image
	big.resize(image.get_width() * scale, image.get_height() * scale, Image.INTERPOLATE_NEAREST)
	sheet.blend_rect(big, Rect2i(Vector2i.ZERO, big.get_size()), at)


# --- Shapes, on the grid; a pixel is in a shape when its centre is. ---

func _fill(image: Image, color: Color, inside: Callable) -> void:
	for y in image.get_height():
		for x in image.get_width():
			if inside.call(Vector2(x + 0.5, y + 0.5)):
				image.set_pixel(x, y, image.get_pixel(x, y).blend(color))


func _oval(image: Image, centre: Vector2, radii: Vector2, color: Color) -> void:
	_fill(image, color, func(at: Vector2) -> bool:
		return ((at - centre) / radii).length_squared() <= 1.0)


func _poly(image: Image, points: Array, color: Color) -> void:
	var polygon := PackedVector2Array(points)
	_fill(image, color, func(at: Vector2) -> bool:
		return Geometry2D.is_point_in_polygon(at, polygon))


func _rect(image: Image, x: int, y: int, w: int, h: int, color: Color) -> void:
	_fill(image, color, func(at: Vector2) -> bool:
		return Rect2(x, y, w, h).has_point(at))


## Pixels given one by one: [x, y, x, y, …].
func _dots(image: Image, coords: Array, color: Color) -> void:
	for i in range(0, coords.size(), 2):
		image.set_pixel(coords[i], coords[i + 1], color)


## A one pixel dark edge around everything drawn.
func _outline(image: Image) -> void:
	var source := image.duplicate()
	var area := Rect2i(Vector2i.ZERO, image.get_size())
	for y in image.get_height():
		for x in image.get_width():
			if source.get_pixel(x, y).a > 0.5:
				continue
			for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var near := Vector2i(x, y) + step
				if area.has_point(near) and source.get_pixelv(near).a > 0.5:
					image.set_pixel(x, y, OUTLINE)
					break


## Closed eyes (two small arcs), a mouth and rosy cheeks around `centre`.
func _sleepy_face(image: Image, centre: Vector2i, gap: int) -> void:
	for side: int in [-1, 1]:
		var x := centre.x + side * gap - (2 if side < 0 else 1)
		_dots(image, [x, centre.y, x + 1, centre.y + 1, x + 2, centre.y + 1, x + 3, centre.y],
				OUTLINE)
		_rect(image, x + side * 2 + 1, centre.y + 3, 2, 1, ROSE)
	_rect(image, centre.x - 1, centre.y + 3, 2, 1, OUTLINE)


# --- The lantern. ---

## A wisp glowing inside a storyteller's lantern.
func _lantern(image: Image) -> void:
	# Ring, cap and foot.
	_fill(image, BRONZE, func(at: Vector2) -> bool:
		var far := at.distance_to(Vector2(24, 7))
		return far <= 6.0 and far >= 3.5 and at.y <= 9.0)
	_poly(image, [Vector2(16, 8), Vector2(32, 8), Vector2(39, 15), Vector2(9, 15)], AMBER)
	_rect(image, 17, 9, 11, 1, GOLD)
	_rect(image, 9, 39, 30, 3, AMBER)
	_rect(image, 13, 42, 22, 3, BRONZE)
	# The glass and its two posts.
	_rect(image, 11, 15, 26, 24, GLASS)
	_oval(image, Vector2(24, 28), Vector2(12, 11), Color(MOSS, 0.6))
	_rect(image, 10, 15, 3, 24, BRONZE)
	_rect(image, 35, 15, 3, 24, BRONZE)
	_rect(image, 9, 15, 30, 1, BROWN)
	_outline(image)
	var wisp := _blank(GRID, GRID)
	_oval(wisp, Vector2(24, 30), Vector2(8.5, 7), MIST)
	_poly(wisp, [Vector2(17, 28), Vector2(21, 23), Vector2(27, 17), Vector2(26, 21),
			Vector2(30, 24), Vector2(31, 28)], MIST)
	_oval(wisp, Vector2(24, 35), Vector2(6, 1.6), MIST_SHADE)
	_dots(wisp, [20, 25, 19, 26, 21, 24], CREAM)
	_outline(wisp)
	_sleepy_face(wisp, Vector2i(24, 28), 3)
	image.blend_rect(wisp, Rect2i(0, 0, GRID, GRID), Vector2i.ZERO)
	_dots(image, [15, 19, 32, 21, 31, 34, 15, 33], GOLD)
