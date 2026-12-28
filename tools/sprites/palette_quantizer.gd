class_name PaletteQuantizer
extends RefCounted
## Brings a sprite to the Endesga 32 palette (E8-4). The Mist and Light element colors stay
## reserved to monsters of those elements; the other element colors are free to use on a sprite.

const RESERVED_ELEMENTS: Array[String] = ["mist", "light"]
## Monsters whose sprite may use white on top of their element palette: a pale spirit is white
## (human decision on #385, the wolf on 28/12). Every other monster keeps the rule.
const WHITE_ALLOWED: Array[String] = ["yuki_onna", "kyubi_kitsune", "amarok_wolf"]
## OKLab chroma under which a pixel counts as grey.
const GREY_CHROMA := 0.06
## OKLab lightness above which a grey counts as light.
const LIGHT_GREY := 0.7
## What replaces a reserved color: white becomes the lightest grey, Mist pink its dark purple.
const STAND_INS := {"ffffff": "c0cbdc", "b55088": "68386c"}


## The hex colors a sprite of a monster of `element_id` may use; `monster_id` lets the monsters of
## WHITE_ALLOWED keep white.
static func palette_for(element_id: String, monster_id := "") -> PackedStringArray:
	var colors := UiPalette.SOURCE.duplicate()
	for reserved in RESERVED_ELEMENTS:
		var hex := UiPalette.element(reserved).to_html(false)
		if reserved != element_id and not (hex == "ffffff" and monster_id in WHITE_ALLOWED):
			colors.remove_at(colors.find(hex))
	return colors


## A copy of `image` where every visible pixel has the nearest color of the palette, its alpha
## kept. A pixel whose nearest color is not in `colors` takes that color's stand-in. Without white,
## the light greys are first squeezed under the lightest one, so that a white monster keeps its shading.
static func quantize(image: Image, colors: PackedStringArray) -> Image:
	var result: Image = image.duplicate()
	result.convert(Image.FORMAT_RGBA8)
	var labs: Array[Vector3] = []
	for hex in UiPalette.SOURCE:
		labs.append(_oklab(Color(hex)))
	var white := _oklab(Color.WHITE).x
	var top := white
	if not "ffffff" in colors:
		top = _oklab(Color(STAND_INS["ffffff"])).x
	for y in result.get_height():
		for x in result.get_width():
			var pixel := result.get_pixel(x, y)
			if pixel.a > 0.0:
				var lab := _oklab(pixel)
				if lab.x > LIGHT_GREY and Vector2(lab.y, lab.z).length() < GREY_CHROMA:
					lab.x = remap(lab.x, LIGHT_GREY, white, LIGHT_GREY, top)
				var hex := UiPalette.SOURCE[_nearest(lab, labs)]
				if not hex in colors:
					hex = STAND_INS[hex]
				result.set_pixel(x, y, Color(Color(hex), pixel.a))
	return result


## The monster id of a C2 strip name (`monster_<id>_<anim>.png`), "" for another file.
static func monster_id_of(file_name: String) -> String:
	var base := file_name.get_basename()
	var anim := base.get_slice("_", base.get_slice_count("_") - 1)
	if not base.begins_with("monster_") or not anim in MonsterSprites.ANIMATIONS:
		return ""
	return base.trim_prefix("monster_").trim_suffix("_" + anim)


static func _nearest(color: Vector3, palette: Array[Vector3]) -> int:
	var best := 0
	for i in range(1, palette.size()):
		if color.distance_squared_to(palette[i]) < color.distance_squared_to(palette[best]):
			best = i
	return best


## OKLab coordinates, where distances follow what the eye sees (Björn Ottosson's formulas).
static func _oklab(color: Color) -> Vector3:
	var c := color.srgb_to_linear()
	var l := pow(0.4122214708 * c.r + 0.5363325363 * c.g + 0.0514459929 * c.b, 1.0 / 3.0)
	var m := pow(0.2119034982 * c.r + 0.6806995451 * c.g + 0.1073969566 * c.b, 1.0 / 3.0)
	var s := pow(0.0883024619 * c.r + 0.2817188376 * c.g + 0.6299787005 * c.b, 1.0 / 3.0)
	return Vector3(0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
			1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
			0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s)
