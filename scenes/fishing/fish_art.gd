class_name FishArt
extends RefCounted
## The fish of La Pêche (#967): round 16x9 pictures with cheeks, built from one drawing and the
## colours and marks of each fish, after `docs/art/prototypes/minigames.html`. Display only.

const SIZE := Vector2(16, 9)
## o outline, a body, b belly, w eye light, r cheek; head to the left.
const ROWS: Array[String] = ["......oooo......", "....ooaaaaoo..o.", "...oaaaaaaaaooao",
		"..oaawaaaaaaaaao", "..oaaooaaaaaaaao", "..oarraabaaaaaao", "...obbbbbbaaooao",
		"....oobbbboo..o.", "......oooo......"]
const OUTLINE := Color("2a1c2e")
const CHEEK := Color("ff6f8f")
const SHADE := Color("050a1c")
const CROWN := Color("ffd84d")
## id -> [body, belly, mark]
const LOOKS := {
	"reed_gudgeon": ["7fd08a", "e2f7d8", ""],
	"silver_bleak": ["b8c8dc", "f4f8ff", "stripes"],
	"moss_perch": ["5fae6c", "cfe8a8", "dots"],
	"mud_tench": ["b9a58c", "efe4d0", ""],
	"pebble_loach": ["f58aa8", "ffd9e2", "dots"],
	"ferry_pike": ["8fb6ff", "e6f0ff", "stripes"],
	"heron_trout": ["ff9d5c", "ffe3c8", "dots"],
	"lantern_fish": ["ffd45c", "fff0c0", "lamp"],
	"well_catfish": ["9a8ae0", "e4dcff", "dots"],
	"pale_koi": ["f4efff", "ffffff", "patches"],
	"mist_eel": ["6fd0d8", "dcf8f8", "stripes"],
	"moon_carp": ["6a5cd0", "d8ccff", "crown"],
}
## Mark -> [colour, pixels].
const MARKS := {
	"stripes": ["ffffff88", [Rect2i(7, 2, 1, 5), Rect2i(9, 3, 1, 4)]],
	"dots": ["ffffff99", [Rect2i(7, 2, 1, 1), Rect2i(9, 4, 1, 1), Rect2i(8, 6, 1, 1),
			Rect2i(10, 3, 1, 1)]],
	"lamp": ["ffffff", [Rect2i(2, 0, 2, 2)]],
	"patches": ["ff7a5c", [Rect2i(7, 1, 3, 2), Rect2i(10, 4, 2, 2)]],
	"crown": ["ffd84d", [Rect2i(5, 0, 1, 2), Rect2i(7, 0, 1, 2), Rect2i(9, 0, 1, 2),
			Rect2i(5, 1, 5, 1)]],
}

static var _cache := {}


## The picture of the fish `id`; a plain silhouette for "" (swimming, or not caught yet).
static func texture(id := "") -> ImageTexture:
	if not _cache.has(id):
		var look: Array = LOOKS.get(id, [])
		var colours := {"o": OUTLINE, "w": Color.WHITE, "r": CHEEK,
				"a": Color(look[0]) if look else SHADE, "b": Color(look[1]) if look else SHADE}
		var image := Image.create_empty(int(SIZE.x), int(SIZE.y), false, Image.FORMAT_RGBA8)
		for y in ROWS.size():
			for x in ROWS[y].length():
				var key := ROWS[y][x]
				if colours.has(key):
					image.set_pixel(x, y, colours[key] if look else SHADE)
		if look and MARKS.has(look[2]):
			for rect: Rect2i in MARKS[look[2]][1]:
				image.fill_rect(rect, Color(MARKS[look[2]][0]))
		_cache[id] = ImageTexture.create_from_image(image)
	return _cache[id]
