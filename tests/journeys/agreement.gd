extends RefCounted
## One check for every screen (#906): what is visible about a monster or a currency equals the
## player state, no text key is left raw and nothing leaves 360x640. A new screen that shows a
## monster or a currency registers it here (see `_check`).

const SCREEN := Vector2(360, 640)
const RAW_KEY := "\\b(ui|monster|skill|glossary|notes|dialogue|link|title|relic|talent|region)\\.[a-z0-9_]+\\b"

var _main: Control
var _state: PlayerState
var _insight := TeamInsight.load_from(DataLoader.new())
var _raw := RegEx.create_from_string(RAW_KEY)
var _problems: PackedStringArray


## Every mismatch of the screens of `main` with `state`, as "screen: shown, expected".
func problems(main: Control, state: PlayerState) -> PackedStringArray:
	_main = main
	_state = state
	_problems = PackedStringArray()
	_walk(main, false)
	return _problems


func _walk(node: Node, scrolled: bool) -> void:
	if node is CanvasItem and not (node as CanvasItem).visible:
		return
	if node is Control:
		_check(node)
		_check_text(node)
		_check_bounds(node, scrolled)
	var inside := scrolled or node is ScrollContainer
	for child in node.get_children():
		# The open sheet covers the grid, which is filled again when it closes.
		if node is GrimoireScreen and node.is_sheet_open() and child != node.get_sheet() \
				and child != node.get_upgrade_screen() and not child.is_ancestor_of(node.get_sheet()):
			continue
		_walk(child, inside)


## The registry: one branch per control that states something about a monster or a currency.
func _check(node: Control) -> void:
	if node is CurrencyChip:
		var chip := node as CurrencyChip
		var currency := chip.get_currency()
		# "+12" chips are gains, not totals.
		if _state.to_dict()["currencies"].has(currency) and not chip.get_amount_text().begins_with("+"):
			_expect(node, currency, chip.get_amount_text(),
					NumberFormat.compact(_state.get_currency(currency)))
	elif node is MonsterCard:
		var card := node as MonsterCard
		if card.get_level_text() != "":
			if not _state.owns(card.monster_id):
				_expect(node, card.monster_id + " level", card.get_level_text(), "")
				return
			var owned := _state.get_monster(card.monster_id)
			_expect(node, card.monster_id + " level", card.get_level_text(),
					_main.tr("ui.team.level") % owned["level"])
			_expect(node, card.monster_id + " stars", card.get_stars_text(),
					str(owned["stars"]) if owned["stars"] > 0 else "")
	elif node is PlacementSlot:
		var slot := node as PlacementSlot
		if not slot.foe and _state.owns(slot.monster_id) and slot.get_level_text() != "":
			_expect(node, slot.monster_id + " level", slot.get_level_text(),
					_main.tr("ui.placement.level") % _state.get_monster(slot.monster_id)["level"])
	elif node is MonsterSheet:
		var sheet := node as MonsterSheet
		var id := sheet.get_monster_id()
		if _state.owns(id):
			var owned := _state.get_monster(id)
			_expect(node, id + " header", sheet.get_progress_text(), "%s · %s · %s" % [
					_main.tr("ui.grimoire.level") % owned["level"],
					_main.tr("ui.grimoire.awakening") % [owned["stars"], PlayerState.STARS_MAX],
					_main.tr("ui.team.power") % NumberFormat.compact(_insight.power(_state, id))])
	elif node is PlacementScreen:
		var placement := node as PlacementScreen
		# The challenge's imposed team is not the player's.
		var units := placement.board.to_team() if placement.board else []
		if placement.get_power_text() != "" and units.all(func(unit: Dictionary) -> bool:
				return _state.owns(unit["monster_id"])):
			var power := 0
			for unit: Dictionary in units:
				power += _insight.power(_state, unit["monster_id"])
			_expect(node, "team power", placement.get_power_text(), NumberFormat.compact(power))
	elif node.has_meta(&"monster_level_of"):
		var id: String = node.get_meta(&"monster_level_of")
		_expect(node, id + " level", (node as Label).text,
				_main.tr("ui.team.level") % _state.get_monster(id)["level"])


func _check_text(node: Control) -> void:
	var text := ""
	if node is Label or node is Button:
		text = node.atr(node.text)
	elif node is RichTextLabel:
		text = (node as RichTextLabel).get_parsed_text()
	var found := _raw.search(text)
	if found:
		_problems.append("%s: raw text key \"%s\"" % [_where(node), found.get_string()])


## Buttons and texts stay on the screen; a scrolled list may run below it, never to the side.
func _check_bounds(node: Control, scrolled: bool) -> void:
	if not (node is Label or node is BaseButton) or (node is Label and node.text == ""):
		return
	var rect := node.get_global_rect()
	rect.position -= _main.global_position
	var outside := rect.position.x < -1.0 or rect.end.x > SCREEN.x + 1.0
	if not scrolled:
		outside = outside or rect.position.y < -1.0 or rect.end.y > SCREEN.y + 1.0
	if outside:
		_problems.append("%s: \"%s\" outside 360x640 at %s" % [_where(node), node.get("text"), rect])


func _expect(node: Node, what: String, shown: String, right: String) -> void:
	if shown != right:
		_problems.append("%s: %s shows \"%s\", expected \"%s\"" % [_where(node), what, shown, right])


## The screen of `node`: its ancestor just under Main, then the node's name.
func _where(node: Node) -> String:
	var screen := node
	while screen.get_parent() and screen.get_parent() != _main:
		screen = screen.get_parent()
	var path: Array[String] = []
	var at := node
	while at != _main:
		var script: Script = at.get_script()
		path.push_front(script.resource_path.get_file() if script else String(at.name))
		at = at.get_parent()
	return "%s [%s]" % [screen.name, "/".join(path)]
