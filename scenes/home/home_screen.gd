class_name HomeScreen
extends Control
## Home (E7-2, E10-3, #857, #965): the druid's camp. On top, straight on the picture, the avatar and
## name that open the profile, Storyteller Rank and XP, "Réglages" and one line of currencies. Plates
## on the sides ("Quêtes" and "Livre" left, "Équipe" and "Courrier" right), "Coffre" beside the big
## "Jouer" button naming the region and level. The board and the book of the picture open Quêtes and
## Livre, the house opens the shelf of trophies. The team rests in an arc before the fire and the
## house grows with the rank. The modes are in the navigation bar. Display only: what is unlocked
## comes from `UnlockRules`.

signal play_requested
## The player tapped the open daily quests button.
signal quests_requested
## "Équipe": the main team, edited in the placement screen (E16-11).
signal team_requested
## The player tapped the arrow of a monster ready to level up.
signal team_level_requested
## The player asked for the Storyteller's Book.
signal book_requested
## The Book opened on one chapter.
signal book_chapter_requested(chapter: String)
## The player wants the place where `currency` is earned (EARN_PLACES).
signal earn_requested(currency: String)
## The player tapped their avatar.
signal profile_requested
## The player tapped the "Nouveautés" letter.
signal letter_requested
## "Compte et sauvegarde" of the settings (E14-11).
signal account_requested
## "Revoir le prologue" of the settings.
signal prologue_requested
## Trial of the hand-fired ultimates.
signal trial_requested
## "Passer le tutoriel" in the settings, for players who know the game (E12-10).
signal tutorial_skip_requested
## The player tapped the AFK chest.
signal collect_requested
## The settings are about to cover the screen (#908: the picture of a report is taken now).
signal settings_opening
signal report_requested
## The plate of the goal of the moment was tapped (#915).
signal goal_requested(goal: Dictionary)
## "Aller à la <région>" of the visitor's letter (#872).
signal visitor_region_requested(region: String)
## A locked entry that waits for a Storyteller Rank was tapped (#937).
signal rank_requested(rank: int)

## The smallest touch target, in px.
const MIN_TOUCH := 48.0
const BANNER := "res://assets/sprites/ambiance/tune.png"
## The room left under the header of the settings for their picture.
const BANNER_GAP := 122.0
## The currencies of the top bar, each with its glossary term.
const CURRENCIES: Array[String] = ["gold", "souls", "scales", "mist_shards"]
## Where each top-bar currency is earned: the campaign, the daily quests, the Événements tab.
const EARN_PLACES := {"gold": "campaign", "souls": "campaign", "scales": "quests",
		"mist_shards": "events"}
const ROUND_SIZE := Vector2(52, 52)
const NOTICE_SECONDS := 2.5
const GROWTH_SECONDS := 6.0
## The sentence of a new house stands over the fire, so the house stays in sight.
const GROWTH_TOP := 388.0
## What is tapped on the picture itself, in its screen pixels (the art at twice its size): the board
## opens "Quêtes", the book "Livre", the house the trophies.
const PLACES := {
	"board": Rect2(4, 326, 84, 84),
	"book": Rect2(276, 334, 66, 68),
	"house": Rect2(158, 288, 48, 56),
}
## A plate of the sides, and "Coffre".
const PLATE := Vector2(68, 60)
const EDGE := 8.0
const PLATES_TOP := 112.0
const PLATES_GAP := 6.0
## "Jouer": at the bottom, right of "Coffre".
const PLAY_HEIGHT := 74.0
## Where "Jouer" stands on the shortest screen, for the decor to keep clear of.
const PLAY_RECT := Rect2(84, 472, 268, PLAY_HEIGHT)
## The dark fade under the top line.
const FADE_HEIGHT := 132.0
## Height kept under "Jouer" for the next level.
const PLAY_DETAIL_ROOM := 28
## The visitor stands before the giant, between the board and the fire: its column, its feet under
## the top of the board at every height, and how long its thanks stay (#872, #982).
const VISITOR_X := 88.0
const VISITOR_DOWN := 62.0
const THANKS_SECONDS := 4.0
## Which house stages were already shown: kind of `StorySeen`.
const SEEN_KIND := "home_camp"
## The trophies already dropped, same store (#870).
const TROPHY_KIND := "home_trophy"

@onready var _play_button: Button = %PlayButton
@onready var _settings_button: Button = %SettingsButton
@onready var _settings: Control = %Settings
@onready var _close_button: Button = %CloseButton

var _play_detail := Label.new()
var _name := Label.new()
var _rank := Label.new()
var _xp := ProgressBar.new()
var _chips := {}  # currency -> CurrencyChip
var _quests_button := CampEntry.new()
var _team_button := CampEntry.new()
var _board_spot := Button.new()
var _book_spot := Button.new()
var _house_spot := Button.new()
var _house_badge := Badge.new()
var _shelf := GamePopup.new()
var _fade := TextureRect.new()
var _letter_button := CampEntry.new()
var _letter_badge := Badge.new()
var _quests_badge := Badge.new()
var _book_badge := Badge.new()
var _quests_status := ""
var _notice := PanelContainer.new()
var _notice_label := Label.new()
var _notice_timer := Timer.new()
var _stars := ""
var _quests_locked := true
var _rules: UnlockRules
var _profile_button := Button.new()
var _name_tap := Button.new()
var _motion_toggle := CheckButton.new()
var _veille_toggle := CheckButton.new()
var _skip_tutorial := Button.new()
var _game_card := SettingsCard.new()
var _account_header: Control
var _speed_row := FightSpeedRow.new()
var _id_row := PlayerIdRow.new()
var _account_card := SettingsCard.new()
var _more_card := SettingsCard.new()
var _save_label := Label.new()
var _version := Label.new()
## Where the progress is kept, in one line; set by the owner when there is an account.
var save_state: Callable = func() -> String: return tr("ui.account.unlinked")
var _credits_button := Button.new()
var _report_button := Button.new()
var _account_button := Button.new()
var _news_button := Button.new()
var _prologue_button := Button.new()
var _trial_button := Button.new()
var _book_button := CampEntry.new()
var _backdrop := HomeBackdrop.new()
var _trophies := CampTrophies.new()
var _trophy_card := GamePopup.new()
var _trophy_region := Label.new()
var _trophy_story := Label.new()
var _trophy_day := Label.new()
var _trophy_by := Label.new()
var _win_of := Callable()
var _goal := GoalPlate.new()
var _visitor := VisitorSpot.new()
var _visitor_popup := GamePopup.new()
var _visitor_hint := GamePopup.make_line(&"ParchmentLabel")
var _visitor_element := GamePopup.make_line(&"ParchmentLabel")
var _visitor_region := GamePopup.make_line(&"ParchmentLabel")
var _visitor_go: Button
var _visit := {}
var _thanks_timer := Timer.new()
var _petting := HomePetting.new(_backdrop)
## The night's sleep of the team (#955).
var _sleep := HomeSleep.new(_backdrop)
var _arrows := HomeReadyArrows.new(_backdrop, _petting)
var _chest := AfkChest.new()
var _season := ""
## Which house stages were already shown growing; `Main` gives the device's.
var seen := StorySeen.new()
var _camps: CampStages
var _rank_shown := 1
var _growth := PanelContainer.new()
var _growth_label := Label.new()
var _growth_timer := Timer.new()
var _winter: WinterDecor  # null outside Christmas


func _ready() -> void:
	_play_button.text = tr("ui.home.play")
	_play_button.add_theme_font_size_override(&"font_size", UiThemeBuilder.FONT_SIZE_TITLE)
	_build_play_detail()
	_settings_button.text = tr("ui.home.settings")
	_play_button.pressed.connect(func() -> void: play_requested.emit())
	_settings_button.pressed.connect(open_settings)
	_close_button.pressed.connect(close_settings)
	_quests_button.pressed.connect(_on_menu.bind(_quests_button, quests_requested))
	_camps = CampStages.load_from(DataLoader.new())
	_build_settings()
	_build_motion_toggle()
	_build_scene()
	_backdrop.set_reduce_motion(Motion.is_reduced())
	Motion.pulse(_play_button)
	_build_menu()
	_build_top_bar()
	_build_growth()
	_build_trophy_card()
	_build_visitor()
	# Over the visitor and the monsters: a popup is always the last thing drawn.
	for popup: Control in [_shelf, _trophy_card, _visitor_popup, _settings]:
		move_child(popup, -1)
	close_settings()
	resized.connect(_place_camp)
	visibility_changed.connect(_show_house)
	_place_camp()


## Call once, before `show_progress`.
## Coming back to the camp, the friends wave.
func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and is_visible_in_tree():
		_backdrop.wave()


func setup(rules: UnlockRules) -> void:
	_rules = rules


## What a player of this Storyteller Rank who finished `chapters_done` chapters can open.
func show_progress(rank: int, chapters_done: int) -> void:
	_quests_locked = not _rules.is_unlocked("quests", rank, chapters_done)
	_quests_status = lock_text(_rules, "quests", rank, chapters_done) if _quests_locked else ""
	_quests_button.tooltip_text = _quests_status
	# A locked entry shows how far the player is, a tap tells the whole condition.
	_quests_button.set_caption("%d/%d" % [rank, _rules.required_rank("quests")] if _quests_locked
			else tr("ui.home.quests"), UiIcons.texture("lock", 16) if _quests_locked else null)
	_notice.hide()
	if _quests_locked:
		_quests_badge.hide()


## The condition of a locked mode and how far the player is: "Rang de Conteur 3 : 2/3".
static func lock_text(rules: UnlockRules, mode: String, rank: int, chapters_done: int) -> String:
	var chapter := rules.required_chapter(mode)
	var needed := chapter if chapter > 0 else rules.required_rank(mode)
	var key := "ui.home.locked_chapter" if chapter > 0 else "ui.home.locked_rank"
	return "%s : %d/%d" % [TranslationServer.translate(key) % needed,
			chapters_done if chapter > 0 else rank, needed]


## The Storyteller's rank, XP toward the next one, and the balances of CURRENCIES.
func show_storyteller(rank: int, xp: int, xp_next: int, balances: Dictionary) -> void:
	_rank.text = tr("ui.home.rank") % rank
	_rank_shown = rank
	_show_house()
	_xp.max_value = maxi(xp_next, 1)
	_xp.value = xp
	for currency in CURRENCIES:
		_chips[currency].show_amount(currency, balances.get(currency, 0))


## The level "Play" leads to, and the stars won in its region.
func show_next_level(region: String, number: int, stars: int, max_stars: int) -> void:
	_stars = tr("ui.home.stars_short") % [stars, max_stars]
	_play_detail.text = tr("ui.home.play_detail") % [tr(Campaign.region_key(region, true)), number]


## The regions whose last Guardian is beaten; a new one drops on its stump, once.
func show_trophies(regions: Array, win_of := Callable()) -> void:
	_win_of = win_of
	_trophies.show_regions(regions)
	_house_spot.visible = not _trophies.get_regions().is_empty()
	_house_badge.visible = _trophies.get_regions().any(
			func(region: String) -> bool: return not seen.is_seen(TROPHY_KIND, region))


func get_trophies() -> CampTrophies:
	return _trophies


## The shelf of the trophies, from a tap on the house; a new one drops on it, once.
func open_shelf() -> void:
	_shelf.show()
	_drop_trophies()


## False when the shelf was not open.
func close_shelf() -> bool:
	var open := _shelf.visible
	_shelf.hide()
	return open


func get_shelf() -> GamePopup:
	return _shelf


func get_house_spot() -> Button:
	return _house_spot


func has_trophy_alert() -> bool:
	return _house_badge.visible


func get_board_spot() -> Button:
	return _board_spot


func get_book_spot() -> Button:
	return _book_spot


func open_trophy(region: String) -> void:
	_trophy_card.set_title(tr("trophy.%s.name" % region))
	_trophy_region.text = tr("region.%s.name" % region)
	_trophy_story.text = tr("trophy.%s.story" % region)
	_show_guardian_win(_win_of.call(region) if _win_of.is_valid() else {})
	_trophy_card.show()


## False when no card was open.
func close_trophy() -> bool:
	var open := _trophy_card.visible
	_trophy_card.hide()
	return open


func get_trophy_card() -> GamePopup:
	return _trophy_card


func _drop_trophies() -> void:
	_house_badge.hide()
	for region in _trophies.get_regions():
		if not seen.is_seen(TROPHY_KIND, region):
			seen.mark_seen(TROPHY_KIND, region)
			if not Motion.is_reduced():
				_trophies.drop(region)


## The goal of the moment (`NextGoal.of`), {} for none.
func show_goal(goal: Dictionary, title := "", line := "", picture: Texture2D = null) -> void:
	_goal.show_goal(goal, title, line, picture)


func get_goal_plate() -> GoalPlate:
	return _goal


## Who waits at the edge of the wood (`CampVisitor.visit`): {} for nobody, {"id", "region"} with its
## `element`, or {"thanks": id} once it was caught.
func show_visitor(visit: Dictionary, element := "") -> void:
	if visit.has("thanks"):
		_visit = {}
		_visitor_popup.hide()
		_visitor.show_thanks()
		_thanks_timer.start()
		return
	if visit.is_empty():
		# The thanks stay their time, whatever is refreshed meanwhile.
		if _thanks_timer.is_stopped():
			_visit = {}
			_visitor_popup.hide()
			_visitor.hide()
		return
	_thanks_timer.stop()
	_visit = visit
	_visitor.show_shape(visit["id"])
	_visitor_hint.text = tr("ui.visitor.hint.%s" % visit["id"])
	_visitor_element.text = tr("ui.visitor.element") % tr("element.%s.name" % element)
	_visitor_region.text = tr("ui.visitor.region") % tr(Campaign.region_key(visit["region"], true))
	_visitor_go.text = tr("ui.visitor.go.%s" % visit["region"])


func get_visitor() -> VisitorSpot:
	return _visitor


func get_visitor_letter() -> GamePopup:
	return _visitor_popup


## The lines of the letter: hint, element, region.
func get_visitor_lines() -> Array[Label]:
	return [_visitor_hint, _visitor_element, _visitor_region]


## False when no letter was open.
func close_visitor() -> bool:
	var open := _visitor_popup.visible
	_visitor_popup.hide()
	return open


func _build_visitor() -> void:
	add_child(_visitor)
	_visitor.pressed.connect(func() -> void:
		if not _visit.is_empty():
			_visitor_popup.show())
	_visitor_popup.use_parchment()
	_visitor_popup.set_title(tr("ui.visitor.title"))
	for line: Label in [_visitor_hint, _visitor_element, _visitor_region]:
		_visitor_popup.add_content(line)
	_visitor_go = _visitor_popup.add_button("", true)
	_visitor_go.pressed.connect(func() -> void:
		close_visitor()
		visitor_region_requested.emit(_visit["region"]))
	var close := _visitor_popup.add_button(tr("ui.visitor.close"))
	close.theme_type_variation = &"ParchmentButton"
	close.pressed.connect(close_visitor)
	_visitor_popup.hide()
	add_child(_visitor_popup)
	_thanks_timer.one_shot = true
	_thanks_timer.wait_time = THANKS_SECONDS
	_thanks_timer.timeout.connect(_visitor.hide)
	add_child(_thanks_timer)


## The date and the last blow of the card (#871), hidden for a win older than the record.
func _show_guardian_win(win: Dictionary) -> void:
	_trophy_day.visible = not win.is_empty()
	var by: String = win.get("by", "")
	var name_key := "monster.%s.name" % by
	_trophy_by.visible = by != "" and tr(name_key) != name_key
	if _trophy_day.visible:
		var parts: PackedStringArray = win["day"].split("-")
		var day := parts[2].to_int()
		_trophy_day.text = tr("ui.home.trophy_day") % [tr("ui.letter.first") if day == 1
				else str(day), tr("ui.letter.month.%d" % parts[1].to_int())]
	if _trophy_by.visible:
		_trophy_by.text = tr("ui.home.trophy_by") % tr(name_key)


func get_trophy_lines() -> Array[Label]:
	return [_trophy_day, _trophy_by]


func _build_trophy_card() -> void:
	_shelf.set_title(tr("ui.home.trophies"))
	_shelf.add_content(_trophies)
	_shelf.add_button(tr("ui.home.close")).pressed.connect(close_shelf)
	_shelf.hide()
	add_child(_shelf)
	_trophies.picked.connect(open_trophy)
	for line: Label in [_trophy_region, _trophy_story, _trophy_day, _trophy_by]:
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_trophy_card.add_content(line)
	_trophy_region.theme_type_variation = &"SmallLabel"
	_trophy_card.add_button(tr("ui.home.close")).pressed.connect(close_trophy)
	_trophy_card.hide()
	add_child(_trophy_card)


## The house of the Storyteller's stage. A stage reached since the last time grows out of the one
## before, with one sentence naming what is new; only the last of several shows.
func _show_house() -> void:
	if not is_node_ready() or _camps == null:
		return
	var at := _camps.index_of(_rank_shown)
	_backdrop.set_house(at)
	var stage := _camps.stage_of(_rank_shown)
	if at == 0 or not is_visible_in_tree() or seen.is_seen(SEEN_KIND, stage):
		return
	seen.mark_seen(SEEN_KIND, stage)
	_backdrop.grow_from(at - 1)
	_growth_label.text = tr("ui.camp.new.%s" % stage)
	_growth.show()
	_growth_timer.start()


## The sentence of a new house stage, "" while none shows.
func get_growth_text() -> String:
	return _growth_label.text if _growth.visible else ""


func _build_growth() -> void:
	_growth.theme_type_variation = &"Card"
	_growth.mouse_filter = MOUSE_FILTER_IGNORE
	_growth.set_anchors_preset(PRESET_TOP_WIDE)
	_growth.offset_left = 24.0
	_growth.offset_right = -24.0
	_growth_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_growth_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_growth.add_child(_growth_label)
	_growth.hide()
	add_child(_growth)
	_growth_timer.one_shot = true
	_growth_timer.wait_time = GROWTH_SECONDS
	_growth_timer.timeout.connect(_growth.hide)
	add_child(_growth_timer)


## "Jouer" alone in the title font; where it leads under it, in the body font.
func _build_play_detail() -> void:
	var box := _play_button.get_theme_stylebox(&"normal")
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled"]:
		var raised: StyleBox = _play_button.get_theme_stylebox(state).duplicate()
		raised.content_margin_bottom = PLAY_DETAIL_ROOM
		raised.content_margin_top = 0
		_play_button.add_theme_stylebox_override(state, raised)
	_play_detail.theme_type_variation = &"SmallLabel"
	_play_detail.add_theme_color_override(&"font_color", UiPalette.PRIMARY_TEXT)
	_play_detail.add_theme_constant_override(&"outline_size", 0)
	_play_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_play_detail.mouse_filter = MOUSE_FILTER_IGNORE
	_play_detail.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	_play_detail.offset_left = box.get_margin(SIDE_LEFT)
	_play_detail.offset_right = -box.get_margin(SIDE_RIGHT)
	_play_detail.offset_top = -PLAY_DETAIL_ROOM - 4
	_play_detail.offset_bottom = -10
	_play_button.add_child(_play_detail)


## The line under "Jouer".
func get_play_detail() -> String:
	return _play_detail.text


## A "!" on the book of the camp: "Ce que je sais" has something new (#880).
func set_book_news(shown: bool) -> void:
	_book_badge.visible = shown


func get_book_badge() -> Badge:
	return _book_badge


## A badge on the quests button: quests are waiting to be claimed, `count` of them ("!" when 0).
func set_quests_alert(shown: bool, count := 0) -> void:
	if count > 0:
		_quests_badge.show_count(count)
	else:
		_quests_badge.show_alert()
	_quests_badge.visible = shown and not _quests_locked


## The red badge of the "Nouveautés" letter: notes not read yet.
func set_letter_alert(shown: bool) -> void:
	_letter_badge.visible = shown


func has_letter_alert() -> bool:
	return _letter_badge.visible


func get_letter_button() -> CampEntry:
	return _letter_button


func get_team_button() -> CampEntry:
	return _team_button


func get_quests_button() -> CampEntry:
	return _quests_button


func has_quests_alert() -> bool:
	return _quests_badge.visible


func get_quests_status() -> String:
	return _quests_status


func get_quests_name_text() -> String:
	return _quests_button.get_caption()


## The message shown over a locked entry, "" when none is.
func get_notice_text() -> String:
	return _notice_label.text if _notice.visible else ""


func get_rank_text() -> String:
	return _rank.text


func get_xp_bar() -> ProgressBar:
	return _xp


func get_chip(currency: String) -> CurrencyChip:
	return _chips.get(currency)


func get_stars_text() -> String:
	return _stars


func get_name_text() -> String:
	return _name.text


## The saved team, fighting behind the screen.
func show_team(monster_ids: PackedStringArray) -> void:
	_backdrop.set_team(monster_ids)


## The theme of the running season ("" for none, `Season.active`).
## {hearts, lineage} of each team monster (#862).
func show_bonds(bonds: Array) -> void:
	_backdrop.set_bonds(bonds)


func set_season(id: String) -> void:
	if id == _season:
		return
	_season = id
	if _winter:
		_winter.remove()
		_winter = null
	if id == "christmas":
		_winter = WinterDecor.new()
		_winter.put(self, _backdrop, _chest, _play_button)
		_winter.set_still(Motion.is_reduced())


func get_winter() -> WinterDecor:
	return _winter


## The AFK gains waiting (`Expeditions.pending`).
func show_afk(gains: Dictionary) -> void:
	_chest.show_gains(gains)
	_backdrop.chest_full = _chest.is_claimable()


## The team monsters that can level up (team order, lowest first), [] for no arrow.
func show_ready(indices: Array[int]) -> void:
	_arrows.show_ready(indices)


func get_ready_arrows() -> HomeReadyArrows:
	return _arrows


func get_petting() -> HomePetting:
	return _petting


func get_sleep() -> HomeSleep:
	return _sleep


func get_backdrop() -> HomeBackdrop:
	return _backdrop


func get_chest() -> AfkChest:
	return _chest


## The player's name in the top bar.
func show_player_name(pseudo: String) -> void:
	_name.text = pseudo
	_name.add_to_group(ReportCapture.PRIVATE_GROUP)


func show_avatar(index: int) -> void:
	Avatars.show_on(_profile_button, index)


func get_veille_toggle() -> CheckButton:
	return _veille_toggle


func get_motion_toggle() -> CheckButton:
	return _motion_toggle


func get_book_button() -> CampEntry:
	return _book_button


func get_profile_button() -> Button:
	return _profile_button


## The flat button over the player's name in the top bar.
func get_name_tap() -> Button:
	return _name_tap


## Shows "Passer le tutoriel" while a tutorial is still running.
func set_tutorial_skippable(shown: bool) -> void:
	_skip_tutorial.visible = shown


func get_skip_tutorial_button() -> Button:
	return _skip_tutorial


func is_settings_open() -> bool:
	return _settings.visible


func open_settings() -> void:
	if not _settings.visible:
		settings_opening.emit()
	_settings.show()


## Problem reports need a server: hidden without one.
func set_report_shown(shown: bool) -> void:
	_report_button.visible = shown


func get_report_button() -> Button:
	return _report_button


## The account needs a server: hidden without one.
func set_account_shown(shown: bool) -> void:
	_account_button.visible = shown


func get_account_button() -> Button:
	return _account_button


func close_settings() -> void:
	_settings.hide()


func get_play_button() -> Button:
	return _play_button


func get_settings_button() -> Button:
	return _settings_button


func get_close_button() -> Button:
	return _close_button


## The avatar, name and rank over the XP bar and "Réglages", the line of currencies below, on a dark
## fade of the picture; the goal plate between the side plates.
func _build_top_bar() -> void:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.05, 0.04, 0.08, 0.85))
	gradient.set_color(1, Color(0.05, 0.04, 0.08, 0.0))
	var shade := GradientTexture2D.new()
	shade.gradient = gradient
	shade.fill_to = Vector2(0, 1)
	_fade.texture = shade
	_fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_fade.mouse_filter = MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(PRESET_TOP_WIDE)
	_fade.offset_bottom = FADE_HEIGHT
	add_child(_fade)
	var box := VBoxContainer.new()
	box.set_anchors_preset(PRESET_TOP_WIDE)
	box.offset_left = EDGE
	box.offset_top = EDGE
	box.offset_right = -EDGE
	box.add_theme_constant_override("separation", 4)
	box.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	box.add_child(head)
	_profile_button.theme_type_variation = &"RoundButton"
	_profile_button.custom_minimum_size = Vector2(MIN_TOUCH, MIN_TOUCH)
	_profile_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_profile_button.expand_icon = true
	_profile_button.tooltip_text = tr("ui.profile.title")
	_profile_button.pressed.connect(func() -> void: profile_requested.emit())
	head.add_child(_profile_button)
	var who := VBoxContainer.new()
	who.size_flags_horizontal = SIZE_EXPAND_FILL
	who.alignment = BoxContainer.ALIGNMENT_CENTER
	who.mouse_filter = MOUSE_FILTER_IGNORE
	head.add_child(who)
	var line := HBoxContainer.new()
	who.add_child(line)
	_name.text = tr("speaker.storyteller.name")
	_name.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	_name.theme_type_variation = &"SectionLabel"
	_name.size_flags_horizontal = SIZE_EXPAND_FILL
	_name.clip_text = true
	line.add_child(_name)
	# The name is the way into the profile (E10-65): a flat button over it.
	_name_tap.flat = true
	_name_tap.focus_mode = FOCUS_NONE
	_name_tap.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	# Taller than the text line: a touch target is at least MIN_TOUCH high (#522).
	_name.resized.connect(func() -> void:
		var grow := maxf(0.0, MIN_TOUCH - _name.size.y)
		# Half above, but never past the top of this screen (under a notch); the rest below.
		var room := maxf(0.0, _name.get_global_rect().position.y - get_global_rect().position.y)
		_name_tap.offset_top = -minf(grow / 2.0, room)
		_name_tap.offset_bottom = grow + _name_tap.offset_top)
	_name_tap.tooltip_text = tr("ui.profile.title")
	_name_tap.pressed.connect(func() -> void: profile_requested.emit())
	_name.add_child(_name_tap)
	line.add_child(_rank)
	_xp.show_percentage = false
	_xp.custom_minimum_size = Vector2(0, 8)
	_xp.theme_type_variation = &"EnergyBar"
	who.add_child(_xp)
	_settings_button.get_parent().remove_child(_settings_button)
	_settings_button.text = ""
	_settings_button.theme_type_variation = &"CampButton"
	_settings_button.custom_minimum_size = ROUND_SIZE
	_settings_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_settings_button.icon = UiIcons.texture("menu_settings", 24)
	_settings_button.tooltip_text = tr("ui.home.settings")
	head.add_child(_settings_button)
	_settings_button.owner = self
	_settings_button.unique_name_in_owner = true
	show_avatar(0)
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 4)
	box.add_child(chips)
	for currency in CURRENCIES:
		var chip := CurrencyChip.new()
		chip.add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
		chip.custom_minimum_size = Vector2(0, 48)
		chip.size_flags_horizontal = SIZE_EXPAND_FILL
		chips.add_child(chip)
		_chips[currency] = chip
		# An invisible button over the chip: a tap tells what the currency is for and where to get it.
		var info := Button.new()
		info.flat = true
		info.focus_mode = FOCUS_NONE
		info.pressed.connect(func() -> void:
			var tooltip := InfoTooltip.show_term(info, currency)
			tooltip.add_action(tr("ui.home.earn"), earn_requested.emit.bind(currency))
			tooltip.add_action(tr("ui.home.book"),
					book_chapter_requested.emit.bind("currencies")))
		chip.add_child(info)
		# The pill's margins would leave the tap 40 px high: it takes the whole pill (#523).
		chip.sort_children.connect(func() -> void: chip.fit_child_in_rect(info, Rect2(Vector2.ZERO, chip.size)))
		chip.set_meta(&"info", info)
	_goal.pressed.connect(func() -> void: goal_requested.emit(_goal.get_goal()))
	add_child(_goal)


## The plates, the tap areas of the picture and the notice of a locked entry.
func _build_menu() -> void:
	var entries := {"mode_quests": _quests_button, "nav_grimoire": _book_button,
			"nav_team": _team_button, "mine_chest": _chest, "menu_letter": _letter_button}
	for icon_name: String in entries:
		var entry: CampEntry = entries[icon_name]
		entry.set_picture(UiIcons.texture(icon_name, 16))
		add_child(entry)
	_quests_button.set_caption(tr("ui.home.quests"))
	_book_button.set_caption(tr("ui.home.book"))
	_book_button.tooltip_text = tr("ui.book.title")
	_book_button.pressed.connect(func() -> void: book_requested.emit())
	_team_button.set_caption(tr("ui.home.team"))
	_team_button.pressed.connect(func() -> void: team_requested.emit())
	_chest.set_caption(tr("ui.home.chest"))
	_chest.pressed.connect(func() -> void: collect_requested.emit())
	_letter_button.set_caption(tr("ui.home.mail"))
	_letter_button.tooltip_text = tr("ui.home.letter")
	_letter_button.pressed.connect(func() -> void: letter_requested.emit())
	_board_spot.pressed.connect(_on_menu.bind(_quests_button, quests_requested))
	_book_spot.pressed.connect(func() -> void: book_requested.emit())
	_house_spot.pressed.connect(open_shelf)
	_house_spot.tooltip_text = tr("ui.home.trophies")
	_house_spot.hide()
	for spot: Button in [_board_spot, _book_spot, _house_spot]:
		spot.flat = true
		spot.focus_mode = FOCUS_NONE
		for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			spot.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		add_child(spot)
	_house_badge.show_dot()
	_house_badge.hide()
	_house_badge.set_anchors_preset(PRESET_CENTER_TOP)
	_house_spot.add_child(_house_badge)
	_letter_badge.show_dot()
	_letter_badge.hide()
	_letter_button.pin_badge(_letter_badge)
	_quests_badge.show_alert()
	_quests_badge.hide()
	_quests_button.pin_badge(_quests_badge)
	_book_badge.show_alert()
	_book_badge.hide()
	_book_button.pin_badge(_book_badge)
	_notice.theme_type_variation = &"Card"
	_notice.mouse_filter = MOUSE_FILTER_IGNORE
	_notice.add_child(_notice_label)
	_notice.hide()
	add_child(_notice)
	_notice_timer.one_shot = true
	_notice_timer.wait_time = NOTICE_SECONDS
	_notice_timer.timeout.connect(_notice.hide)
	add_child(_notice_timer)
	# Over the entries: it only takes the taps on the monsters.
	move_child(_petting, -1)
	add_child(_sleep)
	_petting.petted.connect(_sleep.wake)
	# Over the petting: a tap on an arrow is not a caress.
	add_child(_arrows)
	_arrows.avoid = _arrow_obstacles
	_arrows.tapped.connect(func() -> void: team_level_requested.emit())
	_chest.item_rect_changed.connect(_aim_coins)


## The global rects an arrow never covers: "Jouer", the plates, the goal and the visitor.
func _arrow_obstacles() -> Array[Rect2]:
	var rects: Array[Rect2] = [_play_button.get_global_rect()]
	for entry: CampEntry in [_quests_button, _book_button, _team_button, _chest, _letter_button]:
		if entry.visible:
			rects.append(entry.get_global_rect())
	if _goal.visible:
		rects.append(_goal.get_global_rect())
	if _visitor.visible:
		rects.append(_visitor.get_global_rect())
	return rects


## A locked entry tells its condition beside it; an open one asks for its screen.
func _on_menu(_button: Button, requested: Signal) -> void:
	if not _quests_locked:
		requested.emit()
		return
	_notice_label.text = _quests_status
	_notice.show()
	_notice.reset_size()
	if _rules.required_chapter("quests") <= 0:
		rank_requested.emit(_rules.required_rank("quests"))
	_notice.global_position = Vector2(global_position.x + EDGE + PLATE.x + PLATES_GAP,
			_quests_button.global_position.y)
	_notice_timer.start()


## The camp goes under everything.
func _build_scene() -> void:
	_backdrop.set_anchors_preset(PRESET_FULL_RECT)
	add_child(_backdrop)
	move_child(_backdrop, 0)
	add_child(_petting)
	_backdrop.coin_landed.connect(_chest.bounce)


## The plates hold to the edges of the screen; what is on the picture follows it.
func _place_camp() -> void:
	var origin := HomeBackdrop.offset_for(size.y, size.x)
	var spots := {"board": _board_spot, "book": _book_spot, "house": _house_spot}
	for place: String in spots:
		spots[place].position = PLACES[place].position + origin
		spots[place].size = PLACES[place].size
	var right := size.x - EDGE - PLATE.x
	var lower := PLATES_TOP + PLATE.y + PLATES_GAP
	_quests_button.put(Vector2(EDGE, PLATES_TOP))
	_book_button.put(Vector2(EDGE, lower))
	_team_button.put(Vector2(right, PLATES_TOP))
	_letter_button.put(Vector2(right, lower))
	_goal.position = Vector2(EDGE + PLATE.x + PLATES_GAP, PLATES_TOP)
	_goal.size = Vector2(right - PLATES_GAP - _goal.position.x, GoalPlate.HEIGHT)
	_visitor.position = Vector2(VISITOR_X + origin.x,
			_board_spot.position.y + VISITOR_DOWN - VisitorSpot.FEET)
	var bottom := size.y - EDGE
	_chest.put(Vector2(EDGE, bottom - PLATE.y))
	_play_button.set_anchors_preset(PRESET_TOP_LEFT)
	var play_left := EDGE + PLATE.x + EDGE
	_play_button.position = Vector2(play_left, bottom - PLAY_HEIGHT)
	_play_button.size = Vector2(size.x - EDGE - play_left, PLAY_HEIGHT)
	_growth.offset_top = GROWTH_TOP + origin.y
	_growth.offset_bottom = _growth.offset_top
	_aim_coins()


func _aim_coins() -> void:
	_backdrop.chest_point = _chest.position + Vector2(_chest.size.x / 2.0, 8.0)


## The "reduce motion" switch, under the audio ones.
func _build_motion_toggle() -> void:
	_motion_toggle.text = tr("ui.settings.reduce_motion")
	_motion_toggle.button_pressed = Motion.is_reduced()
	SettingsCard.dress_switch(_motion_toggle)
	_motion_toggle.toggled.connect(func(on: bool) -> void:
		Motion.set_reduced(on, get_tree())
		_backdrop.set_reduce_motion(on)
		if _winter:
			_winter.set_still(on))
	_game_card.add_row(_speed_row)
	_veille_toggle.text = tr("ui.settings.veille")
	_veille_toggle.button_pressed = VeilleScreen.is_automatic()
	SettingsCard.dress_switch(_veille_toggle)
	_veille_toggle.toggled.connect(VeilleScreen.set_automatic)
	_game_card.add_row(_veille_toggle)
	_game_card.add_row(_motion_toggle)
	_skip_tutorial.text = tr("ui.settings.skip_tutorial")
	_skip_tutorial.custom_minimum_size = Vector2(0, 48)
	_skip_tutorial.pressed.connect(func() -> void: tutorial_skip_requested.emit())
	_skip_tutorial.hide()
	_more_card.add_row(_skip_tutorial)


## A section of the settings given by `main.gd` (the reminders), above the account one.
func add_settings_section(section: Control) -> void:
	var body := _account_header.get_parent()
	body.add_child(section)
	body.move_child(section, _account_header.get_index())


## The settings sheet (#775): the gramophone banner, then the cards Son, Jeu and Compte, and at
## the bottom the news, the prologue, the credits and the version.
func _build_settings() -> void:
	var sheet: ColorRect = %Settings
	sheet.color = ScreenBanner.BACKGROUND
	var banner := ScreenBanner.new(BANNER)
	sheet.add_child(banner)
	sheet.move_child(banner, 0)
	var panel: PanelContainer = _close_button.get_parent().get_parent()
	panel.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, int(ScreenTemplate.MARGIN))
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var box: Container = _close_button.get_parent()
	box.add_theme_constant_override("separation", 8)
	var heading := Label.new()
	heading.theme_type_variation = &"TitleLabel"
	heading.text = tr("ui.home.settings")
	ScreenTemplate.add_header(box, heading, _close_button)
	# The first title sits under the gramophone.
	var gap := Control.new()
	gap.custom_minimum_size.y = BANNER_GAP
	gap.mouse_filter = MOUSE_FILTER_IGNORE
	box.add_child(gap)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	ScrollFade.attach(scroll)
	box.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	scroll.add_child(body)
	body.add_child(SettingsCard.title(tr("ui.settings.section_sound")))
	%AudioToggles.reparent(body, false)
	body.add_child(SettingsCard.title(tr("ui.settings.section_game")))
	body.add_child(_game_card)
	_account_header = SettingsCard.title(tr("ui.settings.section_account"))
	body.add_child(_account_header)
	body.add_child(_account_card)
	body.add_child(_more_card)
	_save_label.theme_type_variation = &"SmallLabel"
	_save_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_save_label.custom_minimum_size.y = SettingsCard.ROW_HEIGHT
	_save_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_account_card.add_row(_save_label)
	_account_card.add_row(_id_row)
	_account_button.text = tr("ui.account.title")
	_account_button.custom_minimum_size = Vector2(0, 48)
	_account_button.hide()
	_account_button.pressed.connect(func() -> void:
		close_settings()
		account_requested.emit())
	_account_card.add_row(_account_button)
	_settings.visibility_changed.connect(func() -> void:
		if _settings.visible:
			_speed_row.refresh()
			_save_label.text = save_state.call()
			_id_row.refresh())
	for entry: Array in [[_trial_button, "ui.settings.trial", trial_requested], [_news_button, "ui.home.letter", letter_requested],
			[_prologue_button, "ui.settings.prologue", prologue_requested]]:
		var button: Button = entry[0]
		button.text = tr(entry[1])
		button.custom_minimum_size = Vector2(0, 48)
		var wanted: Signal = entry[2]
		button.pressed.connect(func() -> void:
			close_settings()
			wanted.emit())
		_more_card.add_row(button)
	_credits_button.text = tr("ui.settings.credits")
	_credits_button.custom_minimum_size = Vector2(0, 48)
	_credits_button.pressed.connect(func() -> void:
		InfoTooltip.show_text(_credits_button, tr("ui.settings.credits"), tr("ui.settings.credits_text")))
	_more_card.add_row(_credits_button)
	_report_button.text = tr("ui.report.button")
	_report_button.custom_minimum_size = Vector2(0, 48)
	_report_button.hide()
	_report_button.pressed.connect(func() -> void: report_requested.emit())
	_more_card.add_row(_report_button)
	_version.theme_type_variation = &"SmallLabel"
	_version.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_version.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(_version)


## The version, build number and day at the bottom of the settings, from `build_info.json`; a build
## without one never looks for updates and says so. "" for an unknown day.
func set_build_info(build: Dictionary, date: String) -> void:
	var parts := PackedStringArray()
	if build.is_empty():
		parts.append(tr("ui.settings.version_local"))
	else:
		parts.append(tr("ui.settings.version") % [build.get("version", ""), build.get("code", 0)])
	if date != "":
		parts.append(date)
	if build.is_empty():
		parts.append(tr("ui.settings.no_update"))
	_version.text = " · ".join(parts)


func get_version_text() -> String:
	return _version.text


func get_save_text() -> String:
	return _save_label.text


func get_news_button() -> Button:
	return _news_button


func get_trial_button() -> Button:
	return _trial_button


func get_prologue_button() -> Button:
	return _prologue_button


func get_credits_button() -> Button:
	return _credits_button


func get_speed_row() -> FightSpeedRow:
	return _speed_row


func get_id_row() -> PlayerIdRow:
	return _id_row
