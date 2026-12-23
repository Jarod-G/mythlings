class_name HomeScreen
extends Control
## Home (E7-2, E10-3, layout #699): the idle battle of the team, under a top bar (avatar that opens
## the profile, name, Storyteller Rank and XP, currencies, a tap defines each), "Quêtes", "Livre" and
## "Équipe" on the left, "Nouveautés" and "Réglages" on the right, and at the bottom the AFK chest
## (E10-13) beside the big "Jouer" button naming the next campaign level and the stars of its region.
## The modes are in the navigation bar. Display only: what is unlocked comes from `UnlockRules`.

signal play_requested
## The player tapped the open daily quests button.
signal quests_requested
## "Équipe": the main team, edited in the placement screen (E16-11).
signal team_requested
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
## "Passer le tutoriel" in the settings, for players who know the game (E12-10).
signal tutorial_skip_requested
## The player tapped the AFK chest.
signal collect_requested

## The smallest touch target, in px.
const MIN_TOUCH := 48.0
const BANNER := "res://assets/sprites/ambiance/tune.png"
## The room left under the header of the settings for their picture.
const BANNER_GAP := 122.0
## The currencies of the top bar, each with its glossary term.
const CURRENCIES: Array[String] = ["gold", "scales", "mist_shards"]
## Where each top-bar currency is earned: the campaign, the daily quests, the Événements tab.
const EARN_PLACES := {"gold": "campaign", "scales": "quests", "mist_shards": "events"}
## Dims the scene behind the title and under the Play button.
const BAND_COLOR := Color(0, 0, 0, 0.45)
const TOP_BAND := 112.0
const BOTTOM_BAND := 104.0
const ROUND_SIZE := Vector2(52, 52)
## The text buttons on the left.
const MENU_BUTTON := Vector2(112, 48)
const MENU_MARGIN := 8.0
const NOTICE_SECONDS := 2.5
const CHEST_RECT := Rect2(8, -100, 64, 72)  # from the bottom left corner
const PLAY_HEIGHT := 72.0
## Height kept under "Jouer" for the next level.
const PLAY_DETAIL_ROOM := 32

@onready var _play_button: Button = %PlayButton
@onready var _settings_button: Button = %SettingsButton
@onready var _settings: Control = %Settings
@onready var _close_button: Button = %CloseButton

var _play_detail := Label.new()
var _name := Label.new()
var _rank := Label.new()
var _xp := ProgressBar.new()
var _chips := {}  # currency -> CurrencyChip
var _quests_button := Button.new()
var _team_button := Button.new()
var _letter_button := Button.new()
var _letter_badge := Badge.new()
var _quests_badge := Badge.new()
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
var _account_button := Button.new()
var _news_button := Button.new()
var _prologue_button := Button.new()
var _book_button := Button.new()
var _backdrop := HomeBackdrop.new()
var _petting := HomePetting.new(_backdrop)
var _chest := AfkChest.new()
var _season := ""
var _winter: WinterDecor  # null outside Christmas


func _ready() -> void:
	_play_button.text = tr("ui.home.play")
	_build_play_detail()
	_settings_button.text = tr("ui.home.settings")
	_play_button.pressed.connect(func() -> void: play_requested.emit())
	_settings_button.pressed.connect(open_settings)
	_close_button.pressed.connect(close_settings)
	_quests_button.pressed.connect(_on_menu.bind(_quests_button, quests_requested))
	_build_settings()
	_build_motion_toggle()
	_build_scene()
	_backdrop.set_reduce_motion(Motion.is_reduced())
	Motion.pulse(_play_button)
	_build_top_bar()
	_build_menu()
	move_child(_settings, -1)
	close_settings()


## Call once, before `show_progress`.
func setup(rules: UnlockRules) -> void:
	_rules = rules


## What a player of this Storyteller Rank who finished `chapters_done` chapters can open.
func show_progress(rank: int, chapters_done: int) -> void:
	_quests_locked = not _rules.is_unlocked("quests", rank, chapters_done)
	_quests_status = lock_text(_rules, "quests", rank, chapters_done) if _quests_locked else ""
	_quests_button.tooltip_text = _quests_status
	_quests_button.icon = UiIcons.texture("lock" if _quests_locked else "mode_quests", 24)
	# A locked entry shows how far the player is, a tap tells the whole condition.
	_quests_button.text = "%d/%d" % [rank, _rules.required_rank("quests")] if _quests_locked \
			else tr("ui.home.quests")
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
	_xp.max_value = maxi(xp_next, 1)
	_xp.value = xp
	for currency in CURRENCIES:
		_chips[currency].show_amount(currency, balances.get(currency, 0))


## The level "Play" leads to, and the stars won in its region.
func show_next_level(region: String, number: int, stars: int, max_stars: int) -> void:
	_backdrop.set_place(region)
	_stars = tr("ui.home.stars_short") % [stars, max_stars]
	_play_detail.text = _next_level_line(region, number)


## "Niv. n · region · stars", with the short region name when the full one would be cut.
func _next_level_line(region: String, number: int) -> String:
	var line := "%s · %s" % [tr("ui.home.next_level") % [number, tr(Campaign.region_key(region, true))],
			_stars]
	var box := _play_button.get_theme_stylebox(&"normal")
	var room := _play_button.size.x - box.get_margin(SIDE_LEFT) - box.get_margin(SIDE_RIGHT)
	var width := _play_detail.get_theme_font(&"font").get_string_size(line,
			HORIZONTAL_ALIGNMENT_LEFT, -1, _play_detail.get_theme_font_size(&"font_size")).x
	return line if width <= room else "%s · %s" % [
			tr("ui.home.next_level") % [number, tr(Campaign.region_key(region, true, true))], _stars]


## "Jouer" alone in the title font; where it leads under it, in the body font.
func _build_play_detail() -> void:
	var box := _play_button.get_theme_stylebox(&"normal")
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled"]:
		var raised: StyleBox = _play_button.get_theme_stylebox(state).duplicate()
		raised.content_margin_bottom = PLAY_DETAIL_ROOM
		_play_button.add_theme_stylebox_override(state, raised)
	_play_detail.theme_type_variation = &"SmallLabel"
	_play_detail.add_theme_color_override(&"font_color", UiPalette.PRIMARY_TEXT)
	_play_detail.add_theme_constant_override(&"outline_size", 0)
	_play_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_play_detail.mouse_filter = MOUSE_FILTER_IGNORE
	_play_detail.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	_play_detail.offset_left = box.get_margin(SIDE_LEFT)
	_play_detail.offset_right = -box.get_margin(SIDE_RIGHT)
	_play_detail.offset_top = -PLAY_DETAIL_ROOM - 2
	_play_detail.offset_bottom = -12
	_play_button.add_child(_play_detail)


## The line under "Jouer".
func get_play_detail() -> String:
	return _play_detail.text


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


func get_letter_button() -> Button:
	return _letter_button


func get_team_button() -> Button:
	return _team_button


func get_quests_button() -> Button:
	return _quests_button


func has_quests_alert() -> bool:
	return _quests_badge.visible


func get_quests_status() -> String:
	return _quests_status


func get_quests_name_text() -> String:
	return _quests_button.text


## The message shown beside the left side menu, "" when none is.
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
	if _winter:
		_winter.dress(_backdrop)


## The gear and look of the Storyteller behind the team.
func show_conteur(equipped: Dictionary, look: String) -> void:
	_backdrop.get_conteur().dress(equipped, look)


## The theme of the running season ("" for none, `Season.active`).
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
		_winter.dress(_backdrop)
		_winter.set_still(Motion.is_reduced())


func get_winter() -> WinterDecor:
	return _winter


## The AFK gains waiting (`Expeditions.pending`).
func show_afk(gains: Dictionary) -> void:
	_chest.show_gains(gains)


func get_petting() -> HomePetting:
	return _petting


func get_backdrop() -> HomeBackdrop:
	return _backdrop


func get_chest() -> AfkChest:
	return _chest


## The player's name in the top bar.
func show_player_name(pseudo: String) -> void:
	_name.text = pseudo


func show_avatar(index: int) -> void:
	Avatars.show_on(_profile_button, index)


func get_veille_toggle() -> CheckButton:
	return _veille_toggle


func get_motion_toggle() -> CheckButton:
	return _motion_toggle


func get_book_button() -> Button:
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
	_settings.show()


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


## The avatar, then name and rank over the XP bar; the currency chips below.
func _build_top_bar() -> void:
	var box := VBoxContainer.new()
	box.set_anchors_preset(PRESET_TOP_WIDE)
	box.offset_left = 16.0
	box.offset_top = 8.0
	box.offset_right = -16.0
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
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 8)
	box.add_child(chips)
	for currency in CURRENCIES:
		var chip := CurrencyChip.new()
		chip.set_named(true)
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


## Under the top bar: text buttons on the left (quests, book, team), two small icon buttons on the
## right (letter, settings).
func _build_menu() -> void:
	var menu := _side_menu(false)
	var right_menu := _side_menu(true)
	_text_entry(menu, _quests_button, "", "")
	_text_entry(menu, _book_button, tr("ui.home.book"), "menu_help")
	_book_button.tooltip_text = tr("ui.book.title")
	_book_button.pressed.connect(func() -> void: book_requested.emit())
	_text_entry(menu, _team_button, tr("ui.home.team"), "nav_team")
	_team_button.pressed.connect(func() -> void: team_requested.emit())
	show_avatar(0)
	_icon_entry(right_menu, _letter_button, "ui.home.letter", "menu_letter")
	_letter_button.pressed.connect(func() -> void: letter_requested.emit())
	_letter_badge.show_dot()
	_letter_badge.hide()
	_letter_badge.set_anchors_preset(PRESET_TOP_RIGHT)
	_letter_badge.offset_left = -12.0
	_letter_button.add_child(_letter_badge)
	_settings_button.get_parent().remove_child(_settings_button)
	_settings_button.text = ""
	_icon_entry(right_menu, _settings_button, "ui.home.settings", "menu_settings")
	_settings_button.owner = self
	_settings_button.unique_name_in_owner = true
	_quests_badge.show_alert()
	_quests_badge.hide()
	_quests_badge.set_anchors_preset(PRESET_TOP_RIGHT)
	_quests_badge.offset_left = -20.0
	_quests_badge.offset_top = -4.0
	_quests_button.add_child(_quests_badge)
	_notice.theme_type_variation = &"Card"
	_notice.mouse_filter = MOUSE_FILTER_IGNORE
	_notice.add_child(_notice_label)
	_notice.hide()
	add_child(_notice)
	_notice_timer.one_shot = true
	_notice_timer.wait_time = NOTICE_SECONDS
	_notice_timer.timeout.connect(_notice.hide)
	add_child(_notice_timer)


## An empty column of buttons under the top bar, on one edge of the screen.
func _side_menu(right: bool) -> VBoxContainer:
	var menu := VBoxContainer.new()
	menu.set_anchors_preset(PRESET_TOP_RIGHT if right else PRESET_TOP_LEFT)
	var width := ROUND_SIZE.x if right else MENU_BUTTON.x
	menu.offset_left = -width - MENU_MARGIN if right else MENU_MARGIN
	menu.offset_right = menu.offset_left + width
	menu.offset_top = TOP_BAND + 6.0
	menu.add_theme_constant_override("separation", 8)
	menu.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(menu)
	return menu


func _text_entry(menu: VBoxContainer, button: Button, text: String, icon: String) -> void:
	button.text = text
	button.custom_minimum_size = MENU_BUTTON
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	if icon != "":
		button.icon = UiIcons.texture(icon, 24)
	menu.add_child(button)


func _icon_entry(menu: VBoxContainer, button: Button, name_key: String, icon: String) -> void:
	button.theme_type_variation = &"RoundButton"
	button.custom_minimum_size = ROUND_SIZE
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.icon = UiIcons.texture(icon, 24)
	button.tooltip_text = tr(name_key)
	menu.add_child(button)


## A locked entry tells its condition beside it; an open one asks for its screen.
func _on_menu(button: Button, requested: Signal) -> void:
	if not _quests_locked:
		requested.emit()
		return
	_notice_label.text = _quests_status
	_notice.show()
	_notice.reset_size()
	_notice.global_position = button.global_position + Vector2(button.size.x + 16.0, 8.0)
	_notice_timer.start()


## The backdrop and its dimmed bands go under everything; the chest under the settings.
func _build_scene() -> void:
	_backdrop.set_anchors_preset(PRESET_FULL_RECT)
	add_child(_backdrop)
	move_child(_backdrop, 0)
	add_child(_petting)
	move_child(_petting, 1)
	for top: bool in [true, false]:
		var band := ColorRect.new()
		band.color = BAND_COLOR
		band.mouse_filter = MOUSE_FILTER_IGNORE
		band.set_anchors_preset(PRESET_TOP_WIDE if top else PRESET_BOTTOM_WIDE)
		if top:
			band.offset_bottom = TOP_BAND
		else:
			band.offset_top = -BOTTOM_BAND
		add_child(band)
		move_child(band, 1)
	_chest.set_anchors_preset(PRESET_BOTTOM_LEFT)
	_chest.offset_left = CHEST_RECT.position.x
	_chest.offset_top = CHEST_RECT.position.y
	_chest.offset_right = CHEST_RECT.end.x
	_chest.offset_bottom = CHEST_RECT.end.y
	_chest.pressed.connect(func() -> void: collect_requested.emit())
	add_child(_chest)
	move_child(_chest, %Settings.get_index())
	_backdrop.coin_landed.connect(_chest.bounce)
	var chest_name := Label.new()
	chest_name.text = tr("ui.home.chest")
	chest_name.theme_type_variation = &"SmallLabel"
	chest_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	chest_name.mouse_filter = MOUSE_FILTER_IGNORE
	chest_name.set_anchors_preset(PRESET_BOTTOM_LEFT)
	chest_name.offset_left = CHEST_RECT.position.x
	chest_name.offset_right = CHEST_RECT.end.x
	chest_name.offset_top = CHEST_RECT.end.y
	chest_name.offset_bottom = CHEST_RECT.end.y + 20.0
	add_child(chest_name)
	move_child(chest_name, %Settings.get_index())
	# The coins aim at where the chest really is, from the first layout on.
	_chest.item_rect_changed.connect(_aim_coins)
	_aim_coins.call_deferred()


func _aim_coins() -> void:
	_backdrop.chest_point = _chest.position + AfkChest.MOUTH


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
	for entry: Array in [[_news_button, "ui.home.letter", letter_requested],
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


func get_prologue_button() -> Button:
	return _prologue_button


func get_credits_button() -> Button:
	return _credits_button


func get_speed_row() -> FightSpeedRow:
	return _speed_row


func get_id_row() -> PlayerIdRow:
	return _id_row
