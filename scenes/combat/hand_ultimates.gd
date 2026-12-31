class_name HandUltimates
extends Control
## Trial (Jarod, 30/12, made clear on 31/12): the player fires the ultimates. One card per monster
## between the two teams: it fills with the gauge, then shines and asks for a tap. A line says what
## to do now; after a cast the time slows down and a bar shows how long is left to chain another
## monster. Each link says how much harder it hits, and the end of the chain gives the damage done.
## The first time, the fight stops and shows the three gestures. Display and taps only: the fight is
## computed again by the engine with the taps so far.

## `uid` was tapped with its gauge full.
signal cast_requested(uid: String)

const CARD := Vector2(62, 76)
const CARD_GAP := 6.0
const BAR := Vector2(220, 8)
## The time of the fight while a chain can go on.
const SLOW := 0.35
const TITLE_SIZE := 32
const SUMMARY_SECONDS := 1.8
const DIM := Color(0.05, 0.03, 0.07, 0.62)
const DONE_COLOR := Color("8fd06f")
## Title colours of the links, the longer the hotter.
const HEAT: Array[Color] = [Color("fff1c2"), Color("ffd35c"), Color("ff9d3c"), Color("ff6a3c"),
		Color("ff4a5c")]
## The steps of the first time.
enum Guide { WAIT, FIRST, SECOND, END, DONE }

## The first time is shown once per run of the game.
static var guided := false

var guide := Guide.DONE if guided else Guide.WAIT
var _left := 0.0
var _window := 1.0
var _chain := 0
var _damage := 0
## The monsters already in the chain: each counts once.
var _chained := {}
var _cards := {}  # uid -> Card
var _order: Array[String] = []
var _views := {}  # uid -> CombatUnitView
var _ready_uids := {}
var _time := 0.0
var _hold := 0.0
## A tap waits for its ultimate: the fight must go on until it is cast.
var _casting := false
var _shade := ColorRect.new()
var _line := Label.new()
var _title := Label.new()
var _detail := Label.new()
var _understood := Button.new()


func _init(window: float) -> void:
	_window = window
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)
	_shade.color = DIM
	_shade.set_anchors_preset(PRESET_FULL_RECT)
	_shade.mouse_filter = MOUSE_FILTER_IGNORE
	_shade.hide()
	add_child(_shade)
	for label: Label in [_line, _title, _detail]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = MOUSE_FILTER_IGNORE
		label.add_theme_constant_override(&"outline_size", 6)
		label.add_theme_color_override(&"font_outline_color", Color("1a1010"))
		add_child(label)
	_title.theme_type_variation = &"TitleLabel"
	_title.add_theme_font_size_override(&"font_size", TITLE_SIZE)
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.modulate.a = 0.0
	_detail.modulate.a = 0.0
	_understood.theme_type_variation = &"PrimaryButton"
	_understood.custom_minimum_size = Vector2(180, 52)
	_understood.pressed.connect(_end_guide)
	_understood.hide()
	add_child(_understood)


func _ready() -> void:
	_understood.text = tr("ui.trial.understood")


func add_unit(uid: String, view: CombatUnitView, monster_id := "", element := "") -> void:
	_views[uid] = view
	var card := Card.new()
	card.show_monster(monster_id, element)
	card.pressed.connect(_tap.bind(uid))
	add_child(card)
	_cards[uid] = card
	_order.append(uid)


func get_button(uid: String) -> Button:
	return _cards.get(uid)


## What the line says now.
func get_line() -> String:
	return _line.text


func get_title() -> String:
	return _title.text


func get_understood_button() -> Button:
	return _understood


## How fast the fight goes: stopped by the first-time steps, slow while a chain can go on.
func time_scale() -> float:
	if guide in [Guide.FIRST, Guide.SECOND, Guide.END] and _hold <= 0.0 and not _casting:
		return 0.0
	return SLOW if _can_go_on() else 1.0


## `waiting`: the monsters with a full gauge, by uid. `units`: the state of every unit.
func show_ready(waiting: Dictionary, units := {}) -> void:
	_ready_uids = waiting
	for uid: String in _cards:
		var card: Card = _cards[uid]
		var unit: Dictionary = units.get(uid, {})
		card.alive = unit.get("alive", true)
		card.share = clampf(float(unit.get("energy", 0)) / maxf(unit.get("max_energy", 1), 1.0),
				0.0, 1.0)
		card.in_chain = _left > 0.0 and _chained.has(uid)
		card.ready_now = waiting.has(uid) and not card.in_chain
		card.disabled = not card.ready_now
	if guide == Guide.WAIT and waiting.size() >= 2:
		guide = Guide.FIRST
	_say()


## `chain`: 1 for a lone ultimate, 2 and more when it follows another in time.
func show_cast(uid: String, chain: int, blast := false) -> void:
	if chain < 2:
		_chained = {}
		_damage = 0
	_casting = false
	_chain = chain
	_chained[uid] = true
	_left = _window
	if guide == Guide.FIRST:
		guide = Guide.SECOND
		_hold = 0.9
	elif guide == Guide.SECOND:
		guide = Guide.END
		_hold = 1.4
	if chain >= 2:
		_pop(tr("ui.trial.blast" if blast else "ui.trial.combo") % chain,
				tr("ui.trial.blast_why") if blast else tr("ui.trial.power") % chain, chain)
		var audio := AudioDirector.of(self) if is_inside_tree() else null
		if audio:
			audio.play_sfx(&"crit")
			audio.vibrate(15 * chain)
	_say()


## Damage done by an ultimate of the chain.
func add_damage(amount: int) -> void:
	_damage += amount


## The window closes with the time of the fight, not the one of the screen.
func pass_time(seconds: float) -> void:
	if _left <= 0.0:
		return
	_left = maxf(_left - seconds, 0.0)
	if _left == 0.0:
		_end_chain()


func can_chain(uid: String) -> bool:
	return _left > 0.0 and not _chained.has(uid)


func _can_go_on() -> bool:
	return _left > 0.0 and _ready_uids.keys().any(can_chain)


func _end_chain() -> void:
	if _chain >= 2:
		_pop(tr("ui.trial.done") % _chain, tr("ui.trial.damage") % _damage, _chain)
	_chain = 0
	_chained = {}


func _say() -> void:
	var text := tr("ui.trial.charging")
	if guide == Guide.FIRST:
		text = tr("ui.trial.guide_first")
	elif guide == Guide.SECOND:
		text = tr("ui.trial.guide_second")
	elif guide == Guide.END:
		text = ""
	elif _can_go_on():
		text = tr("ui.trial.quick")
	elif _left > 0.0:
		text = tr("ui.trial.running")
	elif not _ready_uids.is_empty():
		text = tr("ui.trial.tap") if _ready_uids.size() < 2 else tr("ui.trial.tap_many") \
				% _ready_uids.size()
	_line.text = text


## The big words over the cards: they jump, stay, and go.
func _pop(text: String, detail: String, chain: int) -> void:
	_title.text = text
	_detail.text = detail
	var heat := HEAT[mini(chain, HEAT.size()) - 1]
	_title.add_theme_color_override(&"font_color", heat)
	for label: Label in [_title, _detail]:
		label.modulate.a = 1.0
	if not is_inside_tree():
		return
	var tween := create_tween()
	if not Motion.is_reduced():
		_title.pivot_offset = _title.size / 2.0
		_title.scale = Vector2.ONE * (1.4 + 0.15 * chain)
		tween.tween_property(_title, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK) \
				.set_ease(Tween.EASE_OUT)
	tween.tween_interval(SUMMARY_SECONDS)
	tween.tween_property(_title, "modulate:a", 0.0, 0.25)
	tween.parallel().tween_property(_detail, "modulate:a", 0.0, 0.25)
	if _popping and _popping.is_valid():
		_popping.kill()
	_popping = tween


var _popping: Tween


func _end_guide() -> void:
	guided = true
	guide = Guide.DONE
	_shade.hide()
	_understood.hide()
	_title.modulate.a = 0.0
	_detail.modulate.a = 0.0
	_say()


func _process(delta: float) -> void:
	_time += delta
	_hold = maxf(_hold - delta, 0.0)
	_place()
	var stopped := time_scale() == 0.0
	_shade.visible = stopped
	if stopped and guide == Guide.END and not _understood.visible:
		_understood.show()
		if _popping and _popping.is_valid():
			_popping.kill()
		_title.text = tr("ui.trial.guide_title")
		_detail.text = tr("ui.trial.guide_end")
		_title.modulate.a = 1.0
		_detail.modulate.a = 1.0
	for uid: String in _cards:
		_cards[uid].time = _time
		_cards[uid].call_out = _ready_uids.has(uid) and (_left <= 0.0 or can_chain(uid))
		_cards[uid].queue_redraw()
	queue_redraw()


## The cards stand between the two teams.
func _place() -> void:
	var top := 0.0
	var bottom := size.y
	for view: CombatUnitView in get_parent().get_unit_views() if get_parent() is CombatReplay else []:
		var rect := view.get_global_rect()
		rect.position -= global_position
		if view in _views.values():
			bottom = minf(bottom, rect.position.y)
		else:
			top = maxf(top, rect.end.y)
	var middle := roundf((top + bottom) / 2.0)
	var width := _order.size() * (CARD.x + CARD_GAP) - CARD_GAP
	for i in _order.size():
		_cards[_order[i]].position = Vector2(roundf((size.x - width) / 2.0) + i * (CARD.x + CARD_GAP),
				middle - CARD.y / 2.0 + 8.0)
	var under := middle + CARD.y / 2.0 + 8.0
	_put(_line, under + BAR.y + 8.0)
	_put(_title, under - CARD.y - 64.0)
	_put(_detail, under + BAR.y + 12.0 if _understood.visible else under - CARD.y - 28.0)
	_understood.position = Vector2((size.x - _understood.size.x) / 2.0, under + 112.0).round()


func _put(label: Label, y: float) -> void:
	label.position = Vector2(8, y)
	label.size = Vector2(size.x - 16, 0)


func _draw() -> void:
	if _left <= 0.0 or guide in [Guide.SECOND, Guide.END]:
		return
	var card: Card = _cards[_order[0]]
	var at := Vector2((size.x - BAR.x) / 2.0, card.position.y + CARD.y + 8.0).round()
	draw_rect(Rect2(at, BAR).grow(2), Color("1a1010"))
	draw_rect(Rect2(at, Vector2(BAR.x * _left / _window, BAR.y)),
			HEAT[mini(_chain, HEAT.size() - 1)])


func _tap(uid: String) -> void:
	if _cards[uid].disabled or guide == Guide.END or _hold > 0.0:
		return
	_ready_uids.erase(uid)
	_cards[uid].disabled = true
	_casting = true
	cast_requested.emit(uid)


## The ultimate of one monster: its face, the gauge that fills it, "Prêt !" when it can be fired.
class Card:
	extends Button

	var share := 0.0
	var alive := true
	var ready_now := false
	var in_chain := false
	## Tap me: the card jumps and shines.
	var call_out := false
	var time := 0.0
	var _element := ""
	var _portrait := MonsterPortrait.new()
	var _word := Label.new()

	func _init() -> void:
		focus_mode = FOCUS_NONE
		size = CARD
		custom_minimum_size = CARD
		for state: String in ["normal", "hover", "pressed", "disabled"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
		_portrait.position = Vector2(7, 6)
		_portrait.size = Vector2(48, 48)
		_portrait.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(_portrait)
		_word.position = Vector2(0, 55)
		_word.size = Vector2(CARD.x, 18)
		_word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_word.add_theme_font_size_override(&"font_size", 13)
		_word.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(_word)

	func show_monster(monster_id: String, element: String) -> void:
		_element = element
		if monster_id != "":
			_portrait.show_monster(monster_id, element, true)

	func _draw() -> void:
		var hop := 0.0
		if call_out and not Motion.is_reduced():
			hop = -absf(sin(time * 6.0)) * 6.0
		draw_set_transform(Vector2(0, hop))
		_portrait.position.y = 6 + hop
		_word.position.y = 55 + hop
		var box := Rect2(Vector2.ZERO, CARD)
		var tint: Color = UiPalette.element(_element) if UiPalette.ELEMENTS.has(_element) \
				else UiPalette.GOLD
		if call_out:
			draw_rect(box.grow(5), Color(UiPalette.GOLD, 0.35))
		draw_rect(box, Color("1a1010"))
		draw_rect(box.grow(-2), Color("33241f"))
		if alive:
			var full := box.grow(-2)
			var height := roundf(full.size.y * share)
			draw_rect(Rect2(full.position.x, full.end.y - height, full.size.x, height),
					Color(tint, 0.75 if ready_now else 0.4))
		draw_rect(box.grow(-1), UiPalette.GOLD if ready_now else Color("6d5238"), false,
				3.0 if ready_now else 2.0)
		draw_set_transform(Vector2.ZERO)
		_portrait.modulate = Color.WHITE if ready_now or in_chain else Color(0.6, 0.6, 0.65)
		if not alive:
			_portrait.modulate = Color(0.25, 0.25, 0.3)
		_word.text = ""
		if in_chain:
			_word.text = tr("ui.trial.sent")
			_word.add_theme_color_override(&"font_color", DONE_COLOR)
		elif ready_now:
			_word.text = tr("ui.trial.ready")
			_word.add_theme_color_override(&"font_color", Color.WHITE)
		elif alive:
			_word.text = "%d\u00a0%%" % roundi(share * 100.0)
			_word.add_theme_color_override(&"font_color", Color("d8bd94"))
