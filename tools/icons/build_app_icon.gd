extends SceneTree
## The app icon concepts (E10-41), as adaptive icon layers of 60 x 60 pixels: a full-bleed
## background and a foreground, drawn on a 48 x 48 area that stays in the safe circle. Writes
## the previews of each concept:
## `godot --headless -s tools/icons/build_app_icon.gd -- <output dir>`.

const GRID := 60
## Where the drawing area starts in the layers.
const MARGIN := Vector2i(6, 6)
const CENTRE := Vector2(24, 24)
## A launcher shows the middle 72 of the 108 dp of the layers; the store icon a bit more.
const LAUNCHER_SIDE := 40
const STORE_SIDE := 40
const UPSCALE := 16
const CONCEPTS: Array[String] = ["lantern", "grimoire", "face"]

const OUTLINE := Color("140f0c")
const WALNUT := Color("2b211c")
const WALNUT_LIGHT := Color("5a3d2c")
const GOLD := Color("f3d08a")
const FRAME := Color("c9a35b")
const FRAME_DARK := Color("8a6a35")
const AMBER := Color("e8a33d")
const AMBER_DARK := Color("b8702c")
const CREAM := Color("f6ead2")
const CREAM_SHADE := Color("d9c3a0")
const ROSE := Color("d4566a")
const MOSS := Color("6f9a5b")
const MOSS_LIGHT := Color("94bd74")
const MOSS_DARK := Color("476b40")
const NIGHT := Color("1e1830")
const NIGHT_LIGHT := Color("43325c")
const LIGHT_WALL := Color("dfe6ee")
const DARK_WALL := Color("10141c")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var dir: String = args[0] if not args.is_empty() else "user://icons"
	DirAccess.make_dir_recursive_absolute(dir)
	var all: Array[Image] = []
	for concept in CONCEPTS:
		var icon := _compose(concept)
		_crop(icon, STORE_SIDE, 512).save_png("%s/%s_512.png" % [dir, concept])
		all.append(icon)
		print(concept)
	_sheet(all).save_png("%s/launcher.png" % dir)
	quit()


## Both layers of a concept, at UPSCALE times the grid.
func _compose(concept: String) -> Image:
	var back := _blank()
	var front := _blank()
	call("_%s_back" % concept, back)
	call("_%s_front" % concept, front)
	_outline(front)
	back.blend_rect(front, Rect2i(0, 0, GRID, GRID), Vector2i.ZERO)
	back.resize(GRID * UPSCALE, GRID * UPSCALE, Image.INTERPOLATE_NEAREST)
	return back


func _blank() -> Image:
	return Image.create(GRID, GRID, false, Image.FORMAT_RGBA8)


func _crop(icon: Image, side: int, size: int) -> Image:
	var pixels := side * UPSCALE
	var from := (GRID * UPSCALE - pixels) / 2
	var result := icon.get_region(Rect2i(from, from, pixels, pixels))
	result.resize(size, size, Image.INTERPOLATE_LANCZOS)
	return result


## Per concept (a row): round and squircle masks on a dark and a light wallpaper, large then at
## 48 px.
func _sheet(icons: Array[Image]) -> Image:
	var cell := 176
	var width := cell * 4 + 4 * 80
	var sheet := Image.create(width, cell * icons.size(), false, Image.FORMAT_RGBA8)
	for row in icons.size():
		var y := row * cell
		sheet.fill_rect(Rect2i(0, y, width / 2, cell), DARK_WALL)
		sheet.fill_rect(Rect2i(width / 2, y, width / 2, cell), LIGHT_WALL)
		for half in 2:
			var x := half * width / 2
			for i in 2:
				var squircle := i == 1
				var large := _masked(_crop(icons[row], LAUNCHER_SIDE, 144), squircle)
				sheet.blend_rect(large, Rect2i(0, 0, 144, 144),
						Vector2i(x + 16 + i * cell, y + 16))
				var small := _masked(_crop(icons[row], LAUNCHER_SIDE, 48), squircle)
				sheet.blend_rect(small, Rect2i(0, 0, 48, 48),
						Vector2i(x + cell * 2 + 16 + i * 64, y + 64))
	return sheet


func _masked(icon: Image, squircle: bool) -> Image:
	var size := icon.get_width()
	var power := 4.0 if squircle else 2.0
	for y in size:
		for x in size:
			var covered := 0
			for sample in 16:
				var at := Vector2(x + (sample % 4 + 0.5) / 4.0, y + (sample / 4 + 0.5) / 4.0)
				var from := (at / size * 2.0 - Vector2.ONE).abs()
				covered += int(pow(from.x, power) + pow(from.y, power) <= 1.0)
			var color := icon.get_pixel(x, y)
			color.a *= covered / 16.0
			icon.set_pixel(x, y, color)
	return icon


# --- Shapes, on the grid; a pixel is in a shape when its centre is. ---

func _fill(image: Image, color: Color, inside: Callable) -> void:
	for y in GRID:
		for x in GRID:
			if inside.call(Vector2(x + 0.5, y + 0.5) - Vector2(MARGIN)):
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
		image.set_pixelv(Vector2i(coords[i], coords[i + 1]) + MARGIN, color)


## A one pixel dark edge around everything drawn.
func _outline(image: Image) -> void:
	var source := image.duplicate()
	for y in GRID:
		for x in GRID:
			if source.get_pixel(x, y).a > 0.5:
				continue
			for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var near := Vector2i(x, y) + step
				if Rect2i(0, 0, GRID, GRID).has_point(near) \
						and source.get_pixelv(near).a > 0.5:
					image.set_pixel(x, y, OUTLINE)
					break


## Flat rings from `edge` to `middle`, a soft halo in pixel art.
func _halo(image: Image, centre: Vector2, edge: Color, middle: Color) -> void:
	image.fill(edge)
	for i in 4:
		_oval(image, centre, Vector2.ONE * (22.0 - i * 4.0), edge.lerp(middle, (i + 1) / 4.0))


## A big shiny eye, its top left corner at (x, y), 4 x 5.
func _eye(image: Image, x: int, y: int) -> void:
	_rect(image, x + 1, y, 2, 5, OUTLINE)
	_rect(image, x, y + 1, 4, 3, OUTLINE)
	_rect(image, x + 1, y + 1, 2, 1, Color.WHITE)
	_dots(image, [x + 1, y + 2], Color.WHITE)


# --- Concept 1: a Mythling peeking out of a glowing lantern. ---

func _lantern_back(image: Image) -> void:
	_halo(image, Vector2(24, 26), WALNUT, AMBER_DARK.darkened(0.25))


func _lantern_front(image: Image) -> void:
	# Handle and cap.
	_oval(image, Vector2(24, 12), Vector2(5, 4), FRAME)
	for y in range(9, 14):
		for x in range(21, 27):
			if ((Vector2(x + 0.5, y + 0.5) - Vector2(24, 12.5)) / Vector2(3, 2.5)).length() <= 1.0:
				image.set_pixelv(Vector2i(x, y) + MARGIN, Color(0, 0, 0, 0))
	_poly(image, [Vector2(18, 14), Vector2(30, 14), Vector2(35, 18), Vector2(13, 18)], FRAME)
	_rect(image, 18, 14, 12, 1, GOLD)
	# Glass.
	_rect(image, 14, 18, 20, 17, AMBER)
	_oval(image, Vector2(24, 27), Vector2(9, 9), GOLD)
	# The creature: ears, head, face.
	_poly(image, [Vector2(16, 19), Vector2(22, 23), Vector2(17, 28)], CREAM)
	_poly(image, [Vector2(32, 19), Vector2(26, 23), Vector2(31, 28)], CREAM)
	_dots(image, [18, 22, 18, 23, 19, 23, 29, 22, 29, 23, 28, 23], ROSE)
	_oval(image, Vector2(24, 29), Vector2(8.5, 7.5), CREAM)
	_eye(image, 18, 26)
	_eye(image, 26, 26)
	_rect(image, 17, 31, 2, 1, ROSE)
	_rect(image, 29, 31, 2, 1, ROSE)
	_dots(image, [22, 31, 23, 32, 24, 32, 25, 31], OUTLINE)
	# Frame and base, the paws over its rim.
	_rect(image, 13, 18, 2, 18, FRAME)
	_rect(image, 33, 18, 2, 18, FRAME)
	_rect(image, 13, 35, 22, 3, FRAME)
	_rect(image, 13, 35, 22, 1, GOLD)
	_poly(image, [Vector2(17, 38), Vector2(31, 38), Vector2(29, 40), Vector2(19, 40)], FRAME_DARK)
	for x: float in [19.0, 29.0]:
		_oval(image, Vector2(x, 35.5), Vector2(3, 2.2), CREAM)
		_dots(image, [int(x) - 1, 37, int(x) + 1, 37], CREAM_SHADE)


# --- Concept 2: a sleeping Mythling on a mossy grimoire under a crescent moon. ---

func _grimoire_back(image: Image) -> void:
	_halo(image, Vector2(24, 22), NIGHT, NIGHT_LIGHT)
	_dots(image, [11, 18, 15, 11, 37, 25, 33, 38, 9, 31], CREAM)


func _grimoire_front(image: Image) -> void:
	# Crescent moon, clear of the ears.
	_fill(image, GOLD, func(at: Vector2) -> bool:
		return at.distance_to(Vector2(33, 13)) <= 6.0 and at.distance_to(Vector2(30, 11)) > 5.5)
	# The book, seen from the front.
	_rect(image, 11, 31, 26, 7, MOSS_DARK)
	_rect(image, 13, 33, 24, 3, CREAM)
	_rect(image, 13, 35, 24, 1, CREAM_SHADE)
	_rect(image, 11, 30, 26, 2, MOSS)
	_rect(image, 11, 31, 3, 7, MOSS)
	_dots(image, [11, 30, 12, 30, 11, 31, 35, 37, 36, 37, 36, 36, 11, 37, 12, 37, 11, 36], GOLD)
	# The creature curled up: the body behind, then the head with its own edge.
	_oval(image, Vector2(28, 25), Vector2(9, 6), AMBER_DARK)
	_oval(image, Vector2(29, 23.5), Vector2(6.5, 3.5), AMBER)
	_poly(image, [Vector2(10, 12), Vector2(20, 19), Vector2(10, 25)], OUTLINE)
	_poly(image, [Vector2(27, 12), Vector2(27, 25), Vector2(17, 19)], OUTLINE)
	_oval(image, Vector2(18.5, 25), Vector2(9.5, 7.5), OUTLINE)
	_poly(image, [Vector2(11, 14), Vector2(19, 20), Vector2(11, 24)], AMBER)
	_poly(image, [Vector2(26, 14), Vector2(26, 24), Vector2(18, 20)], AMBER)
	_dots(image, [12, 17, 12, 18, 12, 19, 13, 18, 13, 19, 24, 17, 24, 18, 24, 19, 23, 18, 23, 19], ROSE)
	_oval(image, Vector2(18.5, 25), Vector2(8.5, 6.5), AMBER)
	_oval(image, Vector2(18.5, 28), Vector2(5, 3), CREAM)
	# Closed eyes, nose, cheeks.
	_dots(image, [13, 24, 14, 25, 15, 25, 16, 24, 20, 24, 21, 25, 22, 25, 23, 24], OUTLINE)
	_dots(image, [18, 27, 19, 27], ROSE)
	_dots(image, [12, 27, 13, 27, 24, 27, 25, 27], ROSE)
	# The tail wraps in front, a paw rests on the cover.
	_oval(image, Vector2(31, 29.5), Vector2(6.5, 2.5), AMBER)
	_oval(image, Vector2(26.5, 30), Vector2(2.5, 2), CREAM)


# --- Concept 3: a round horned face in a gold rim. ---

func _face_back(image: Image) -> void:
	_halo(image, CENTRE, WALNUT, WALNUT_LIGHT)
	_oval(image, CENTRE, Vector2.ONE * 15.5, FRAME)
	_oval(image, CENTRE, Vector2.ONE * 14.0, NIGHT)
	_oval(image, CENTRE, Vector2.ONE * 12.0, NIGHT.lerp(NIGHT_LIGHT, 0.6))


func _face_front(image: Image) -> void:
	# Horns.
	_poly(image, [Vector2(15, 23), Vector2(11, 17), Vector2(13, 10), Vector2(15, 15),
			Vector2(20, 18)], GOLD)
	_poly(image, [Vector2(33, 23), Vector2(37, 17), Vector2(35, 10), Vector2(33, 15),
			Vector2(28, 18)], GOLD)
	# Head.
	_oval(image, Vector2(24, 26), Vector2(11.5, 10.5), MOSS)
	_oval(image, Vector2(24, 23), Vector2(8, 5), MOSS_LIGHT)
	_oval(image, Vector2(24, 32), Vector2(7, 3.5), CREAM)
	# Forehead gem.
	_dots(image, [23, 18, 24, 18, 22, 19, 25, 19, 23, 20, 24, 20], AMBER)
	_dots(image, [23, 19, 24, 19], GOLD)
	_eye(image, 17, 23)
	_eye(image, 27, 23)
	_rect(image, 15, 29, 2, 1, ROSE)
	_rect(image, 31, 29, 2, 1, ROSE)
	# Smile with one little fang.
	_dots(image, [20, 30, 21, 31, 22, 31, 23, 31, 24, 31, 25, 31, 26, 31, 27, 30], OUTLINE)
	_dots(image, [25, 32], Color.WHITE)
