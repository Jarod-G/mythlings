extends GutTest
## The ambiance pictures cover every screen size of the game.

const AREAS: Array[Vector2] = [Vector2(360, 640), Vector2(360, 780), Vector2(360, 803),
		Vector2(480, 640), Vector2(400, 640)]
const PICTURE := Vector2(180, 320)


func test_the_picture_covers_the_screen() -> void:
	for area in AREAS:
		for lift: float in [0.0, 64.0]:
			var origin := Vector2(roundf((area.x - 360.0) / 2.0), -lift)
			var rects: Array[Rect2] = []
			for tile in AmbiancePicture.tiles(PICTURE, origin, area):
				var to: Rect2 = tile[0]
				rects.append(Rect2(to.position, to.size.abs()))
			var bare := 0
			for x in range(0, int(area.x), 8):
				for y in range(0, int(area.y), 8):
					var point := Vector2(x + 1, y + 1)
					if not rects.any(func(rect: Rect2) -> bool: return rect.has_point(point)):
						bare += 1
			assert_eq(bare, 0, "%s lifted %d" % [area, lift])
