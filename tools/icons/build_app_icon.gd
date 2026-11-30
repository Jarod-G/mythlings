extends SceneTree
## The app icon (E10-41), a Mythling asleep on a mossy grimoire under the moon, drawn on a grid
## of 60 x 60 pixels: a full-bleed background and a foreground, on a 48 x 48 area. Writes the
## icons of `assets/icon/` and the launcher capture of `docs/ui/app-icon/`:
## `godot --headless -s tools/icons/build_app_icon.gd`.

const GRID := 60
## Where the drawing area starts in the layers.
const MARGIN := Vector2i(6, 6)
## A launcher shows the middle 72 of the 108 dp of the layers.
const VISIBLE_SIDE := 40
const UPSCALE := 16
## Android adaptive layers: 108 dp, of which a 66 dp circle is never cut.
const LAYER_SIZE := 432
const SAFE_RADIUS := LAYER_SIZE * 66.0 / 108.0 / 2.0
const LEGACY_SIZE := 192
const STORE_SIZE := 512
const ICON_DIR := "res://assets/icon"
const CAPTURE := "res://docs/ui/app-icon/launcher.png"

const OUTLINE := Color("140f0c")
const GOLD := Color("f3d08a")
const AMBER := Color("e8a33d")
const AMBER_DARK := Color("b8702c")
const CREAM := Color("f6ead2")
const CREAM_SHADE := Color("d9c3a0")
const ROSE := Color("d4566a")
const MOSS := Color("6f9a5b")
const MOSS_DARK := Color("476b40")
const NIGHT := Color("1e1830")
const NIGHT_LIGHT := Color("43325c")
const LIGHT_WALL := Color("dfe6ee")
const DARK_WALL := Color("10141c")


func _initialize() -> void:
	for dir in [ICON_DIR, CAPTURE.get_base_dir()]:
		DirAccess.make_dir_recursive_absolute(dir)
	var back := _blank()
	var front := _blank()
	_grimoire_back(back)
	_grimoire_front(front)
	_outline(front)
	var full := back.duplicate() as Image
	full.blend_rect(front, Rect2i(0, 0, GRID, GRID), Vector2i.ZERO)
	var shrink := _safe_scale(front)
	var background := _scaled(back, LAYER_SIZE)
	background.convert(Image.FORMAT_RGB8)
	var foreground := _layer(front, shrink)
	_save(background, "adaptive_background")
	_save(foreground, "adaptive_foreground")
	_save(_layer(_silhouette(front), shrink), "adaptive_monochrome")
	_save(_masked(_visible(full, LEGACY_SIZE), true), "legacy")
	_save(_visible(full, STORE_SIZE), "store")
	var adaptive := background.duplicate() as Image
	adaptive.convert(Image.FORMAT_RGBA8)
	adaptive.blend_rect(foreground, Rect2i(Vector2i.ZERO, foreground.get_size()), Vector2i.ZERO)
	_sheet(adaptive).save_png(CAPTURE)
	quit()


func _save(image: Image, file: String) -> void:
	image.save_png("%s/%s.png" % [ICON_DIR, file])
	print(file)


func _blank() -> Image:
	return Image.create(GRID, GRID, false, Image.FORMAT_RGBA8)


## The grid brought to `size` pixels, blocks kept crisp.
func _scaled(image: Image, size: int) -> Image:
	var result := image.duplicate() as Image
	result.resize(GRID * UPSCALE, GRID * UPSCALE, Image.INTERPOLATE_NEAREST)
	result.resize(size, size, Image.INTERPOLATE_LANCZOS)
	return result


## What a launcher shows of the grid, at `size` pixels.
func _visible(image: Image, size: int) -> Image:
	var from := (GRID - VISIBLE_SIDE) / 2
	var result := image.get_region(Rect2i(from, from, VISIBLE_SIDE, VISIBLE_SIDE))
	result.resize(VISIBLE_SIDE * UPSCALE, VISIBLE_SIDE * UPSCALE, Image.INTERPOLATE_NEAREST)
	result.resize(size, size, Image.INTERPOLATE_LANCZOS)
	return result


## How much to shrink the foreground so that its farthest pixel stays in the safe circle.
func _safe_scale(front: Image) -> float:
	var farthest := 0.0
	for y in GRID:
		for x in GRID:
			if front.get_pixel(x, y).a > 0.0:
				for corner: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2.ONE]:
					farthest = maxf(farthest,
							(Vector2(x, y) + corner).distance_to(Vector2.ONE * GRID / 2.0))
	return minf(1.0, SAFE_RADIUS / (farthest * LAYER_SIZE / GRID))


## A transparent adaptive layer with `image` shrunk by `shrink`, centred.
func _layer(image: Image, shrink: float) -> Image:
	var drawn := _scaled(image, floori(LAYER_SIZE * shrink / 2.0) * 2)
	var layer := Image.create(LAYER_SIZE, LAYER_SIZE, false, Image.FORMAT_RGBA8)
	layer.blit_rect(drawn, Rect2i(Vector2i.ZERO, drawn.get_size()),
			(layer.get_size() - drawn.get_size()) / 2)
	return layer


## The themed icon, tinted by the launcher: white, the dark lines left as holes.
func _silhouette(front: Image) -> Image:
	var result := _blank()
	for y in GRID:
		for x in GRID:
			var color := front.get_pixel(x, y)
			if color.a > 0.5 and not color.is_equal_approx(OUTLINE):
				result.set_pixel(x, y, Color.WHITE)
	return result


## Round and squircle masks on a dark and a light wallpaper, large then at 48 px.
func _sheet(layers: Image) -> Image:
	var side := LAYER_SIZE * 2 / 3
	var shown := layers.get_region(Rect2i((LAYER_SIZE - side) / 2, (LAYER_SIZE - side) / 2,
			side, side))
	var cell := 176
	var width := cell * 4 + 4 * 80
	var sheet := Image.create(width, cell, false, Image.FORMAT_RGBA8)
	sheet.fill_rect(Rect2i(0, 0, width / 2, cell), DARK_WALL)
	sheet.fill_rect(Rect2i(width / 2, 0, width / 2, cell), LIGHT_WALL)
	for half in 2:
		var x := half * width / 2
		for i in 2:
			for size: int in [144, 48]:
				var icon := shown.duplicate() as Image
				icon.resize(size, size, Image.INTERPOLATE_LANCZOS)
				var at := Vector2i(x + 16 + i * cell, 16) if size == 144 \
						else Vector2i(x + cell * 2 + 16 + i * 64, 64)
				sheet.blend_rect(_masked(icon, i == 1), Rect2i(0, 0, size, size), at)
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


# --- The drawing. ---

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
