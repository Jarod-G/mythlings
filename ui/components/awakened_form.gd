class_name AwakenedForm
extends RefCounted
## The awakened form (#889), painted on a placed frame of `MonsterSprites`: at the last star, flames
## of the element behind the body, a gold rim, lit light parts, a dotted ring and sparks; before it,
## from `RING_STARS`, only a faint ring. Baked once per frame and cached there, so a fight pays
## nothing for it. No sprite file is edited. Display only.

enum Stage { NONE, RING, FULL }

## The first star that shows the faint ring.
const RING_STARS := 3
## Pictures of one turn of the flames.
const PHASES := 4
const RIM := Color("ffd84d")
const SPARK := Color("fff3c4")
## How much the lightest parts take the light of the element, and how light they must be.
const LIGHT_SHARE := 0.45
const LIGHT_VALUE := 0.75
## Flame reach from the body: sideways, and how much it stretches upwards.
const REACH := 4.2
const BANDS: Array[float] = [2.2, 3.2, REACH]
const RISE := 1.5
const TONGUE := 1.0
const SPARKS: Array[Vector2i] = [Vector2i(-17, 10), Vector2i(15, 4), Vector2i(-9, 2), Vector2i(18, 26)]


## The stage of a monster with `stars` of `max_stars`; `shown` is the switch of the sheet.
static func stage_of(stars: int, max_stars: int, shown: bool) -> Stage:
	if stars >= max_stars and shown:
		return Stage.FULL
	return Stage.RING if stars >= RING_STARS else Stage.NONE


## Paints `stage` on `frame` (RGBA8). `phase` moves the flames and sparks from a frame to the next;
## `ground` is the row of the feet.
static func paint(frame: Image, element_id: String, stage: Stage, phase: int, ground: int) -> void:
	if stage == Stage.NONE:
		return
	var used := frame.get_used_rect()
	if used.size == Vector2i.ZERO:
		return
	var colour := UiPalette.element(element_id)
	var size := frame.get_size()
	var body := PackedByteArray()
	body.resize(size.x * size.y)
	for y in size.y:
		for x in size.x:
			body[y * size.x + x] = 1 if frame.get_pixel(x, y).a > 0.5 else 0
	if stage == Stage.FULL:
		_light(frame, body, colour)
		var edge := _edge(body, size)
		for point in edge:
			for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				_behind(frame, point + step, RIM)
		_flames(frame, edge, colour, phase)
	_ring(frame, used, colour, ground, 1.0 if stage == Stage.FULL else 0.5)
	if stage == Stage.FULL:
		for i in SPARKS.size():
			var rise := (phase + i * 2) % PHASES
			_behind(frame, Vector2i(size.x / 2 + SPARKS[i].x, used.position.y + SPARKS[i].y - rise), SPARK)


static func _light(frame: Image, body: PackedByteArray, colour: Color) -> void:
	var light := colour.lightened(0.55)
	for y in frame.get_height():
		for x in frame.get_width():
			if body[y * frame.get_width() + x] == 0:
				continue
			var pixel := frame.get_pixel(x, y)
			if pixel.v >= LIGHT_VALUE:
				frame.set_pixel(x, y, Color(pixel.lerp(light, LIGHT_SHARE), pixel.a))


## Body pixels with an empty neighbour.
static func _edge(body: PackedByteArray, size: Vector2i) -> Array[Vector2i]:
	var edge: Array[Vector2i] = []
	for y in size.y:
		for x in size.x:
			var i := y * size.x + x
			if body[i] == 0:
				continue
			if x == 0 or y == 0 or x == size.x - 1 or y == size.y - 1 or body[i - 1] == 0 \
					or body[i + 1] == 0 or body[i - size.x] == 0 or body[i + size.x] == 0:
				edge.append(Vector2i(x, y))
	return edge


## Three steps of colour around the body, stretched upwards in tongues (10 px at most).
static func _flames(frame: Image, edge: Array[Vector2i], colour: Color, phase: int) -> void:
	var size := frame.get_size()
	var near := PackedFloat32Array()
	near.resize(size.x * size.y)
	near.fill(INF)
	var tongues := PackedFloat32Array()
	for x in size.x:
		tongues.append(RISE + TONGUE * maxf(sin(x * 0.75 + phase * TAU / PHASES), 0.0))
	var side := ceili(REACH)
	for point in edge:
		for x in range(maxi(point.x - side, 0), mini(point.x + side + 1, size.x)):
			var up := ceili(REACH * tongues[x])
			for y in range(maxi(point.y - up, 0), mini(point.y + 2, size.y)):
				var rise := float(point.y - y)
				var distance := Vector2(x - point.x, rise / tongues[x] if rise > 0.0 else -rise * 3.0).length()
				var i := y * size.x + x
				near[i] = minf(near[i], distance)
	var steps: Array[Color] = [colour.lightened(0.45), colour, Color(colour.darkened(0.35), 0.75)]
	for y in size.y:
		for x in size.x:
			var distance := near[y * size.x + x]
			for band in BANDS.size():
				if distance <= BANDS[band]:
					_behind(frame, Vector2i(x, y), steps[band])
					break


static func _ring(frame: Image, used: Rect2i, colour: Color, ground: int, alpha: float) -> void:
	var centre := Vector2(used.get_center().x, ground - 1)
	var radius := Vector2(minf(used.size.x / 2.0 + 5.0, frame.get_width() / 2.0 - 2.0), 3.0)
	for i in 40:
		if i % 4 == 3:
			continue
		var at := centre + Vector2.from_angle(TAU * i / 40.0) * radius
		_behind(frame, Vector2i(at.round()), Color(colour.lightened(0.2), alpha))


## Only where nothing is drawn yet: the body and what is nearer stay on top.
static func _behind(frame: Image, at: Vector2i, colour: Color) -> void:
	if at.x >= 0 and at.y >= 0 and at.x < frame.get_width() and at.y < frame.get_height() \
			and frame.get_pixelv(at).a == 0.0:
		frame.set_pixelv(at, colour)
