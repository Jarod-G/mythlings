extends Control
## Root of the game (E7-1, E7-2): home and the other tabs of the navigation bar, then placement →
## fight → result, replay or back home. It only switches screens; the fight itself belongs to the
## core. Android back (or Esc) goes one screen up: result and fight → placement → home → quit
## (an open settings panel and the other tabs go back to home first). The placement screen is
## kept, so the team is still there to be changed after a fight.
##
## For a player with monsters, "Play" opens the campaign map (E5-2): map, level, placement,
## fight, back going the same way up. The Well tab (E5-4) goes to placement and fight the same way;
## after a cleared floor, back from the fight returns to the Well.
## The Boss tab (E11-1) is a hub opening the Echo and Titan screens (E6-10), which go to placement
## and fight too; after an attempt, back returns to them, then to the hub.
## The chest of Home offers the expedition gains (E10-16).
## A campaign level not yet won opens with its story lines, and its first win is followed by more
## once the fight is left (E5-9).
## The result of a won level offers the next level and the map (E5-10).
##
## The Home quests button opens the daily quests (E5-6); opening and resuming the game draws the
## day's quests, with no panel.
##
## With a server configured, it signs the player in quietly (E6-1); nothing waits for it.
##
## A CI test build offers the newer one, on Home, when there is one (E9-9).
##
## A new player is guided by the Storyteller on a first session (E10-7), and each of some tabs
## explains itself on a first visit.
##
## It also opens the saved game (E4-1) and, on opening and on resume, offers to collect what the
## expeditions brought back (E4-6).

## The last level of chapter 1, and the mark of its rewrite already offered (#879).
const STORY_ENDS_AT_CAMP := "dunes_20"
const STORY_REVISION := "chapter1_v2"
## Marks of `StorySeen` for "Ce que je sais" (#880): its news read, and a summary line due.
const NOTEBOOK_NEWS := "know"
const STORY_RECAP := "recap"
const WELCOME_SCENE := "welcome"
const CLOSING_SCENE := "closing"
const CLOSING_REWARD_ID := "tutorial_reward_souls"
const PLACEMENT_SCENE := preload("res://scenes/placement/placement_screen.tscn")
const FIGHT_SCENE := preload("res://scenes/fight/fight_screen.tscn")
const GRIMOIRE_SCENE := preload("res://scenes/grimoire/grimoire_screen.tscn")
const CAMPAIGN_SCENE := preload("res://scenes/campaign/campaign_screen.tscn")
const WELL_SCENE := preload("res://scenes/well/well_screen.tscn")
const DIALOGUE_SCENE := preload("res://scenes/story/dialogue_panel.tscn")
const DAILIES_SCENE := preload("res://scenes/dailies/dailies_screen.tscn")
## Export feature the CI gives to its test builds.
const TEST_BUILD_FEATURE := "test_build"
## The short fade of a screen opened from the navigation bar.
const FADE_SECONDS := 0.15
## A swiped-to screen slides in from this far aside.
const SLIDE_PIXELS := 48.0
## How often waiting scores are tried again, which also catches the network coming back.
const SCORE_FLUSH_SECONDS := 30.0
## `_target` while a Well floor is placed or fought.
const WELL_TARGET := "well"
const CHALLENGE_TARGET := "challenge"
const TRIAL_TARGET := "trial"
const RACE_TAB := "race"
const LOST_TARGET := "lost_echoes"
const ARENA_TARGET := "arena"
const LEADERBOARD_SCENE := preload("res://scenes/leaderboard/leaderboard_screen.tscn")
const NAME_SCENE := preload("res://scenes/profile/name_popup.tscn")
const PROFILE_SCENE := preload("res://scenes/profile/profile_screen.tscn")
const BOOK_SCENE := preload("res://scenes/book/book_screen.tscn")
const HELP_SIZE := Vector2(48, 48)
const HELP_MARGIN := 8.0
const BOSS_SCENE := preload("res://scenes/boss/boss_screen.tscn")
## How often the AFK chest of Home counts the gains again.
const CHEST_SECONDS := 20.0
## How often a pending cloud upload is tried.
const CLOUD_SYNC_SECONDS := 10.0

## Leaves the game, swappable in tests.
var quit_app: Callable = func() -> void: get_tree().quit()
## The player's progress. Set it before the node enters the tree to play without a save (tests);
## otherwise it comes from `save`.
var player: PlayerState
## The duos already told to the player: the others of the next fight are new (#800).
var _duos_told: Array = []
## The gold and rank last heard (`_hear_gains`).
var _heard_gold := 0
var _heard_rank := 0
## The local save. Set it before the node enters the tree to use another file (tests).
var save: GameSave
## The online account. Built from `config/env.cfg` in a real game; set it in tests.
var account: PlayerAccount
## The look for a newer test build. Built in a CI test build; set it in tests.
var update_check: UpdateCheck
## The backup of the save on the server, null when the game stays offline; set it in tests.
var cloud: CloudSave
## Restarts the game on the save file, swappable in tests.
var reload_game: Callable = func() -> void: get_tree().reload_current_scene()
var _cloud_popup: CloudPopup
## The email and password of the account (E14-11); null offline. Set it in tests.
var link: AccountLink
var _account_popup: AccountPopup
## The prompt was closed without a choice: not again before the next resume.
var _cloud_dismissed := false
## The upload queue of ranked scores, null when the game stays offline; set it in tests.
var scores: ScoreService
var reports: ProblemReport
var _report := ReportFlow.new()
## What the server decides (time, level cap), null when the game stays offline; set it in tests.
var server: ServerState
## The public profiles of the leaderboards, null when the game stays offline; set it in tests.
var public_profiles: PublicProfiles
## The player's leaderboard name, null in tests that do not set it.
var profile: PlayerProfile
## The first-launch guide, null in tests that do not set it.
var tutorial: TutorialProgress
## Whether the intro video was seen, null in tests that do not set it (no automatic intro).
var intro_seen: IntroSeen
## The story scenes already read; kept in memory only in tests.
var story_seen := StorySeen.new()
## Whether a player of the old chapter 1 is offered the new one (#879); a real game, or a test.
var offer_story_replay := false
var _story_card: GamePopup
var _goal_rules: NextGoal
## When the player last left (#875); the device's in a real game.
var last_seen := LastSeen.new()
var _return_rules: ReturnCard
var _return_card: ReturnCardPopup
## The visit of the day (#872); the device's in a real game.
var visitor_log := VisitorLog.new()
var _visitor_rules: CampVisitor
var _rank_sheet: RankSheet
var _rank_ways: RankWays
## What the player read of the "Nouveautés" letter; none (no letter) in a game given a state.
var notes_read: PatchNotesRead
## The regions whose Mist was seen lifting; none (no reveal) in a game given a state.
var reveals: RegionReveals
## This build's day, "" when unknown (see `PatchNotesRead.build_date`).
var build_date := ""
## This build's `build_info.json`, {} when it was not made by the CI.
var build_info := UpdateCheck.load_build_info()
var _notes: PatchNotes
var _letter: LetterPopup
## Reports the Storyteller Rank (E6-5), null when the game stays offline; set it in tests.
var rank_report: RankReport
## Opens a web address on the device, swappable in tests.
var open_url: Callable = func(url: String) -> void: OS.shell_open(url)
## Runs the requests of `core/net/`, made on first use.
var _transport: HttpTransport
var _checking_update := false
## Server requests that succeeded, so that a check that failed meanwhile is not "offline".
var _reached := 0
## Swappable in tests: the phone's clock for the offline grace, and the restart after a pack.
var unix_time: Callable = func() -> int: return int(Time.get_unix_time_from_system())
var restart_app: Callable = func() -> void:
	OS.set_restart_on_exit(true)
	get_tree().quit()
## "Hors ligne", while the game is played without having asked for the latest version.
var _offline_banner := Label.new()
## Current Unix time in seconds, swappable in tests. The server time when there is a `server`.
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())
var _placement: PlacementScreen
var _team_level: TeamLevelSheet
## The same sheet, over Home (#907).
var _home_level: TeamLevelSheet
var _fight: FightScreen
var _expeditions: Expeditions
var _echo: Echo
var _titan: Titan
var _quest_rules: Dailies
var _leveling: Leveling
var _friendship: Friendship
var _insight: TeamInsight
var _swipe := SwipeTabs.new()
## The way of the swipe being shown, 0 for a tap on the bar.
var _slide_way := 0
var _auto := AutoFarm.new()
var _outfits: Outfits
## The battery saver over the auto mode (#639) and the seconds without a touch.
var _veille: VeilleScreen
var _idle := 0.0
## The player ticked Auto on the level panel: the next confirmed team starts a run.
var _auto_wanted := false
var _auto_restarting := false
## The campaign fight on screen, for the "Auto" badge (#1013): its team, gains, outcome and
## whether the run has counted it.
var _badge_team: Array[Dictionary] = []
var _badge_entries: Array = []
var _badge_won := false
var _badge_counted := false
var _summary: ProfileSummary
var _titles: Titles
var _region_rewards: GrimoireRewards
var _region_chests: RegionChests
## The monsters owned at the last visit of the Grimoire (or at launch): a new one gets a dot.
var _seen_monsters := PackedStringArray()
var _catalog: MonsterCatalog
var _unlocks: UnlockRules
## The time the shown expedition gains were computed at: collecting gives exactly those.
var _gains_time := 0
var _grimoire: GrimoireScreen
var _storyteller: StorytellerScreen
## The placement shown edits the main team and saves it, no fight (E16-11).
var _saving_team := false
## The tab the team editor came from.
var _team_origin := "home"
var _campaign_screen: CampaignScreen
var _campaign: Campaign
## What is being placed or fought: a campaign level id, WELL_TARGET, or "" for the prototype fight.
var _target := ""
var _well: WellScreen
var _mine: MineScreen
var _garden: GardenScreen
var _fishing: FishingScreen
var _challenge: ChallengeScreen
var _race: RaceScreen
var _lost: LostEchoesScreen
## The Arena (C5); a test may give its own before the first opening.
var arena_session: ArenaSession
var _arena_screen: ArenaScreen
var _arena_offer := {}
## A fight is being started on the server: the placement is not confirmed twice.
var _arena_busy := false
var _lost_won := false
var _boss: BossScreen
var _events: EventsScreen
var _market: MarketScreen
var _catch_up: CatchUpScreen
var _unique_shop: UniqueShopScreen
## The tab or boss screen shown last, to fade in a new one only.
var _page := ""
## Null until needed, and without a server.
var _titan_ranks: TitanRanks
## Rank rewards paid before the Boss tab was built.
var _unshown_ranks: Array[Dictionary] = []
var _claiming_ranks := false
var _leaderboard: LeaderboardScreen
## The tab the leaderboards were opened from.
var _leaderboard_tab := ""
var _name_popup: NamePopup
var _profile_screen: ProfileScreen
var _book: BookScreen
## The "?" at the top right of the screens that have a chapter in the book.
var _help := Button.new()
## The first screen is up: later visits may offer things.
var _started := false
## Local reminders (#749); set before `_ready` to stand in for the phone's.
var reminders: ReminderService
var _dialogue: DialoguePanel
var _guide: TutorialGuide
var _step_baseline := {}
var _levelable_key := []
var _levelable := ""
var _intro: IntroPlayer
## The intro of a new player is followed by the opening story of the first level (#1036).
var _opening := false
var _dialogues: Dialogues
var _notebook: Notebook
var _recap_after := 0
## The level just won for the first time, whose lines play once its fight is left.
var _won_level := ""
## The result of the fight shown leads back to the campaign map instead of home.
var _to_map := false
## Built at the first defeat.
var _defeat_tips: DefeatTips
var _team_leveling: TeamLeveling
var _reward_summary: RewardSummary
var _chest_popup: GamePopup
## What a chest left closed gave, not told yet; {} when nothing waits.
var _chest_given := {}
var _dailies: DailiesScreen
## The Well floor just fought was cleared.
var _floor_cleared := false

## Keeps every screen clear of the notch and the gesture bar (E10-23). Tests give it a fake screen.
var safe_area := SafeArea.new()

@onready var _home: HomeScreen = %Home
var _seasons: Season
@onready var _soon: Control = %Soon
@onready var _nav: NavBar = %NavBar
@onready var _expedition_popup: ExpeditionPopup = %ExpeditionPopup
@onready var _save_warning: Label = %SaveWarning
@onready var _update_needed: Control = %UpdateNeeded
@onready var _audio := AudioDirector.of(self)


## See `MonsterSprites.rare_shown`: the colours the player picked for `id`.
func _shows_rare(id: String) -> bool:
	return player != null and player.get_monster(id).get("rare_shown", false)


## See `MonsterSprites.awakened_form`: the look the stars of `id` give it.
func _form_of(id: String) -> int:
	var monster: Dictionary = player.get_monster(id) if player != null else {}
	if monster.is_empty():
		return AwakenedForm.Stage.NONE
	return AwakenedForm.stage_of(monster["stars"], PlayerState.STARS_MAX, monster["awakened_shown"])


func _worn_outfit() -> String:
	if _outfits == null:
		_outfits = Outfits.load_from(DataLoader.new())
	return _outfits.worn(player) if player != null else PlayerState.BASE_OUTFIT


func _ready() -> void:
	MonsterSprites.rare_shown = _shows_rare
	MonsterSprites.awakened_form = _form_of
	ConteurArt.worn_source = _worn_outfit
	# Android back is handled here instead of closing the app.
	get_tree().quit_on_go_back = false
	# The engine holds the screen on by default: only an auto run does (#672).
	_auto.keep_on.call(false)
	if TouchTheme.is_touch_device() and theme:
		TouchTheme.flatten_hover(theme)
	add_child(safe_area)
	_save_warning.text = tr("ui.save.failed")
	%UpdateLabel.text = tr("ui.save.newer_version")
	%UpdatePopup.download_requested.connect(func(url: String) -> void: open_url.call(url))
	%UpdatePopup.retry_requested.connect(_check_update)
	%UpdatePopup.restart_requested.connect(func() -> void: restart_app.call())
	# Neither given a state nor a save file: the player's own game, which may go online.
	if account == null and player == null and save == null:
		_go_online()
		# Release exports never update themselves (Play Store rule): only CI tags test builds.
		if OS.has_feature(TEST_BUILD_FEATURE):
			update_check = _make_update_check()
		if profile == null:
			profile = PlayerProfile.new(PseudoRules.load_from(DataLoader.new()))
		if tutorial == null:
			tutorial = TutorialProgress.new()
		if intro_seen == null:
			intro_seen = IntroSeen.new()
			story_seen = StorySeen.new(StorySeen.DEFAULT_PATH)
			offer_story_replay = true
			last_seen = LastSeen.new(LastSeen.DEFAULT_PATH)
			visitor_log = VisitorLog.new(VisitorLog.DEFAULT_PATH)
		if notes_read == null:
			notes_read = PatchNotesRead.new()
			build_date = PatchNotesRead.build_date()
		if reveals == null:
			reveals = RegionReveals.new()
	if server:
		clock = server.now
	if player == null:
		_open_save()
	if player == null:
		_hide_tabs()
		_update_needed.show()
		PackStore.new().confirm()
		# The update is what gets this player out of there.
		_start_gate()
		return
	_heard_gold = player.get_currency("gold")
	_heard_rank = player.get_storyteller_rank()
	player.changed.connect(_hear_gains, CONNECT_DEFERRED)
	var loader := DataLoader.new()
	_expeditions = Expeditions.load_from(loader)
	_catalog = MonsterCatalog.load_from(loader)
	_unlocks = UnlockRules.load_from(loader)
	_campaign = Campaign.load_from(loader)
	if reveals:
		# A player already further sees no reveal for the regions already open (#807).
		var open := PackedStringArray()
		for region in _campaign.regions():
			if _campaign.is_region_open(region, player):
				open.append(region)
		reveals.start(open)
	_reward_summary = RewardSummary.load_from(loader)
	_dialogues = Dialogues.load_from(loader)
	_notebook = Notebook.load_from(loader)
	_recap_after = int(loader.load_table("economy")["story_recap_days"]["value"] * 86400)
	_echo = Echo.load_from(loader)
	_titan = Titan.load_from(loader)
	_quest_rules = Dailies.load_from(loader)
	_leveling = Leveling.load_from(loader)
	_notes = PatchNotes.load_from(loader)
	_insight = TeamInsight.load_from(loader)
	_summary = ProfileSummary.load_from(loader)
	_titles = Titles.load_from(loader)
	_region_rewards = GrimoireRewards.load_from(loader)
	_region_chests = RegionChests.load_from(loader)
	_seen_monsters = player.get_monster_ids()
	_dialogue = DIALOGUE_SCENE.instantiate()
	add_child(_dialogue)
	_dialogue.chosen.connect(_record_story_choice)
	_home.seen = story_seen
	_home.setup(_unlocks)
	_home.play_requested.connect(play)
	_home.quests_requested.connect(show_dailies)
	_nav.tab_selected.connect(show_tab)
	_home.profile_requested.connect(show_profile)
	_home.letter_requested.connect(show_letter)
	_home.tutorial_skip_requested.connect(skip_tutorials)
	_home.prologue_requested.connect(play_intro)
	_home.trial_requested.connect(play_trial)
	_home.goal_requested.connect(_open_goal)
	_friendship = Friendship.load_from(DataLoader.new())
	_home.get_petting().petted.connect(_pet_at_camp)
	_home.visitor_region_requested.connect(_open_visitor_region)
	_home.rank_requested.connect(open_rank_sheet)
	_home.get_id_row().id_source = func() -> String: return account.player_id() if account else ""
	_home.set_build_info(build_info, build_date)
	_build_motion()
	_home.book_requested.connect(show_book)
	_home.team_requested.connect(show_team_editor.bind("home"))
	_home.team_level_requested.connect(_open_home_team_level)
	_home.get_ready_arrows().held = func() -> bool:
		return _guide != null and _guide.get_shown() != ""
	_home.book_chapter_requested.connect(show_book)
	_home.earn_requested.connect(_open_earn_place)
	_build_help()
	_expedition_popup.collect_requested.connect(collect_expeditions)
	_build_return_card()
	_audio.attach_buttons(self)
	_start_scores()
	_start_reports()
	_start_profile()
	_start_cloud()
	_start_account()
	_home.collect_requested.connect(_on_chest_tapped)
	var chest_timer := Timer.new()
	chest_timer.wait_time = CHEST_SECONDS
	chest_timer.autostart = true
	chest_timer.timeout.connect(_refresh_chest)
	add_child(chest_timer)
	_start_tutorial()
	_start_intro()
	show_home()
	_start_reminders(loader)
	_start_day()
	_flush_scores()
	_catch_up_well()
	_sign_in()
	_send_name()
	_send_rank()
	_publish_profile()
	_sync_cloud()
	_started = true
	_start_gate()
	# The game is up: a downloaded content pack that was loaded is good (E9-30).
	PackStore.new().confirm()
	_offer_chest()
	_offer_letter()


func _start_reminders(loader: DataLoader) -> void:
	if reminders == null:
		reminders = ReminderService.new(loader)
	if reminders.plugin.is_available():
		_home.add_settings_section(RemindersBox.new(reminders.store, reminders.plugin))
	_open_reminders()


func _reminder_text(kind: String) -> Array:
	return [tr("ui.reminder.%s.title" % kind), tr("ui.reminder.%s.text" % kind)]


## Cancels the planned reminders; a tapped one opens its screen, unless a fight or a story is on.
func _open_reminders() -> void:
	if reminders == null:
		return
	var screen := reminders.open(clock.call(), ReminderService.phone_offset())
	if screen == "" or _fight != null or (_dialogue and _dialogue.visible):
		return
	show_tab(BossScreen.TITAN if screen == "titan" else screen)


func _exit_tree() -> void:
	get_tree().quit_on_go_back = true


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		go_back()
	elif what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		_stop_auto()
		if what == NOTIFICATION_APPLICATION_PAUSED and player:
			last_seen.write(clock.call())
		if what == NOTIFICATION_APPLICATION_PAUSED and cloud:
			cloud.sync(true)
		if what == NOTIFICATION_APPLICATION_PAUSED and reminders and player:
			reminders.leave(player, clock.call(), ReminderService.phone_offset(), _reminder_text)
	elif what == NOTIFICATION_APPLICATION_RESUMED and is_node_ready() and player:
		_open_reminders()
		_start_day()
		_dress_home()
		_flush_scores()
		_sign_in()
		_send_name()
		_send_rank()
		_publish_profile()
		_check_update(UpdateCheck.RESUME_DELAY)
		if cloud:
			_cloud_dismissed = false
			cloud.recheck()
			_sync_cloud()


## A swipe on a tab screen goes to the next or previous tab (E10-39).
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton or event is InputEventScreenTouch \
			or event is InputEventScreenDrag:
		_idle = 0.0
	var button := event as InputEventMouseButton
	if button and button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed:
			if _can_swipe(button.global_position):
				_swipe.begin(button.global_position, Time.get_ticks_msec())
		else:
			var way := _swipe.end(button.global_position, Time.get_ticks_msec(), size.x)
			if way != 0 and not get_viewport().gui_is_dragging():
				swipe_tab(way)
	elif event is InputEventMouseMotion and _swipe.is_active() 			and get_viewport().gui_is_dragging():
		_swipe.cancel()


## True when a press at `at` may start a swipe: on a tab screen of the bar, nothing over it, and not
## on a control that already moves sideways.
func _can_swipe(at: Vector2) -> bool:
	if player == null or not _started or not (_page in NavBar.TABS) or _fight != null 			or _dialogue.visible or _gains_up() or %UpdatePopup.visible 			or (_name_popup and _name_popup.visible) or InfoTooltip.is_open() 			or (_profile_screen and _profile_screen.visible) or (_book and _book.visible) 			or (_letter and _letter.visible) or _is_cloud_prompt_shown() or _is_account_popup_shown() or (_grimoire and _grimoire.visible and _grimoire.is_sheet_open()) 			or _home.is_settings_open() or _home.get_visitor_letter().visible or _home.get_shelf().visible or (_story_card and _story_card.visible) or _report.get_popup().visible or get_chest_popup() != null or at.y >= _nav.get_global_rect().position.y:
		return false
	var node: Node = get_viewport().gui_get_hovered_control()
	while node and node != self:
		if node is SideScroll or node is HSlider or node is HScrollBar:
			return false
		node = node.get_parent()
	return true


## Goes one tab along the bar (`way` 1 next, -1 previous). False at either end.
func swipe_tab(way: int) -> bool:
	var tabs := NavBar.TABS
	var index := tabs.find(_nav.get_current())
	if index < 0:
		return false
	index += way
	if index < 0 or index >= tabs.size():
		return false
	_slide_way = way
	show_tab(tabs[index])
	_slide_way = 0
	return true


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		go_back()


func show_home() -> void:
	show_tab("home")


## Shows a tab of the navigation bar (any of `NavBar.TABS`), or the screen of a boss
## (BossScreen.ECHO or TITAN), which belongs to the Boss tab.
func show_tab(tab: String) -> void:
	var changed := tab != _page
	_page = tab
	var nav_tab := "events" if tab in [WELL_TARGET, "mine", "garden", "fishing", CHALLENGE_TARGET,
			BossScreen.ECHO, BossScreen.TITAN,
			RACE_TAB, LOST_TARGET, ARENA_TARGET] else tab
	if tab in ["catch_up", "unique_relics"]:
		nav_tab = "shop"
	_close_fight()
	if _profile_screen:
		_profile_screen.hide()
	if _placement:
		_placement.hide()
	if _campaign_screen:
		_campaign_screen.hide()
	if _dailies:
		_dailies.hide()
	if _leaderboard:
		_leaderboard.hide()
	_home.close_settings()
	_home.visible = tab == "home"
	# After, so that a gain shows on Home as it ticks up.
	_refresh_progress()
	if tab != "home":
		%ScoresOutdated.hide()
	if tab in [BossScreen.ECHO, BossScreen.TITAN]:
		_open_boss(tab)
	elif _boss:
		_boss.hide()
	if tab == "events":
		_open_events()
	elif _events:
		_events.hide()
	if tab == "catch_up":
		_open_catch_up()
	elif _catch_up:
		_catch_up.hide()
	if tab == "unique_relics":
		_open_unique_shop()
	elif _unique_shop:
		_unique_shop.hide()
	if tab == "shop":
		_open_market()
	elif _market:
		_market.hide()
	if tab == "well":
		_open_well()
	elif _well:
		_well.hide()
	if tab == "mine":
		_open_mine()
	elif _mine:
		_mine.hide()
	if tab == "garden":
		_open_garden()
	elif _garden:
		_garden.hide()
	if tab == "fishing":
		_open_fishing()
	elif _fishing:
		_fishing.hide()
	if tab == CHALLENGE_TARGET:
		_open_challenge()
	elif _challenge:
		_challenge.hide()
	if tab == RACE_TAB:
		_open_race()
	elif _race:
		_race.hide()
	if tab == LOST_TARGET:
		_open_lost_echoes()
	elif _lost:
		_lost.hide()
	if tab == ARENA_TARGET:
		_open_arena()
	elif _arena_screen:
		_arena_screen.hide()
	if tab == "storyteller":
		_open_storyteller()
	elif _storyteller:
		if _storyteller.visible:
			# The gear or the look may have changed; only sent when it did (C4 §9).
			_publish_profile()
		_storyteller.hide()
	if tab == "grimoire":
		_open_grimoire()
	elif _grimoire:
		_grimoire.hide()
	_nav.set_current(nav_tab)
	_nav.show()
	_refresh_badges()
	if changed and not Motion.is_reduced():
		_fade_in({"home": _home, "storyteller": _storyteller, "grimoire": _grimoire, "well": _well, "mine": _mine, "garden": _garden, "fishing": _fishing,
				CHALLENGE_TARGET: _challenge, RACE_TAB: _race, LOST_TARGET: _lost,
				ARENA_TARGET: _arena_screen,
				"events": _events, "shop": _market, "catch_up": _catch_up, "unique_relics": _unique_shop, "echo": _boss,
				"titan": _boss}[tab])
	if tab == "home":
		_offer_chest()
		_offer_cloud()
		_offer_account_reminder()
		_offer_name()
		_offer_letter()
	_audio.play_music(&"menu")


## The home "Play" button: the campaign map on the region of the next level, which is marked; no
## level panel opens (E10-29). A player without any monster gets the prototype fight (until #148).
func play() -> void:
	if player.get_monster_ids().is_empty():
		show_placement()
	else:
		show_campaign()
		_campaign_screen.show_region(
				_campaign.level(_campaign.current_level(player))["region"])


## The campaign map, on the region in progress.
func show_campaign() -> void:
	if _campaign_screen == null:
		_campaign_screen = CAMPAIGN_SCENE.instantiate()
		add_child(_campaign_screen)
		move_child(_campaign_screen, _soon.get_index())
		_campaign_screen.clock = clock
		_campaign_screen.dialogues = _dialogues
		_campaign_screen.story_seen = story_seen
		_campaign_screen.reveals = reveals
		_campaign_screen.chest_opened.connect(_refresh_badges)
		_campaign_screen.setup(DataLoader.new())
		if server:
			_campaign_screen.rank_source = server.reference_rank
			_campaign_screen.cap_source = server.level_cap
		_campaign_screen.home_requested.connect(show_home)
		_fade_when_shown(_campaign_screen)
		_campaign_screen.fight_requested.connect(_on_level_fight_requested)
	_close_fight()
	_hide_tabs()
	if _placement:
		_placement.hide()
	_campaign_screen.show_state(player)
	_campaign_screen.show()
	_audio.attach_buttons(_campaign_screen)
	_offer_name()
	_audio.play_music(&"menu")


## The daily quests, over Home, under the navigation bar.
func show_dailies() -> void:
	show_home()
	_home.hide()
	_open_day()
	_dailies.show()
	_offer_chest()


## The leaderboard of `mode`, over the tab `from`, under the navigation bar.
func show_leaderboard(mode: String, from: String) -> void:
	show_tab(from)
	if from == "well":
		_well.hide()
	elif _boss:
		_boss.hide()
	_leaderboard_tab = from
	if _leaderboard == null:
		_leaderboard = LEADERBOARD_SCENE.instantiate()
		add_child(_leaderboard)
		move_child(_leaderboard, _soon.get_index())
		_leaderboard.offset_bottom = _soon.offset_bottom
		_leaderboard.clock = clock
		_leaderboard.service = scores
		_leaderboard.profiles = public_profiles
		_leaderboard.grades = func(player_id: String) -> Dictionary:
			return await _arena_session().standing_of(player_id)
		_leaderboard.edit_requested.connect(show_profile)
		_leaderboard.back_requested.connect(func() -> void: show_tab(_leaderboard_tab))
		_fade_when_shown(_leaderboard)
	_publish_profile()
	_leaderboard.show()
	_leaderboard.show_mode(mode)
	_audio.attach_buttons(_leaderboard)


## Edits the main team in the placement screen and saves it, with no fight (E16-11); "Retour" or
## "Enregistrer" goes back to `origin`, a tab.
func show_team_editor(origin := "home") -> void:
	_saving_team = true
	_team_origin = origin
	_target = ""
	var roster: Array[Dictionary] = []
	roster.assign(player.get_team())
	_open_placement(roster, false)


func _placement_busy() -> bool:
	return _fight != null or _dialogue.visible


## The prototype fight of M1: fixed roster and enemies. Coming back keeps the board.
func show_placement() -> void:
	_saving_team = false
	var keep := _placement != null and _target == ""
	_target = ""
	_open_placement(PrototypeEncounter.roster(), keep)


func _on_level_fight_requested(level_id: String) -> void:
	_auto_wanted = _campaign_screen.is_auto_chosen()
	show_level_placement(level_id)


## Dims the screen while the auto mode goes on: the fight runs hidden, so nothing of it is drawn
## and the farming pace stays the same.
func enter_veille() -> void:
	if not _auto.is_on() or _auto.is_paused() or _in_veille():
		return
	if _veille == null:
		_veille = VeilleScreen.new()
		_veille.woken.connect(_on_veille_woken)
		add_child(_veille)
	move_child(_veille, -1)
	var level := _campaign.level(_auto.get_level())
	_veille.start("%s · %s" % [tr(Campaign.region_key(level["region"], true)),
			tr("ui.campaign.level") % level["number"]], _auto.get_runs(), _auto.get_limit(),
			_auto.gains_text())
	if _fight:
		_fight.hide()


func get_veille() -> VeilleScreen:
	return _veille


func _in_veille() -> bool:
	return _veille != null and _veille.is_active()


func _on_veille_woken() -> void:
	_idle = 0.0
	if _fight:
		_fight.show()


## The auto mode ends because the player or the app left (the result keeps its counter).
func _stop_auto() -> void:
	if _fight:
		var badge := _fight.get_replay().get_auto_badge()
		badge.show_run(false, _auto.get_runs(), _auto.get_limit())
	if not _auto.is_on():
		return
	_auto.stop()
	if _in_veille():
		_veille.show_ended(AutoFarm.PLAYER)
	if _fight:
		_fight.get_result_screen().show_auto_stopped(AutoFarm.PLAYER)


## Counts the fight just played and sets the counter and countdown on its result.
func _after_auto_fight(entries: Array, won: bool) -> void:
	_auto.record(entries, won)
	_show_auto_run()


## The counter of the run on the result (and the battery saver), with why it ended if it did.
func _show_auto_run() -> void:
	var reason := "" if _auto.is_on() else _auto.get_reason()
	var result_screen := _fight.get_result_screen()
	if _in_veille():
		_veille.show_progress(_auto.get_runs(), _auto.get_limit(), _auto.gains_text())
		if reason != "":
			_veille.show_ended(reason)
	if reason != "":
		result_screen.show_auto(_auto.get_runs(), _auto.get_limit(), _auto.gains_text(), false)
		result_screen.show_auto_stopped(reason)
	else:
		result_screen.show_auto(_auto.get_runs(), _auto.get_limit(), _auto.gains_text(),
				not _auto.is_paused())
		if _auto.is_paused():
			result_screen.show_auto_paused(_auto.get_runs())


## The pause is on screen: the phone may sleep, with one soft sound and one vibration (#1021).
func _on_auto_pause_shown() -> void:
	if not _auto.rest():
		return
	if _in_veille():
		_veille.show_paused(_auto.get_runs())
	_audio.play_sfx(&"heal")
	_audio.vibrate(AudioCues.VIBRATE_KO_MS)


func _on_auto_resumed() -> void:
	_auto.go_on()
	_auto_next_run()


## A campaign fight the run may take or leave: won with 3 stars before, or in a running auto.
func _open_auto_badge(team: Array[Dictionary], entries: Array, won: bool, running: bool,
		three_stars: bool) -> void:
	_badge_team = team.duplicate(true)
	_badge_entries = entries
	_badge_won = won
	_badge_counted = running
	var result_screen := _fight.get_result_screen()
	result_screen.auto_continue.connect(_auto_next_run)
	result_screen.auto_stopped.connect(func() -> void:
		_stop_auto())
	result_screen.veille_requested.connect(enter_veille)
	result_screen.auto_resumed.connect(_on_auto_resumed)
	result_screen.auto_pause_shown.connect(_on_auto_pause_shown)
	var badge := _fight.get_replay().get_auto_badge()
	badge.open(running, _auto.get_runs(), _auto.get_limit(), three_stars)
	badge.toggled.connect(_on_auto_badge_toggled)


## On: the run starts from this fight, or takes back what it had counted of it. Off: the fight ends
## as a normal one.
func _on_auto_badge_toggled(on: bool) -> void:
	if not on:
		_auto.stop()
		_fight.get_result_screen().hide_auto()
	elif _badge_counted:
		_auto.resume()
		_show_auto_run()
	else:
		_auto.begin(_target, _badge_team)
		_badge_counted = true
		_after_auto_fight(_badge_entries, _badge_won)
	_fight.get_replay().quiet_moments = _auto.is_on()
	_fight.get_replay().get_auto_badge().show_run(on, _auto.get_runs(), _auto.get_limit())


## The countdown ran out: the same level again with the same team and orders, without placement.
func _auto_next_run() -> void:
	if not _auto.is_on() or _auto.is_paused() or _target != _auto.get_level():
		return
	_auto_restarting = true
	_on_team_confirmed(_auto.get_team())
	_auto_restarting = false


## Placement of the saved team for a campaign level; coming back from its fight keeps the board.
func show_level_placement(level_id: String) -> void:
	_saving_team = false
	var keep := _target == level_id and _fight != null
	_target = level_id
	_open_placement(_campaign_screen.team_roster(), keep)
	if not keep and player.get_level_stars(level_id) == 0:
		_play_story(level_id, Dialogues.BEFORE_LEVEL)


## Placement of the saved team for the current Well floor; coming back from a defeat keeps the board.
func show_well_placement() -> void:
	_saving_team = false
	var keep := _target == WELL_TARGET and _fight != null
	_target = WELL_TARGET
	_open_placement(_well.team_roster(), keep)


## Placement of the saved team for an attempt against `boss` (BossScreen.ECHO or TITAN).
func show_boss_placement(boss: String) -> void:
	_saving_team = false
	_target = boss
	var tired := _boss.exhausted() if boss == BossScreen.TITAN else PackedStringArray()
	_open_placement(_boss.team_roster(boss), false, tired)


## Fights `team` (C1 `teams.player` units) against the prototype enemy team.
func start_fight(team: Array[Dictionary]) -> void:
	_show_fight(PrototypeEncounter.combat_input(team))


## The day's quests and the expedition gains, at the server time: asked first when there is a
## server, while the screen stays usable. Offline, the last known difference applies.
func _start_day() -> void:
	if server:
		await server.sync()
	_open_day()
	_mark_story_recap()
	if _home.visible:
		_offer_return()
	_offer_chest()
	_refresh_badges()
	_claim_ranks()


## Claims the rank rewards of finished Titan weeks, before a new attempt replaces them. The Titan
## button of the boss screen waits for the answer.
func _claim_ranks() -> void:
	if scores == null or _claiming_ranks:
		return
	if _titan_ranks == null:
		var titan := _boss.get_titan_rules() if _boss else Titan.load_from(DataLoader.new())
		_titan_ranks = TitanRanks.new(titan, scores)
	_claiming_ranks = true
	if _boss:
		_boss.set_claiming(true)
	var paid: Array[Dictionary] = await _titan_ranks.claim(player, clock.call())
	_claiming_ranks = false
	if _boss:
		_boss.set_claiming(false)
		_boss.show_rewards(paid)
	else:
		_unshown_ranks.append_array(paid)


## At the opening and on the way back (#875): after a long absence, one card with all that waited;
## after a short one the "!" of the camp are enough. Without a known absence, or in the tutorial,
## the expedition panel as before.
func _offer_return() -> void:
	if last_seen.at <= 0 or (tutorial and not tutorial.is_done()):
		var seen: int = last_seen.at if last_seen.at > 0 \
				else player.get_expeditions_last_collected_at()
		if _return_rules.is_worth_a_recap(clock.call() - seen):
			offer_expeditions()
		return
	var now: int = clock.call()
	if _return_card.visible or _expedition_popup.visible or _dialogue.visible \
			or (_intro and _intro.is_playing()) or not _return_rules.is_long(now - last_seen.at):
		return
	if server:
		_expeditions.reference_rank = server.reference_rank()
	var found := _return_rules.contents(player, _catalog, now)
	if found.is_empty():
		return
	_gains_time = now
	found["visitor"] = _visit_today().has("id")
	_return_card.show_contents(now - last_seen.at, found, _expeditions.bench(player), _catalog)
	_return_card.move_to_front()
	_audio.attach_buttons(_return_card)


func _build_return_card() -> void:
	_return_rules = ReturnCard.load_from(DataLoader.new(), _expeditions, _quest_rules)
	_return_card = ReturnCardPopup.new()
	add_child(_return_card)
	_return_card.take_requested.connect(take_return_card)
	_return_card.dismissed.connect(_after_gains)


## "Tout prendre": everything on the card, its coins flying to the pills.
func take_return_card() -> void:
	if not _return_card.visible:
		return
	var from := _return_card.get_take_button().global_position
	_return_card.hide()
	_save_together(func() -> void: _return_rules.take(player, _catalog, _gains_time))
	_refresh_progress()
	_refresh_badges()
	for currency: String in HomeScreen.CURRENCIES:
		var chip := _home.get_chip(currency)
		if chip:
			Motion.fly(UiIcons.texture("currency_%s" % currency, 24), from, chip)
	_audio.play_sfx(&"coins")
	_after_gains()


## What waited behind the gains comes next.
func _after_gains() -> void:
	if _home.visible:
		_offer_chest()
		_offer_letter()


func get_return_card() -> ReturnCardPopup:
	return _return_card


## True while gains wait to be taken over the screen.
func _gains_up() -> bool:
	return _expedition_popup.visible or (_return_card != null and _return_card.visible)


## Shows what the expeditions brought back since the last collection, if anything.
func offer_expeditions() -> void:
	var now: int = clock.call()
	if server:
		_expeditions.reference_rank = server.reference_rank()
	var gains := _expeditions.pending(player, _catalog, now)
	if Expeditions.is_nothing(gains):
		# Nothing to show: restarts the clock, which loses nothing (fixed time marks).
		_save_together(func() -> void: _expeditions.collect(player, _catalog, now))
		return
	_gains_time = now
	# The gains come first; the chest is told again once they are collected.
	if get_chest_popup():
		_chest_popup.queue_free()
		_chest_popup = null
	_expedition_popup.show_gains(gains, _expeditions.bench(player), _catalog)


func collect_expeditions() -> void:
	if not _expedition_popup.visible:
		return
	_expedition_popup.hide()
	_save_together(func() -> void: _expeditions.collect(player, _catalog, _gains_time))
	_refresh_progress()
	_refresh_badges()
	if _home.visible:
		_offer_chest()
		_offer_letter()


## One screen up: what Android back does. On the expedition panel it collects, like its button.
func go_back() -> void:
	if _in_veille():
		_veille.wake()
		return
	if %UpdatePopup.visible:
		# Nothing to go back to under the update screen.
		quit_app.call()
	elif _intro and _intro.is_playing():
		_intro.skip()
	elif player == null:
		quit_app.call()
	elif _report.close():
		pass
	elif _is_cloud_prompt_shown():
		_cloud_dismissed = true
		_cloud_popup.hide()
	elif InfoTooltip.close_open():
		pass
	elif _rank_sheet and _rank_sheet.visible:
		_rank_sheet.hide()
	elif get_chest_popup():
		_close_chest_popup()
	elif _is_account_popup_shown():
		_account_popup.close()
	elif _book and _book.visible and not _dialogue.visible:
		_book.go_back()
	elif _name_popup and _name_popup.visible and not _dialogue.visible:
		_name_popup.close()
	elif _letter and _letter.visible:
		_letter.go_back()
	elif _leaderboard and _leaderboard.visible and _leaderboard.get_player_popup().visible:
		_leaderboard.get_player_popup().hide()
	elif _profile_screen and _profile_screen.is_title_list_open():
		_profile_screen.close_titles()
	elif _profile_screen and _profile_screen.visible:
		_profile_screen.hide()
	elif _dialogue.visible:
		_dialogue.skip()
	elif _story_card and _story_card.visible:
		answer_story_card(false)
	elif _return_card and _return_card.visible:
		_return_card.close()
	elif _expedition_popup.visible:
		collect_expeditions()
	elif _fight:
		if not _fight.back():
			_edit_team()
	elif _placement and _placement.visible:
		if _team_level.visible:
			_team_level.close()
		elif _placement.close_saved_teams():
			pass
		elif _placement.get_selected() >= 0 or _placement.is_picking():
			_placement.deselect()
		else:
			_leave_placement()
	elif _campaign_screen and _campaign_screen.visible:
		if not _campaign_screen.back():
			show_home()
	elif _leaderboard and _leaderboard.visible:
		show_tab(_leaderboard_tab)
	elif _storyteller and _storyteller.visible and _storyteller.get_atelier() \
			and _storyteller.get_atelier().visible:
		_storyteller.get_atelier().go_back()
	elif _storyteller and _storyteller.visible and _storyteller.is_sheet_open():
		_storyteller.close_sheet()
	elif _grimoire and _grimoire.visible \
			and (_grimoire.is_sheet_open() or _grimoire.is_sort_menu_open()
					or _grimoire.is_completion_shown()):
		_grimoire.go_back()
	elif _catch_up and _catch_up.visible and _catch_up.get_popup().visible:
		_catch_up.get_popup().close()
	elif _catch_up and _catch_up.visible:
		show_tab("shop")
	elif _unique_shop and _unique_shop.visible and _unique_shop.get_popup().visible:
		_unique_shop.get_popup().close()
	elif _unique_shop and _unique_shop.visible:
		show_tab("shop")
	elif (_boss and _boss.visible) or (_well and _well.visible) or (_mine and _mine.visible) \
			or (_garden and _garden.visible) or (_fishing and _fishing.visible) \
			or (_challenge and _challenge.visible) or (_race and _race.visible) \
			or (_lost and _lost.visible):
		show_tab("events")
	elif _arena_screen and _arena_screen.visible:
		_arena_screen.get_back_button().pressed.emit()
	elif (_dailies and _dailies.visible) or (_storyteller and _storyteller.visible) \
			or (_grimoire and _grimoire.visible) or (_events and _events.visible) \
			or (_market and _market.visible):
		show_home()
	elif _home_level and _home_level.visible:
		_home_level.close()
	elif _home.close_trophy() or _home.close_shelf() or _home.close_visitor():
		pass
	elif _home.is_settings_open():
		_home.close_settings()
	else:
		quit_app.call()


func get_play_button() -> Button:
	return _home.get_play_button()


func get_home() -> HomeScreen:
	return _home


func get_nav_bar() -> NavBar:
	return _nav


## The Storyteller profile over Home, with the team snapshot taken again when due.
func show_profile() -> void:
	if _profile_screen == null:
		_profile_screen = PROFILE_SCENE.instantiate()
		_profile_screen.hide()
		add_child(_profile_screen)
		_profile_screen.setup(DataLoader.new())
		_profile_screen.seen = story_seen
		_profile_screen.name_requested.connect(func() -> void: _name_popup.open(profile))
		_profile_screen.avatar_chosen.connect(_on_avatar_chosen)
		_profile_screen.title_chosen.connect(_wear_title)
		_profile_screen.settings_requested.connect(_home.open_settings)
		_profile_screen.account_requested.connect(show_account)
		_profile_screen.team_requested.connect(show_team_editor)
		_audio.attach_buttons(_profile_screen)
	# The navigation bar stays under the sheet, where there is one.
	_profile_screen.offset_bottom = _nav.get_global_rect().position.y - get_global_rect().end.y \
			if _nav.is_visible_in_tree() else 0.0
	_summary.refresh(player, clock.call())
	_profile_screen.show_account(link)
	_profile_screen.show_profile(player, profile, _summary.progress(player),
			_leveling.rank_xp_to_next(player.get_storyteller_rank()), clock.call())
	_tell_profile_grade()


## What the save knows at once, then this season once the server has answered.
func _tell_profile_grade() -> void:
	_profile_screen.show_arena({}, player.get_arena_seasons())
	var standing := await _arena_session().standing()
	_profile_screen.show_arena(standing, player.get_arena_seasons())


## The profile screen, or null before the first visit.
func get_profile_screen() -> ProfileScreen:
	return _profile_screen


## The Storyteller's Book over the screen shown: its chapters, or `chapter` straight away.
func show_book(chapter := "") -> void:
	if _book == null:
		_book = BOOK_SCENE.instantiate()
		_book.hide()
		add_child(_book)
		_book.setup(DataLoader.new())
		_book.rank_requested.connect(open_rank_sheet)
		if tutorial:
			_book.set_tutorials(tutorial.rules().ids())
			_book.replay_requested.connect(_replay_tutorial)
		_book.prologue_requested.connect(play_intro)
		_book.story_requested.connect(_reread_story)
		_book.notebook_opened.connect(_read_notebook_news)
		_audio.attach_buttons(_book)
	_book.set_stories(_dialogues.read_scenes(_campaign.level_ids(), story_seen.is_seen))
	_book.set_notebook(_notebook_content())
	_book.open(player, _campaign.chapters_done(player), chapter)


## The book, or null before it is opened.
func get_book() -> BookScreen:
	return _book


func get_help_button() -> Button:
	return _help


## The name screen, or null without a profile.
func get_name_popup() -> NamePopup:
	return _name_popup


## The campaign map, or null before the first visit.
func get_campaign() -> CampaignScreen:
	return _campaign_screen


## The Well, or null before the first visit.
func get_well() -> WellScreen:
	return _well


## The Boss hub, or null before the first visit.
func get_catch_up() -> CatchUpScreen:
	return _catch_up


func get_unique_shop() -> UniqueShopScreen:
	return _unique_shop


func get_market() -> MarketScreen:
	return _market


func get_events() -> EventsScreen:
	return _events


## The Echo and Titan screen, or null before the first visit.
func get_boss() -> BossScreen:
	return _boss


## The story lines panel, hidden when no scene plays.
func get_dialogue() -> DialoguePanel:
	return _dialogue


## The guide over the screens, or null without a tutorial.
func get_guide() -> TutorialGuide:
	return _guide


## The campaign level being placed or fought.
func get_placement_level() -> String:
	return _target


## The leaderboards, or null before the first visit.
func get_leaderboard() -> LeaderboardScreen:
	return _leaderboard


## The daily quests screen, hidden until opened from Home.
func get_dailies_screen() -> DailiesScreen:
	return _dailies


## The Grimoire, or null before the first visit.
func get_grimoire() -> GrimoireScreen:
	return _grimoire


## The placement screen, or null before the first visit.
func get_placement() -> PlacementScreen:
	return _placement


## The fight in progress or showing its result, or null.
func get_fight() -> FightScreen:
	return _fight


func is_home_shown() -> bool:
	return _home.visible


func get_update_popup() -> UpdatePopup:
	return %UpdatePopup


func get_expedition_popup() -> ExpeditionPopup:
	return _expedition_popup


func is_save_warning_shown() -> bool:
	return _save_warning.visible


func is_update_needed_shown() -> bool:
	return _update_needed.visible


## The name screen over everything, and its button in the settings.
func _start_profile() -> void:
	if profile == null:
		return
	_name_popup = NAME_SCENE.instantiate()
	_name_popup.hide()
	add_child(_name_popup)
	_audio.attach_buttons(_name_popup)
	_name_popup.name_chosen.connect(_on_renamed)
	_home.show_avatar(profile.avatar())
	_home.show_player_name(profile.pseudo())
	profile.refused.connect(_on_name_refused)


func _start_tutorial() -> void:
	if tutorial == null:
		return
	tutorial.begin(player.get_level_stars(_campaign.level_ids()[0]) > 0)
	_skip_what_was_done()
	_guide = TutorialGuide.new(tutorial)
	_guide.screen_source = _guided_screen
	_guide.targets_source = _guided_targets
	_guide.facts_source = func() -> PackedStringArray:
		var held := Tutorials.facts(player, _unlocks, _campaign.chapters_done(player))
		# What the screens show: something to level up, the chest to open, a quest to claim; each only
		# while a tutorial that waits for it is not over.
		if _fact_wanted("can_level") and _first_to_level() != "":
			held.append("can_level")
		if _fact_wanted("chest_ready") and _home.get_chest().is_claimable():
			held.append("chest_ready")
		if _fact_wanted("claimable_quest") and _has_claimable_quest(GameDay.of(clock.call())):
			held.append("claimable_quest")
		return held
	# Each time the level-up step comes up (a replay from the Book too) it measures from that moment.
	_guide.step_started.connect(func(step: String) -> void: _step_baseline.erase(step))
	# The level-up step ends when a level was gained, not on a touch: Niveau +1 is a hold button.
	_guide.done_source = func(step: String) -> bool:
		if step != "first_levelup_button":
			return false
		var sum := _level_sum()
		if not _step_baseline.has(step):
			_step_baseline[step] = sum
		return sum > _step_baseline[step]
	# The settings hold "Passer le tutoriel": a forced step of Home leaves that button free.
	_guide.free_source = func(_step: String) -> Array[Control]:
		return [_home.get_settings_button()] if _home.visible else []
	_guide.slot_source = func(step: String) -> Control:
		if step == "first_placement" and _placement:
			return _placement.get_guide_slot()
		return _fight.get_result_screen().get_guide_slot() if step == "first_result" else null
	add_child(_guide)
	_audio.attach_buttons(_guide)
	_welcome()


## The Storyteller welcomes a new player, once: two short lines in the story box, before the hand of
## the first step (the guide waits while a scene is shown).
func _welcome() -> void:
	if tutorial.is_done() or story_seen.is_seen(WELCOME_SCENE, "first") 			or player.get_level_stars(_campaign.level_ids()[0]) > 0:
		return
	story_seen.mark_seen(WELCOME_SCENE, "first")
	# The opening story that follows the intro video replaces the two lines (#1036).
	if intro_seen != null and not intro_seen.is_seen():
		return
	var lines: Array = []
	for key in ["dialogue.welcome_1.text", "dialogue.welcome_2.text"]:
		lines.append({"speaker": Dialogues.STORYTELLER, "speaker_key": "speaker.storyteller.name",
				"text_key": key})
	_show_scene(lines)


## A player who already levelled a monster, collected the chest or claimed a quest is not walked through
## it after an update: those tutorials are over for them.
func _skip_what_was_done() -> void:
	var ids := tutorial.rules().ids()
	if "first_levelup" in ids and _level_sum() > player.get_monster_ids().size():
		tutorial.skip("first_levelup")
	if "first_chest" in ids and player.get_expeditions_last_collected_at() > player.get_created_at():
		tutorial.skip("first_chest")
	if "first_quests" in ids and player.get_dailies()["quests"].any(
			func(entry: Dictionary) -> bool: return entry["claimed"]):
		tutorial.skip("first_quests")


## True while a tutorial waiting for `fact` is not over: only then is the fact worth computing.
func _fact_wanted(fact: String) -> bool:
	return Array(tutorial.rules().waiting_for(fact)).any(
			func(id: String) -> bool: return not tutorial.is_done(id))


## The sum of the levels of the owned monsters (a level gained makes it grow).
func _level_sum() -> int:
	var sum := 0
	for id in player.get_monster_ids():
		sum += int(player.get_monster(id)["level"])
	return sum


## The first owned monster whose level can be paid now, "" for none (the first level-up of the guide).
## Kept until the state changes: the guide asks every frame.
func _first_to_level() -> String:
	var key := [player.get_updated_at(), player.get_currency("souls"), player.get_currency("gold"),
			_level_sum(), _level_cap()]
	if _levelable_key == key:
		return _levelable
	_levelable_key = key
	_levelable = ""
	for id in player.get_monster_ids():
		if "level" in _insight.available_actions(player, id, _level_cap()):
			_levelable = id
			break
	return _levelable


## The end of the guided first session (E12-10): once the first path and the first level-up are done,
## the Storyteller sends the player off, with the small Souls reward of `balance.csv` (0 until the
## amount is decided). Only for a player who was welcomed, and never after "Passer le tutoriel".
func _close_first_session() -> void:
	if tutorial == null or story_seen.is_seen(CLOSING_SCENE, "first") 			or not story_seen.is_seen(WELCOME_SCENE, "first") or _fight or _dialogue.visible 			or not (tutorial.is_done("first_session") and tutorial.is_done("first_levelup")):
		return
	story_seen.mark_seen(CLOSING_SCENE, "first")
	var amount := int(DataLoader.new().load_table("balance")[CLOSING_REWARD_ID]["value"])
	if amount > 0:
		_save_together(func() -> void: player.add_currency("souls", amount, clock.call()))
		_refresh_progress()
	var lines: Array = [{"speaker": Dialogues.STORYTELLER, "speaker_key": "speaker.storyteller.name",
			"text_key": "dialogue.closing_1.text"}]
	if amount > 0:
		lines.append({"speaker": Dialogues.STORYTELLER, "speaker_key": "speaker.storyteller.name",
				"text_key": "dialogue.closing_2.text", "arg": amount})
	_show_scene(lines)


## "Passer le tutoriel" of the settings: every tutorial ends, the guide goes away.
func skip_tutorials() -> void:
	if tutorial == null:
		return
	# A player who skips is not sent off with a speech and a reward.
	story_seen.mark_seen(CLOSING_SCENE, "first")
	for id in tutorial.rules().ids():
		tutorial.skip(id)
	if _guide:
		_guide.refresh()
	_refresh_badges()


## What the tutorial calls the screen shown, "" while a panel is over it or it has no step.
func _guided_screen() -> String:
	# The intro video covers everything: the guide waits for its end (its bubble drew above it).
	if _intro and _intro.is_playing():
		return ""
	if _dialogue.visible or _gains_up() or %UpdatePopup.visible \
			or (_name_popup and _name_popup.visible) or InfoTooltip.is_open() \
			or (_profile_screen and _profile_screen.visible) or (_book and _book.visible) 			or (_letter and _letter.visible) or _is_cloud_prompt_shown() \
			or _is_account_popup_shown():
		return ""
	if _fight:
		return "result" if _fight.get_result_screen().visible else "fight"
	if _placement and _placement.visible and _saving_team:
		return "team"
	if _placement and _placement.visible:
		# The guide follows the campaign: other modes explain themselves on their tab.
		return "" if _target in ["", WELL_TARGET, LOST_TARGET, ARENA_TARGET] \
				or _is_boss_target() else "placement"
	if _campaign_screen and _campaign_screen.visible:
		return "level"
	if _home.visible:
		return "" if _home.is_settings_open() else "home"
	if _grimoire and _grimoire.visible:
		return "sheet" if _grimoire.is_sheet_open() else "grimoire"
	if _leaderboard and _leaderboard.visible:
		return "leaderboard"
	if _well and _well.visible:
		return "well"
	if _boss and _boss.visible:
		return _boss.get_boss_shown()
	return ""


## The controls of a target of `tutorials.csv`; a step without one leaves the screen undimmed.
func _guided_targets(target: String) -> Array[Control]:
	match target:
		"play":
			return [get_play_button()]
		"level_fight":
			var panel := _campaign_screen.get_level_panel()
			if panel.visible:
				return [panel.get_fight_button()]
			var cell := _campaign_screen.get_current_cell()
			var targets: Array[Control] = []
			if cell:
				targets.append(cell)
			return targets
		"placement":
			return _placement.get_play_area()
		"nav_team":
			return [_home.get_team_button()]
		"nav_grimoire":
			return [_nav.get_tab_button("grimoire")]
		"grimoire_card":
			var card := _first_to_level()
			var cards: Array[Control] = []
			if card != "" and _grimoire:
				cards.append(_grimoire.get_cell(card))
			return cards
		"level_button":
			var buttons: Array[Control] = []
			if _grimoire:
				buttons.append(_grimoire.get_upgrade_screen().get_level_button())
			return buttons
		"chest":
			return [_home.get_chest()]
		"quests":
			return [_home.get_quests_button()]
	return []


## From the Book: the tutorial starts again, on its first screen when it is a tab the player has.
func _replay_tutorial(tutorial_id: String) -> void:
	tutorial.replay(tutorial_id)
	_book.hide()
	var screen := tutorial.rules().screen_of(tutorial_id)
	var locked := screen in ["well", BossScreen.ECHO, BossScreen.TITAN] and not _unlocks.is_unlocked(
			screen, player.get_storyteller_rank(), _campaign.chapters_done(player))
	if screen == "team" and not _placement_busy():
		show_team_editor("home")
	elif not locked and screen in ["home", "grimoire", "well", BossScreen.ECHO, BossScreen.TITAN]:
		show_tab(screen)


## The dates of the updates the player has not read yet, newest first.
func _unread_notes() -> Array[String]:
	if notes_read == null:
		return []
	return _notes.unread_dates(notes_read.last_read(), notes_read.read_dates(), build_date)


## Opens the "Nouveautés" mailbox: one message per update, the unread ones with a dot. Opening a message
## reads it (`_on_message_opened`).
func show_letter() -> void:
	if _letter == null:
		_letter = LetterPopup.new()
		add_child(_letter)
		_audio.attach_buttons(_letter)
		_letter.set_version(str(build_info.get("version", "")))
		_letter.message_opened.connect(_on_message_opened)
	_letter.show_messages(_notes.messages(build_date), _unread_notes())


func _on_message_opened(date: String) -> void:
	if notes_read == null:
		return
	# A new player has only the latest to read: the history behind it counts as read.
	if notes_read.last_read() == "" and notes_read.read_dates().is_empty():
		notes_read.mark_read(_notes.new_player_floor(build_date))
	notes_read.mark_message_read(date)
	_refresh_badges()


func get_letter() -> LetterPopup:
	return _letter


## Once after an update: the first visit of Home on a build newer than the last one read. A player
## who never read any (a new one) only gets the badge.
func _offer_letter() -> void:
	if _offer_story_replay():
		return
	if notes_read == null or not _started or get_chest_popup() != null or notes_read.last_read() == "" 			or _unread_notes().is_empty() or _unread_notes()[0] <= notes_read.offered() or _gains_up() or _dialogue.visible 			or (_name_popup and _name_popup.visible) or _is_account_popup_shown() or (tutorial and not tutorial.is_done()) 			or (_intro and _intro.is_playing()):
		return
	notes_read.mark_offered(_unread_notes()[0])
	show_letter()


## Once, on the way back to Home or the map after the first campaign win; never at launch, where
## the expedition gains come first, and after the tutorial. A story scene stays above it.
func _offer_name() -> void:
	if _name_popup == null or not _started or profile.was_offered() or _is_account_popup_shown() \
			or get_chest_popup() != null \
			or _gains_up() or (tutorial and not tutorial.is_done()) \
			or player.get_level_stars(_campaign.level_ids()[0]) == 0:
		return
	profile.mark_offered()
	_name_popup.open(profile)
	if _dialogue.visible:
		_dialogue.move_to_front()


func _on_avatar_chosen(index: int) -> void:
	profile.choose_avatar(index)
	_show_identity()
	_send_name()


func _on_renamed() -> void:
	_show_identity()
	Toast.show_on(self, tr("ui.toast.name_saved"))
	_send_name()


func _on_name_refused() -> void:
	_show_identity()
	_name_popup.open(profile, "server")


## The name and avatar wherever they show.
func _show_identity() -> void:
	_home.show_player_name(profile.pseudo())
	_home.show_avatar(profile.avatar())
	if _profile_screen:
		_profile_screen.show_identity(profile)


## Started and left running, like the sign in.
func _send_name() -> void:
	if profile:
		profile.send()


## The number of this build (version.sh); the project's own outside a CI build.
func _game_version() -> String:
	var version := str(build_info.get("version", ""))
	return version if version != "" \
			else str(ProjectSettings.get_setting("application/config/version"))


## The account and score queue of the configured server; without one the game stays offline.
func _go_online() -> void:
	var config := SupabaseConfig.load_from()
	if config.is_empty():
		return
	server = ServerState.new(config["url"], config["anon_key"], _send())
	account = PlayerAccount.new(config["url"], config["anon_key"], _send())
	scores = ScoreService.new(config["url"], config["anon_key"], account, _send(),
			_game_version(), ScoreService.DEFAULT_PATH,
			server.now)
	cloud = CloudSave.new(config["url"], config["anon_key"], account, _send(),
			func() -> Dictionary: return CloudSave.without_team_names(player.to_dict()),
			_game_version())
	public_profiles = PublicProfiles.new(config["url"], config["anon_key"], account, _send(),
			PublicProfiles.DEFAULT_PATH)
	link = AccountLink.new(config["url"], config["anon_key"], account, _send())
	profile = PlayerProfile.new(PseudoRules.load_from(DataLoader.new()),
			PlayerProfile.DEFAULT_PATH, account, config["url"], config["anon_key"], _send())
	rank_report = RankReport.new(config["url"], config["anon_key"], account, _send(),
			RankReport.DEFAULT_PATH, server.now)
	reports = ProblemReport.new(config["url"], config["anon_key"], account, _send(),
			_game_version())


func _start_scores() -> void:
	if scores == null:
		return
	scores.outdated.connect(%ScoresOutdated.show)
	var timer := Timer.new()
	timer.wait_time = SCORE_FLUSH_SECONDS
	timer.autostart = true
	timer.timeout.connect(scores.flush)
	timer.timeout.connect(_send_name)
	add_child(timer)


## « Signaler un problème » (#908), in the settings and on the pause menu; queued ones leave with
## the other sends.
func _start_reports() -> void:
	_report.reports = reports
	_report.game_version = _game_version()
	_report.words = _private_words
	_report.screen_id = _report_screen
	_report.state = func() -> Dictionary:
		return ProblemReport.short_state(player, _campaign.level_ids())
	add_child(_report)
	_home.set_report_shown(reports != null)
	_home.settings_opening.connect(_report.snap)
	_home.report_requested.connect(_report.open)
	if reports == null:
		return
	if link:
		link.changed.connect(reports.clear.unbind(1))
	var timer := Timer.new()
	timer.wait_time = SCORE_FLUSH_SECONDS
	timer.autostart = true
	timer.timeout.connect(reports.flush)
	add_child(timer)
	reports.flush()


func _private_words() -> PackedStringArray:
	var words := PackedStringArray([profile.pseudo() if profile else ""])
	for slot: Variant in player.get_saved_teams():
		# A default name is a number: it says nothing and would cover every amount.
		if slot != null and not str(slot.get("name", "")).is_valid_int():
			words.append(str(slot.get("name", "")))
	return words


func _report_screen() -> String:
	if _fight:
		return "result" if _fight.get_result_screen().visible else "fight"
	if _placement and _placement.visible:
		return "placement"
	if _campaign_screen and _campaign_screen.visible:
		return "campaign"
	if _profile_screen and _profile_screen.visible:
		return "profile"
	return "home" if _home.visible else _page


## Every change of the state is owed to the server; the timer pays when the delay allows.
func _start_cloud() -> void:
	if cloud == null:
		return
	player.changed.connect(cloud.mark_changed)
	_cloud_popup = CloudPopup.new()
	add_child(_cloud_popup)
	_audio.attach_buttons(_cloud_popup)
	_cloud_popup.load_requested.connect(_load_cloud_save)
	_cloud_popup.keep_requested.connect(func() -> void:
		for outfit: String in cloud.keep_local():
			player.add_outfit(outfit, clock.call())
		_sync_cloud())
	cloud.conflict_found.connect(_offer_cloud)
	var timer := Timer.new()
	timer.wait_time = CLOUD_SYNC_SECONDS
	timer.autostart = true
	timer.timeout.connect(_sync_cloud)
	timer.timeout.connect(_offer_cloud)
	add_child(timer)


## Left running, like the sign in.
func _sync_cloud() -> void:
	if cloud:
		cloud.sync()


## Only over Home, and not on top of a panel that is already asking something.
func _offer_cloud() -> void:
	if _cloud_popup == null or cloud.conflict().is_empty() or _cloud_dismissed or not _started \
			or get_chest_popup() != null \
			or not _home.visible or _dialogue.visible or _gains_up() or _is_account_popup_shown() \
			or (_intro and _intro.is_playing()):
		return
	_cloud_popup.move_to_front()
	_cloud_popup.open(cloud.conflict()["level"], cloud.conflict()["monsters"])


func _start_account() -> void:
	_home.set_account_shown(link != null)
	if link == null:
		return
	_account_popup = AccountPopup.new()
	add_child(_account_popup)
	_home.save_state = func() -> String:
		return tr("ui.account.linked") % link.masked_email() if link.is_linked() \
				else tr("ui.account.unlinked")
	_audio.attach_buttons(_account_popup)
	_home.account_requested.connect(show_account)
	_account_popup.visibility_changed.connect(func() -> void:
		if not _account_popup.visible:
			_refresh_account()
			_offer_cloud())
	link.changed.connect(_on_account_changed)
	link.before_leave = func() -> void:
		if cloud:
			await cloud.sync(true)


func show_account() -> void:
	if _account_popup:
		_account_popup.open(link)


func get_account_popup() -> AccountPopup:
	return _account_popup


func _is_account_popup_shown() -> bool:
	return _account_popup != null and _account_popup.visible


## Another account: its name and its cloud save take over from the previous one's.
func _on_account_changed(existing: bool) -> void:
	_cloud_dismissed = false
	if cloud:
		cloud.reset()
		_sync_cloud()
	if profile:
		if existing:
			await profile.pull()
		else:
			profile.resend()
			_send_name()
		_home.show_avatar(profile.avatar())
		_home.show_player_name(profile.pseudo())
		_refresh_account()


## The profile behind the popup, kept up to date.
func _refresh_account() -> void:
	if _profile_screen and _profile_screen.visible:
		_profile_screen.show_account(link)
		if profile:
			_profile_screen.show_identity(profile)


## Once, from rank 10, over a quiet Home.
func _offer_account_reminder() -> void:
	if _account_popup == null or not _started or not _home.visible or _dialogue.visible \
			or get_chest_popup() != null \
			or _gains_up() or _is_cloud_prompt_shown() or _guided_screen() != "home" \
			or not link.should_remind(player.get_storyteller_rank()):
		return
	link.mark_reminded()
	_account_popup.open(link, AccountPopup.Mode.REMINDER)


func _is_cloud_prompt_shown() -> bool:
	return _cloud_popup != null and _cloud_popup.visible


func get_cloud_popup() -> CloudPopup:
	return _cloud_popup


## Writes the server's save over the phone's and restarts on it.
func _load_cloud_save() -> void:
	_stop_auto()
	if save and save.restore(cloud.conflict()["state"]):
		cloud.accept_cloud()
		if reveals:
			reveals.clear()
	reload_game.call()


## Left running: sends the best Well floor once if the server does not have it.
func _catch_up_well() -> void:
	if scores and player.get_well_floor() > 0:
		WellCatchUp.run(Well.load_from(DataLoader.new()), scores, player)


## Started and left running, like the sign in.
func _flush_scores() -> void:
	if scores:
		scores.flush(true)


## Null when the build carries no information about itself.
func _make_update_check() -> UpdateCheck:
	return null if build_info.is_empty() else UpdateCheck.new(build_info, _send(), _wait)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _send() -> Callable:
	if _transport == null:
		_transport = HttpTransport.new()
		add_child(_transport)
	return watch_requests(_transport.send)


## `transport`, with every success hiding the "offline" banner (#667). Public for the tests.
func watch_requests(transport: Callable) -> Callable:
	var watch := ReachWatch.new(transport)
	watch.reached.connect(_on_server_reached)
	# The callable does not keep the object alive.
	return func(method: int, url: String, headers: PackedStringArray, body: String) -> Dictionary:
		return await watch.send(method, url, headers, body)


func _on_server_reached() -> void:
	_reached += 1
	_offline_banner.hide()


## Before the game is played: the update screen covers it until the version is known.
func _start_gate() -> void:
	if update_check == null:
		return
	_offline_banner.text = tr("ui.update.banner")
	_offline_banner.theme_type_variation = &"SmallLabel"
	_offline_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_offline_banner.hide()
	add_child(_offline_banner)
	_offline_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	# Under the top panel and the currencies of Home.
	_offline_banner.offset_top = 130.0
	%UpdatePopup.show_checking()
	_check_update()


## At launch, on resume (after `first_delay` seconds) and on "Réessayer"; left running, the screen
## follows the answer.
func _check_update(first_delay := 0.0) -> void:
	if update_check == null or _checking_update:
		return
	_checking_update = true
	var reached := _reached
	var remote: Dictionary = await update_check.fetch(first_delay)
	_checking_update = false
	var popup: UpdatePopup = %UpdatePopup
	var verdict := UpdateGate.verdict(update_check.get_build(), remote,
			popup.pack_store.checked(), unix_time.call())
	popup.pack_store.save_checked(verdict["record"])
	_offline_banner.visible = verdict["action"] == UpdateGate.OFFLINE and _reached == reached
	_offline_banner.move_to_front()
	match verdict["action"]:
		UpdateGate.LATEST, UpdateGate.OFFLINE:
			var was_shown := popup.visible
			popup.release()
			# What waited behind the update screen.
			if was_shown and _started and _home.visible:
				_offer_chest()
				_offer_letter()
		UpdateGate.BLOCKED:
			popup.block_offline()
		_:
			popup.require(remote, verdict["action"])


func is_offline_banner_shown() -> bool:
	return _offline_banner.visible


## Started and left running: the answer may take as long as the network does.
func _sign_in() -> void:
	if account:
		account.ensure()


## Started and left running, like the sign in.
func _send_rank() -> void:
	if rank_report:
		rank_report.send(player.get_storyteller_rank())


## Left running, like the sign in; sent only when it changed.
func _publish_profile() -> void:
	if public_profiles == null:
		return
	_summary.refresh(player, clock.call())
	public_profiles.publish(PublicProfiles.describe(player))


## What the chest of Home shows as waiting.
func _refresh_chest() -> void:
	if server:
		_expeditions.reference_rank = server.reference_rank()
	_home.show_afk(_expeditions.pending(player, _catalog, clock.call()))


## Coins for any gold gained (a claim, a sale) and the level-up sound for a Storyteller rank. Deferred,
## so that the screen of a fight or a race, which tells its own gains in time, is already up.
func _hear_gains() -> void:
	var gold := player.get_currency("gold")
	var rank := player.get_storyteller_rank()
	var told_elsewhere := (_fight != null and _fight.visible) or (_race != null and _race.visible)
	if not told_elsewhere:
		if gold > _heard_gold:
			_audio.play_sfx(&"coins")
		if rank > _heard_rank:
			_audio.play_sfx(&"level_up")
	_heard_gold = gold
	_heard_rank = rank


## Leaves `player` null when the save comes from a newer version of the game.
func _open_save() -> void:
	if save == null:
		save = GameSave.new()
	save.save_failed.connect(_on_save_failed)
	player = save.open(clock.call())
	if player:
		StarterTeam.load_from(DataLoader.new()).grant(player, clock.call())
		_duos_told = player.get_duos_seen()


func _on_save_failed() -> void:
	push_warning("save: %s" % "; ".join(save.errors))
	_save_warning.show()


## Runs `action` on the state and saves its changes in one write.
func _save_together(action: Callable) -> void:
	if save:
		save.batch(action)
	else:
		action.call()


## Gives the titles whose goal the player now reaches, with a message for each.
func _unlock_titles() -> void:
	var gained: Array[String] = []
	_save_together(func() -> void: gained.assign(_titles.unlock_new(player, clock.call())))
	for id in gained:
		Toast.show_on(self, tr("ui.title.new") % TitleTag.name_of(id), "reward", open_titles)


## The profile with its title sheet open (the tap on a "new title" message).
func open_titles() -> void:
	show_profile()
	_profile_screen.open_titles()


## The title of the profile list to wear; it goes out with the public profile.
func _wear_title(id: String) -> void:
	_save_together(func() -> void: player.wear_title(id, clock.call()))
	_publish_profile()
	show_profile()


## The first petting of the day of a monster raises its friendship.
func _pet_at_camp(index: int) -> void:
	var id: String = _home.get_backdrop().get_team()[index]
	if player == null or not _friendship.can_pet(player, id, clock.call()):
		return
	_save_together(func() -> void: _friendship.pet(player, id, clock.call()))
	_home.get_petting().mark_counted(index)


func _refresh_progress() -> void:
	_unlock_titles()
	_home.show_team(PackedStringArray(player.get_team().map(
			func(unit: Dictionary) -> String: return unit["monster_id"])))
	_home.show_bonds(player.get_team().map(func(unit: Dictionary) -> Dictionary:
		return {"hearts": _friendship.hearts(player, unit["monster_id"]),
				"lineage": _catalog.get_def(unit["monster_id"]).lineage}))
	_refresh_chest()
	var rank := player.get_storyteller_rank()
	var chapters_done := _campaign.chapters_done(player)
	_home.show_progress(rank, chapters_done)
	_home.set_book_news(_notebook_content()["news"])
	_home.show_trophies(_campaign.beaten_regions(player), player.get_guardian_win)
	_show_top_of_home(rank)
	_dress_home()
	_refresh_goal()
	_refresh_visitor()


## The goal of the moment on Home (#915), none during the tutorial.
func _refresh_goal() -> void:
	if tutorial and not tutorial.is_done():
		_home.show_goal({})
		return
	if _goal_rules == null:
		_goal_rules = NextGoal.load_from(DataLoader.new(), _campaign, _leveling, _catalog)
	var goal := _goal_rules.of(player, _level_cap(), clock.call())
	var title := ""
	var line := ""
	var monster := ""
	match goal.get("kind", ""):
		NextGoal.TITAN_NEAR, NextGoal.TITAN_READY:
			monster = CampaignScreen.TITANS[goal["region"]][0]
			title = tr("monster.%s.name" % monster)
			if goal["kind"] == NextGoal.TITAN_READY:
				line = tr("ui.goal.titan_ready")
			else:
				line = tr("ui.goal.levels_one") if goal["left"] == 1 \
						else tr("ui.goal.levels") % goal["left"]
				if goal["cap_bonus"] > 0:
					line += " · " + tr("ui.goal.cap") % goal["cap_bonus"]
		NextGoal.THREAD:
			monster = goal["monster_id"]
			title = tr("monster.%s.name" % monster)
			line = tr("ui.goal.thread") % goal["percent"]
		NextGoal.HOUSE:
			title = tr("ui.goal.house")
			line = tr("ui.goal.ranks_one") if goal["ranks"] == 1 \
					else tr("ui.goal.ranks") % goal["ranks"]
	var picture: Texture2D = null
	if monster != "":
		picture = MonsterSprites.portrait_texture(monster)
		if picture and goal["kind"] == NextGoal.THREAD:
			picture = MonsterPortrait.silhouette_of(picture)
	_home.show_goal(goal, title, line, picture)


## A tap on the plate leads to the place of the goal.
func _open_goal(goal: Dictionary) -> void:
	match goal.get("kind", ""):
		NextGoal.THREAD:
			show_tab("grimoire")
			_grimoire.open_sheet(goal["monster_id"])
		NextGoal.HOUSE:
			show_profile()
		NextGoal.TITAN_NEAR, NextGoal.TITAN_READY:
			show_campaign()
			_campaign_screen.show_region(goal["region"])


## The visitor of the day at the camp (#872); the thanks is told when Home can show it.
func _refresh_visitor() -> void:
	if not _home.visible:
		return
	var visit := _visit_today()
	var element := ""
	if visit.has("id"):
		element = _catalog.get_def(visit["id"]).element
	_home.show_visitor(visit, element)


## `CampVisitor.visit` of the game day, its record kept.
func _visit_today() -> Dictionary:
	if _visitor_rules == null:
		_visitor_rules = CampVisitor.load_from(DataLoader.new(), _campaign)
	var before := visitor_log.record.duplicate()
	var visit := _visitor_rules.visit(GameDay.of(clock.call()),
			account.player_id() if account else "", player, visitor_log.record)
	if visitor_log.record != before:
		visitor_log.save()
	return visit


## "Aller à la <région>": the map on the region of the visitor.
func _open_visitor_region(region: String) -> void:
	show_campaign()
	_campaign_screen.show_region(region)


## The seasonal theme of Home, by the date of the server time when known.
func _dress_home() -> void:
	if _seasons == null:
		_seasons = Season.load_from(DataLoader.new())
	_home.set_season(_seasons.active(GameDay.of(clock.call())))


## The rank, the currencies and the next campaign level on Home.
func _show_top_of_home(rank: int) -> void:
	var balances := {}
	for currency in HomeScreen.CURRENCIES:
		balances[currency] = player.get_currency(currency)
	_home.show_storyteller(rank, player.get_storyteller_xp(), _leveling.rank_xp_to_next(rank),
			balances)
	var level := _campaign.level(_campaign.current_level(player))
	var ids := _campaign.region_level_ids(level["region"])
	var stars := 0
	for id in ids:
		stars += player.get_level_stars(id)
	_home.show_next_level(level["region"], level["number"], stars, ids.size() * 3)


## Buttons, panels and badges of every screen move from here on.
func _build_motion() -> void:
	var director := MotionDirector.new()
	add_child(director)
	director.watch(self)


## Above the tabs and the screens opened from them, under the panels.
func _build_help() -> void:
	_help.text = "?"
	_help.theme_type_variation = &"RoundButton"
	_help.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_help.offset_left = -HELP_SIZE.x - HELP_MARGIN
	_help.offset_right = -HELP_MARGIN
	_help.offset_top = HELP_MARGIN
	_help.offset_bottom = HELP_MARGIN + HELP_SIZE.y
	_help.pressed.connect(func() -> void: show_book(_help_chapter()))
	_help.hide()
	add_child(_help)
	move_child(_help, _soon.get_index() + 1)


## The book chapter of the screen shown, "" for none.
func _help_chapter() -> String:
	if _fight or (_placement and _placement.visible):
		return ""
	if _campaign_screen and _campaign_screen.visible:
		return "campaign"
	if _leaderboard and _leaderboard.visible:
		return ""
	if _dailies and _dailies.visible:
		return "quests"
	if _grimoire and _grimoire.visible:
		return "" if _grimoire.is_sheet_open() else "captures"
	if _events and _events.visible:
		return "events"
	if _market and _market.visible:
		return "market"
	if _well and _well.visible:
		return "well"
	if (_mine and _mine.visible) or (_garden and _garden.visible) \
			or (_fishing and _fishing.visible) or (_challenge and _challenge.visible) \
			or (_race and _race.visible) or (_lost and _lost.visible) \
			or (_arena_screen and _arena_screen.visible):
		return "events"
	if _boss and _boss.visible:
		return _boss.get_boss_shown()
	return ""


## The "?" follows whatever screen is shown.
func _process(delta: float) -> void:
	if _auto.is_on() and not _auto.is_paused() and not _in_veille() \
			and VeilleScreen.is_automatic():
		_idle += delta
		if _idle >= VeilleScreen.IDLE_SECONDS:
			enter_veille()
	if player:
		_help.visible = _help_chapter() != ""


## The chest offers the gains, or says there are none.
func _on_chest_tapped() -> void:
	offer_expeditions()
	if not _expedition_popup.visible:
		_nav.show_notice(tr("ui.nav.nothing_to_collect"))
	_refresh_badges()


## The "!" of the bar: claimable quests, new monsters, boss attempts left. The gains show on the
## chest of Home.
func _refresh_badges() -> void:
	var now: int = clock.call()
	var day := GameDay.of(now)
	var claimable := _has_claimable_quest(day)
	var chest: bool = player.get_dailies()["day"] == day and _quest_rules.chest_ready(player)
	_nav.set_badge("home", claimable or chest or _region_chests.has_ready(player))
	_home.set_quests_alert(claimable or chest, _claimable_quests(day) + (1 if chest else 0))
	_home.set_letter_alert(not _unread_notes().is_empty())
	_refresh_ready_arrows()
	_close_first_session()
	_home.set_tutorial_skippable(tutorial != null and Array(tutorial.rules().ids()).any(
			func(id: String) -> bool:
				return tutorial.rules().is_forced_tutorial(id) and not tutorial.is_done(id)))
	_nav.set_badge("grimoire", _region_rewards.has_ready(player) or Array(player.get_monster_ids()).any(
			func(id: String) -> bool:
				return not id in _seen_monsters \
						or _insight.is_upgradable(player, id, _level_cap())))
	# The same condition as the fight buttons: an attempt left and a complete team.
	var complete := player.get_team().size() == CombatLogValidator.PLAYER_TEAM_SIZE
	_nav.set_badge("events", complete and (
			(_echo.is_open(player) and _echo.attempts_left(player, day) > 0)
			or (_titan.is_open(player) and _titan.attempts_left(player, day) > 0)))


## The arrows over the team monsters of Home that can level up (#907).
func _refresh_ready_arrows() -> void:
	_home.show_ready(_insight.ready_to_level(player, _team_ids(), _level_cap()))


func _team_ids() -> Array:
	return player.get_team().map(func(unit: Dictionary) -> String: return unit["monster_id"])


func _open_home_team_level() -> void:
	if _home_level == null:
		_home_level = TeamLevelSheet.new()
		_home_level.clock = clock
		if server:
			_home_level.cap_source = server.level_cap
		add_child(_home_level)
		_home_level.setup(TeamLeveling.load_from(DataLoader.new()),
				MonsterCatalog.load_from(DataLoader.new()))
		_home_level.leveled.connect(func() -> void:
			_refresh_progress()
			_refresh_badges())
	_home_level.move_to_front()
	_home_level.open(player, _team_ids())


func get_home_team_level() -> TeamLevelSheet:
	return _home_level


## The Titan that would raise the level cap, shown on the map.
func _show_titan(level_id: String) -> void:
	show_campaign()
	_campaign_screen.show_region(_campaign.level(level_id)["region"])
	if _campaign.is_unlocked(level_id, player):
		_campaign_screen.open_level(level_id)


## The sheet of a Storyteller Rank that blocks something (#937).
func open_rank_sheet(needed: int) -> void:
	_build_rank_sheet()
	var day := GameDay.of(clock.call())
	_campaign.reference_rank = server.reference_rank() if server else 0
	_rank_sheet.show_rank(_rank_ways.of(player, needed, day))
	_rank_sheet.move_to_front()


## The same sheet when a region Titan would raise the level cap.
func _show_titan_sheet(level_id: String) -> void:
	_build_rank_sheet()
	_rank_sheet.show_titan(level_id, tr("ui.level_cap.titan") % [
			tr("region.%s.of" % _leveling.titan_region(level_id)),
			roundi(_leveling.cap_titan_step)])
	_rank_sheet.move_to_front()


func _build_rank_sheet() -> void:
	if _rank_sheet:
		return
	_rank_ways = RankWays.new(_campaign, _quest_rules, _leveling, _unlocks)
	_rank_sheet = RankSheet.new()
	add_child(_rank_sheet)
	_audio.attach_buttons(_rank_sheet)
	_rank_sheet.way_chosen.connect(_on_rank_way)
	_rank_sheet.titan_chosen.connect(_show_titan)


## The way of the sheet's button: the quests, or the map on the level that gives the XP.
func _on_rank_way(way: Dictionary) -> void:
	if _book:
		_book.hide()
	if way["kind"] == RankWays.QUESTS:
		show_dailies()
		return
	show_campaign()
	_campaign_screen.show_region(_campaign.level(way["level_id"])["region"])
	if way["kind"] == RankWays.SWEEP:
		_campaign_screen.open_level(way["level_id"])


func get_rank_sheet() -> RankSheet:
	return _rank_sheet


## The level cap of the week the server gave, 0 if unknown.
func _level_cap() -> int:
	return server.level_cap() if server else 0


func _has_claimable_quest(day: String) -> bool:
	return _claimable_quests(day) > 0


func _claimable_quests(day: String) -> int:
	var dailies := player.get_dailies()
	if dailies["day"] != day:
		return 0
	return dailies["quests"].filter(func(entry: Dictionary) -> bool:
		var row := _quest_rules.quest(entry["id"])
		return not entry["claimed"] and not row.is_empty() and entry["progress"] >= row["goal"]).size()


func _fade_in(screen: Control) -> void:
	screen.modulate.a = 0.0
	var tween := screen.create_tween().set_parallel()
	tween.tween_property(screen, "modulate:a", 1.0, FADE_SECONDS)
	if _slide_way != 0:
		var rest := screen.position.x
		screen.position.x = rest + _slide_way * SLIDE_PIXELS
		tween.tween_property(screen, "position:x", rest, FADE_SECONDS)


## The tabs' fade for a screen outside them (E11-5), each time it appears.
func _fade_when_shown(screen: Control) -> void:
	var fade := func() -> void:
		if screen.visible and not Motion.is_reduced():
			screen.modulate.a = 0.0
			screen.create_tween().tween_property(screen, "modulate:a", 1.0, FADE_SECONDS)
	screen.visibility_changed.connect(fade)
	# A screen just built is already visible: its first showing fades too.
	fade.call()


func _open_grimoire() -> void:
	if _grimoire == null:
		_grimoire = GRIMOIRE_SCENE.instantiate()
		add_child(_grimoire)
		# Under the navigation bar and above nothing else of this scene.
		move_child(_grimoire, _soon.get_index())
		_grimoire.offset_bottom = _soon.offset_bottom
		_grimoire.clock = clock
		if server:
			_grimoire.cap_source = server.level_cap
		_grimoire.setup(DataLoader.new())
		_grimoire.book_requested.connect(show_book)
		_grimoire.earn_requested.connect(_open_earn_place)
		_grimoire.titan_requested.connect(_show_titan_sheet)
		_grimoire.rank_requested.connect(open_rank_sheet)
		_grimoire.sheet_closed.connect(_refresh_badges)
		_grimoire.reward_claimed.connect(func() -> void:
			_unlock_titles()
			_refresh_badges())
		# A new monster keeps its "!" on its card, and the tab's, until its sheet was opened once.
		_grimoire.is_new = func(id: String) -> bool: return not id in _seen_monsters
		_grimoire.sheet_shown.connect(func(id: String) -> void:
			# Only a monster the player owns: the sheet of one not captured yet marks nothing.
			if player.owns(id) and not id in _seen_monsters:
				_seen_monsters.append(id))
		_audio.attach_buttons(_grimoire)
	_grimoire.show_state(player)
	_grimoire.show()


func _open_storyteller() -> void:
	if _storyteller == null:
		_storyteller = StorytellerScreen.new()
		add_child(_storyteller)
		move_child(_storyteller, _soon.get_index())
		_storyteller.setup(DataLoader.new())
		_storyteller.offset_bottom = _soon.offset_bottom
		_storyteller.clock = clock
		# Mist Thread comes from the modes (Well, Echo, Titan), the rest from the campaign.
		_storyteller.source_requested.connect(func(currency: String) -> void:
			show_tab("events" if currency == "mist_thread" else "home"))
	_storyteller.show_state(player)
	_audio.attach_buttons(_storyteller)
	_storyteller.show()


func get_storyteller_screen() -> StorytellerScreen:
	return _storyteller


func get_mine() -> MineScreen:
	return _mine


func get_fishing() -> FishingScreen:
	return _fishing


func _open_fishing() -> void:
	if _fishing == null:
		_fishing = FishingScreen.new()
		add_child(_fishing)
		move_child(_fishing, _soon.get_index())
		_fishing.offset_bottom = _soon.offset_bottom
		_fishing.clock = clock
		_fishing.player_id = func() -> String: return account.player_id() if account else ""
		_fishing.setup(DataLoader.new())
		_fishing.back_requested.connect(show_tab.bind("events"))
		_audio.attach_buttons(_fishing)
	_fishing.show()
	_fishing.show_state(player)


func get_race() -> RaceScreen:
	return _race


func _open_race() -> void:
	if _race == null:
		_race = RaceScreen.new()
		add_child(_race)
		move_child(_race, _soon.get_index())
		_race.offset_bottom = _soon.offset_bottom
		_race.clock = clock
		_race.setup(DataLoader.new())
		_race.back_requested.connect(show_tab.bind("events"))
		_audio.attach_buttons(_race)
	_race.show()
	_race.show_state(player)


func get_challenge() -> ChallengeScreen:
	return _challenge


func _open_challenge() -> void:
	if _challenge == null:
		_challenge = ChallengeScreen.new()
		add_child(_challenge)
		move_child(_challenge, _soon.get_index())
		_challenge.offset_bottom = _soon.offset_bottom
		_challenge.clock = clock
		_challenge.setup(DataLoader.new())
		_challenge.back_requested.connect(show_tab.bind("events"))
		_challenge.place_requested.connect(show_challenge_placement)
		_audio.attach_buttons(_challenge)
	_challenge.show()
	_challenge.show_state(player)


func get_arena() -> ArenaScreen:
	return _arena_screen


## The Arena of the configured server; without one, every call says there is no network.
func _arena_session() -> ArenaSession:
	if arena_session == null:
		var config := SupabaseConfig.load_from() if account else {}
		var send := _send() if account else func(_method: int, _url: String,
				_headers: PackedStringArray, _body: String) -> Dictionary:
			return {"status": 0, "body": ""}
		var who := account if account \
				else PlayerAccount.new("", "", send, "user://net/offline_session.json")
		var api := ArenaApi.new(config.get("url", ""), config.get("anon_key", ""), who, send,
				_game_version(), ArenaApi.DEFAULT_PATH if account else "",
				server.now if server else clock)
		arena_session = ArenaSession.new(Arena.load_from(DataLoader.new()), api,
				ArenaSession.DEFAULT_PATH if account else "", server.now if server else clock)
	return arena_session


func _open_arena() -> void:
	if _arena_screen == null:
		_arena_screen = ArenaScreen.new()
		_arena_screen.setup(_arena_session(), DataLoader.new())
		add_child(_arena_screen)
		move_child(_arena_screen, _soon.get_index())
		_arena_screen.offset_bottom = _soon.offset_bottom
		_arena_screen.clock = clock
		_arena_screen.back_requested.connect(show_tab.bind("events"))
		_arena_screen.fight_requested.connect(show_arena_placement)
		_arena_screen.defense_requested.connect(show_arena_defense)
		_audio.attach_buttons(_arena_screen)
	_arena_screen.show()
	_arena_screen.show_state(player)


## Placement of the saved team against the offered defense.
func show_arena_placement(offer: Dictionary) -> void:
	_saving_team = false
	_target = ARENA_TARGET
	_arena_offer = offer
	var roster: Array[Dictionary] = []
	roster.assign(player.get_team())
	_open_placement(roster, false)


## Placement in save mode for the Arena defense.
func show_arena_defense() -> void:
	_saving_team = true
	_team_origin = ARENA_TARGET
	_target = ARENA_TARGET
	var roster: Array[Dictionary] = []
	var saved := player.get_arena_defense()
	roster.assign(saved if saved.size() == Arena.TEAM_SIZE else player.get_team())
	_open_placement(roster, false)


## Starts the fight on the server, fights it and shows it; nothing is counted when it cannot start.
func _fight_arena(team: Array[Dictionary]) -> void:
	if _arena_busy:
		return
	_arena_busy = true
	_placement.set_notice(tr("ui.arena.loading"))
	var before := PlayerState.from_dict(player.to_dict())
	var result := await _arena_session().fight(player, team, _arena_offer)
	_arena_busy = false
	# The player may have left while the server answered.
	if _target != ARENA_TARGET or not _placement.visible:
		return
	_placement.set_notice("")
	if not result["ok"]:
		match result["error"]:
			"team":
				_placement.set_notice(tr("ui.arena.team_needed"))
			"offline":
				_placement.set_notice(tr("ui.arena.offline"))
			"limit_reached", "fight_expired", "unknown_fight", "no_fight":
				show_tab(ARENA_TARGET)
			_:
				_placement.set_notice(tr("ui.arena.start_failed"))
		return
	var fought: Dictionary = result["fight"]
	_show_fight(fought["input"])
	_show_rewards(before, {"won": fought["won"], "hearts": fought.get("hearts", [])})
	var screen := _fight.get_result_screen()
	screen.offer_boss(tr("ui.arena.another"))
	screen.set_goal(tr("ui.arena.pending") if result["pending"] else tr("ui.arena.result_rating")
			% [result["rating"], "%+d" % result["delta"]])


func get_lost_echoes() -> LostEchoesScreen:
	return _lost


func _open_lost_echoes() -> void:
	if _lost == null:
		_lost = LostEchoesScreen.new()
		add_child(_lost)
		move_child(_lost, _soon.get_index())
		_lost.offset_bottom = _soon.offset_bottom
		_lost.clock = clock
		_lost.setup(DataLoader.new())
		_lost.back_requested.connect(show_tab.bind("events"))
		_lost.place_requested.connect(show_lost_echoes_placement)
		_audio.attach_buttons(_lost)
	_lost.show()
	_lost.show_state(player)


## Placement for the next floor of the lost echoes, with the saved team; the monsters the week
## forbids are greyed. `keep` keeps the board.
func show_lost_echoes_placement(keep := false) -> void:
	_saving_team = false
	keep = keep and _placement != null and _target == LOST_TARGET
	_target = LOST_TARGET
	var rules := LostEchoes.load_from(DataLoader.new())
	var week: String = rules.view(player, GameDay.of(clock.call()))["week"]
	var reasons := {}
	for id in player.get_monster_ids():
		var why := rules.banned(id, week)
		if why != "":
			reasons[id] = tr("ui.lost_echoes.%s" % why)
	var roster: Array[Dictionary] = []
	roster.assign(player.get_team())
	_open_placement(roster, keep, PackedStringArray(reasons.keys()))
	_placement.set_block_reasons(tr("ui.lost_echoes.banner")
			% tr(rules.modifier_of(week)["name_key"]), reasons)


## Fights the next floor with `team`; a team the week forbids stays on the placement.
func _fight_lost_echoes(team: Array[Dictionary]) -> void:
	var before := PlayerState.from_dict(player.to_dict())
	var rules := LostEchoes.load_from(DataLoader.new())
	var result := {}
	_save_together(func() -> void: result.merge(rules.fight(player, team, clock.call())))
	if not result["errors"].is_empty():
		var week: String = rules.view(player, GameDay.of(clock.call()))["week"]
		_placement.set_notice(tr("ui.lost_echoes.refused")
				% tr(rules.modifier_of(week)["name_key"]))
		return
	_lost_won = result["won"]
	_show_fight(result["input"])
	_show_rewards(before, result)
	if not _lost_won:
		_offer_refight()
	if _lost_won:
		var next: int = result["floor"] + 1
		_fight.get_result_screen().offer_well(
				"" if next > rules.floor_count() else tr("ui.result.next_floor") % next)


## Placement of the imposed team of today's challenge (E17-6), on the board as it was when `keep`.
func show_challenge_placement(keep := false) -> void:
	_saving_team = false
	keep = keep and _placement != null and _target == CHALLENGE_TARGET
	_target = CHALLENGE_TARGET
	var rules := Challenge.load_from(DataLoader.new())
	var day := GameDay.of(clock.call())
	var roster: Array[Dictionary] = []
	roster.assign(rules.default_placement(day))
	for unit in roster:
		unit["level"] = rules.of_day(day)["level"]
	_open_placement(roster, keep)


## Fights the challenge with `team`; a win pays through the core, retries are free.
func _fight_challenge(team: Array[Dictionary]) -> void:
	var before := PlayerState.from_dict(player.to_dict())
	var rules := Challenge.load_from(DataLoader.new())
	var result := {}
	_save_together(func() -> void: result.merge(rules.fight(player, team, clock.call())))
	if not result["errors"].is_empty():
		push_warning("challenge: %s" % "; ".join(result["errors"]))
		show_tab(CHALLENGE_TARGET)
		return
	_show_fight(result["input"])
	_show_rewards(before, result)
	if not result["won"]:
		_offer_refight()
	_fight.get_result_screen().set_goal(tr("ui.challenge.result") % [result["turns"],
			rules.of_day(result["day"])["target_turns"]] if result["won"] else tr("ui.challenge.failed"))


func get_garden() -> GardenScreen:
	return _garden


func _open_garden() -> void:
	if _garden == null:
		_garden = GardenScreen.new()
		add_child(_garden)
		move_child(_garden, _soon.get_index())
		_garden.offset_bottom = _soon.offset_bottom
		_garden.clock = clock
		_garden.setup(DataLoader.new())
		_garden.back_requested.connect(show_tab.bind("events"))
		_audio.attach_buttons(_garden)
	_garden.show()
	_garden.show_state(player)


func _open_mine() -> void:
	if _mine == null:
		_mine = MineScreen.new()
		add_child(_mine)
		move_child(_mine, _soon.get_index())
		_mine.offset_bottom = _soon.offset_bottom
		_mine.clock = clock
		_mine.setup(DataLoader.new())
		_mine.back_requested.connect(show_tab.bind("events"))
		_audio.attach_buttons(_mine)
	_mine.show()
	_mine.show_state(player)


func _open_well() -> void:
	if _well == null:
		_well = WELL_SCENE.instantiate()
		add_child(_well)
		move_child(_well, _soon.get_index())
		_well.offset_bottom = _soon.offset_bottom
		_well.clock = clock
		_well.setup(DataLoader.new())
		if server:
			_well.rank_source = server.reference_rank
		_well.fight_requested.connect(show_well_placement)
		_well.back_requested.connect(show_tab.bind("events"))
		_well.leaderboard_requested.connect(show_leaderboard.bind("well", "well"))
		_audio.attach_buttons(_well)
	_well.show()
	_well.show_state(player)


## Where a top-bar currency is earned (`HomeScreen.EARN_PLACES`).
func _open_earn_place(currency: String) -> void:
	# The relics screen asks for its own shop (#1031).
	if currency == "unique_relics":
		show_tab(currency)
		return
	match HomeScreen.EARN_PLACES.get(currency, "campaign" if currency == "souls" else ""):
		"campaign":
			show_campaign()
		"quests":
			show_dailies()
		"events":
			show_tab("events")


## Plays `lines` over whatever is shown, with the player's Storyteller and camp.
func _show_scene(lines: Array) -> void:
	var stage := _dialogue.get_stage()
	stage.look = player.get_appearance()
	stage.equipped = player.get_equipped()
	stage.house_frame = CampStages.load_from(DataLoader.new()).index_of(player.get_storyteller_rank())
	stage.stars_of = func(id: String) -> int:
		return player.get_monster(id).get("stars", 0) if player.owns(id) else 0
	_dialogue.show_scene(lines)
	_dialogue.move_to_front()
	_audio.attach_buttons(_dialogue)


## Once, for a player who had already passed levels of the rewritten chapter 1 (#879): a card at the
## camp offers its scenes again. True while the card is up.
func _offer_story_replay() -> bool:
	if _story_card and _story_card.visible:
		return true
	if not offer_story_replay or story_seen.is_seen(STORY_REVISION, "offered"):
		return false
	if player.get_level_stars(_campaign.level_ids()[0]) == 0:
		story_seen.mark_seen(STORY_REVISION, "offered")
		return false
	if not _home.visible or _dialogue.visible or _gains_up() or get_chest_popup() != null \
			or (tutorial and not tutorial.is_done()):
		return false
	if _story_card == null:
		_story_card = GamePopup.new()
		add_child(_story_card)
		_story_card.set_title(tr("ui.story.changed_title"))
		var line := GamePopup.make_line()
		line.text = tr("ui.story.changed")
		_story_card.add_content(line)
		_story_card.add_button(tr("ui.story.replay"), true).pressed.connect(answer_story_card.bind(true))
		_story_card.add_button(tr("ui.story.later")).pressed.connect(answer_story_card.bind(false))
		_audio.attach_buttons(_story_card)
	_story_card.show()
	_story_card.move_to_front()
	return true


## Plays the scenes now, or leaves them: either way they are in the Book and the card is gone.
func answer_story_card(play: bool) -> void:
	if _story_card == null or not _story_card.visible:
		return
	_story_card.hide()
	story_seen.mark_seen(STORY_REVISION, "offered")
	var found := _dialogues.catch_up(_campaign.level_ids(),
			func(id: String) -> bool: return player.get_level_stars(id) > 0)
	for entry: Array in found["read"]:
		story_seen.mark_seen(entry[0], entry[1])
	if play:
		_show_scene(found["steps"])


func get_story_card() -> GamePopup:
	return _story_card


## Kept for a later scene (C3 §15); never a reward or a loss.
func _record_story_choice(scene_id: String, answer: int) -> void:
	_save_together(func() -> void: player.record_story_choice(scene_id, answer, clock.call()))


## What "Ce que je sais" (#880) holds now. A scene counts once read, or once its level is won
## (another device keeps no read marks).
func _notebook_content() -> Dictionary:
	var chapters_done := _campaign.chapters_done(player)
	var known := _notebook.questions(func(level_id: String, moment: String) -> bool:
			return story_seen.is_seen(level_id, moment) or player.get_level_stars(level_id) > 0)
	var lines := _notebook.page_lines(player.owns, chapters_done)
	var content := {"open": Notebook.is_open(chapters_done), "questions": known, "lines": lines,
			"news": false}
	content["news"] = content["open"] and Array(Notebook.news_ids(known, lines)).any(
			func(id: String) -> bool: return not story_seen.is_seen(NOTEBOOK_NEWS, id))
	return content


func _read_notebook_news() -> void:
	var content := _notebook_content()
	for id in Notebook.news_ids(content["questions"], content["lines"]):
		story_seen.mark_seen(NOTEBOOK_NEWS, id)
	_home.set_book_news(false)


## Back after a week or more: the next scene starts with a line of summary (#880).
func _mark_story_recap() -> void:
	if last_seen.at > 0 and clock.call() - last_seen.at >= _recap_after:
		story_seen.mark_seen(STORY_RECAP, "due")


## `lines`, after the summary line when one is due and a question has its answer.
func _with_recap(lines: Array) -> Array:
	if not story_seen.is_seen(STORY_RECAP, "due"):
		return lines
	story_seen.forget(STORY_RECAP, "due")
	var id := Notebook.last_answered(_notebook_content()["questions"])
	if id == "":
		return lines
	var recap := {"speaker": Dialogues.STORYTELLER, "speaker_key": "speaker.storyteller.name",
			"text_key": "question.%s.recap" % id, "scene": STORY_RECAP, "backdrop": "black"}
	return [recap] + lines


## A scene read again from the Book, over it.
func _reread_story(lines: Array) -> void:
	_show_scene(lines)


## Plays the story lines of a level's `moments`, in order and as one scene, over whatever is shown.
func _play_story(level_id: String, moments: Array[String]) -> void:
	var lines := []
	for moment in moments:
		# Once: a lost try, a replay or a sweep never plays it again.
		if story_seen.is_seen(level_id, moment):
			continue
		var scene := _dialogues.scene(level_id, moment)
		if not scene.is_empty():
			story_seen.mark_seen(level_id, moment)
			lines.append_array(_dialogues.steps(level_id, moment))
	if lines.is_empty():
		return
	_show_scene(_with_recap(lines))
	# The story of chapter 1 ends at the camp, the rewards already seen (#879).
	if level_id == STORY_ENDS_AT_CAMP and moments == Dialogues.AFTER_WIN:
		_dialogue.finished.connect(show_home, CONNECT_ONE_SHOT)


func _is_boss_target() -> bool:
	return _target in [BossScreen.ECHO, BossScreen.TITAN]


func _open_boss(boss: String) -> void:
	if _boss == null:
		_boss = BOSS_SCENE.instantiate()
		add_child(_boss)
		move_child(_boss, _soon.get_index())
		_boss.offset_bottom = _soon.offset_bottom
		_boss.clock = clock
		_boss.setup(DataLoader.new())
		_boss.fight_requested.connect(show_boss_placement)
		_boss.back_requested.connect(show_tab.bind("events"))
		_boss.leaderboard_requested.connect(func() -> void:
			var shown := _boss.get_boss_shown()
			show_leaderboard("echo" if shown == BossScreen.ECHO else "titan_free", shown))
		_boss.set_claiming(_claiming_ranks)
		_audio.attach_buttons(_boss)
	_boss.show_boss(boss)
	_boss.show()
	_boss.show_state(player)
	if not _unshown_ranks.is_empty():
		_boss.show_rewards(_unshown_ranks)
		_unshown_ranks.clear()
	_claim_ranks()


func _open_market() -> void:
	if _market == null:
		_market = MarketScreen.new()
		add_child(_market)
		move_child(_market, _soon.get_index())
		_market.offset_bottom = _soon.offset_bottom
		_market.setup(DataLoader.new())
		_market.screen_requested.connect(show_tab)
		_audio.attach_buttons(_market)
	_market.show_state(player)
	_market.show()


func _open_catch_up() -> void:
	if _catch_up == null:
		_catch_up = CatchUpScreen.new()
		add_child(_catch_up)
		move_child(_catch_up, _soon.get_index())
		_catch_up.offset_bottom = _soon.offset_bottom
		_catch_up.clock = clock
		_catch_up.setup(DataLoader.new())
		_catch_up.back_requested.connect(show_tab.bind("shop"))
		_audio.attach_buttons(_catch_up)
	_catch_up.show_state(player)
	_catch_up.show()


func _open_unique_shop() -> void:
	if _unique_shop == null:
		_unique_shop = UniqueShopScreen.new()
		add_child(_unique_shop)
		move_child(_unique_shop, _soon.get_index())
		_unique_shop.offset_bottom = _soon.offset_bottom
		_unique_shop.clock = clock
		_unique_shop.setup(DataLoader.new())
		_unique_shop.back_requested.connect(show_tab.bind("shop"))
		_audio.attach_buttons(_unique_shop)
	_unique_shop.show_state(player)
	_unique_shop.show()


func _open_events() -> void:
	if _events == null:
		_events = EventsScreen.new()
		add_child(_events)
		move_child(_events, _soon.get_index())
		_events.offset_bottom = _soon.offset_bottom
		_events.clock = clock
		_events.setup(DataLoader.new())
		_events.screen_requested.connect(show_tab)
		_events.rank_requested.connect(open_rank_sheet)
		_events.level_requested.connect(_open_hunt_level)
		_audio.attach_buttons(_events)
	_events.show_state(player)
	_events.show()
	_tell_arena()


## The Arena card, once the server has answered.
func _tell_arena() -> void:
	var session := _arena_session()
	var answer := await session.sync(player)
	if answer["ok"]:
		var rating := int(answer["me"].get("rating", session.rules().start_rating()))
		_events.arena_grade = session.rules().grade_of(rating)
		_events.arena_line = tr("ui.events.arena_standing") % [rating,
				int(answer["me"].get("fights_left", 0)), session.rules().fights_per_day()]
	else:
		_events.arena_line = tr("ui.events.arena_offline" if answer["error"] == "offline"
				else "ui.events.arena_closed")
	_events.show_state(player)


## The campaign map on the level of the weekly hunt, its panel open.
func _open_hunt_level(level_id: String) -> void:
	show_campaign()
	_campaign_screen.show_region(Campaign.load_from(DataLoader.new()).level(level_id)["region"])
	_campaign_screen.open_level(level_id)


## Says what the chest of a day before gave, left closed (#779): on Home or the quests only, once
## nothing else is up.
func _offer_chest() -> void:
	if _chest_given.is_empty() or not _started or get_chest_popup() != null \
			or not (_home.visible or (_dailies and _dailies.visible)) or _fight != null \
			or _dialogue.visible or _gains_up() or %UpdatePopup.visible \
			or (_name_popup and _name_popup.visible) or _is_account_popup_shown() \
			or _is_cloud_prompt_shown() or (_letter and _letter.visible) \
			or (_book and _book.visible) or (_profile_screen and _profile_screen.visible) \
			or (tutorial and not tutorial.is_done()) or (_intro and _intro.is_playing()):
		return
	var given := _chest_given
	var popup := GamePopup.new()
	popup.set_title(tr("ui.dailies.chest_given"))
	var rewards := CostLabel.new()
	rewards.show_cost(tr("ui.dailies.chest_rewards")
			% [given["scales"], given["awakening_shards"], given["cloth"]])
	popup.add_content(rewards)
	popup.add_button(tr("ui.dailies.chest_ok"), true).pressed.connect(_close_chest_popup)
	_chest_popup = popup
	add_child(popup)
	_audio.attach_buttons(popup)


## Read: what waited behind it comes next.
func _close_chest_popup() -> void:
	_chest_popup.queue_free()
	_chest_popup = null
	_chest_given = {}
	if _home.visible:
		_offer_cloud()
		_offer_account_reminder()
		_offer_name()
		_offer_letter()


## The "chest of yesterday" popup, null when none shows.
func get_chest_popup() -> GamePopup:
	return _chest_popup if is_instance_valid(_chest_popup) else null


## Draws the day's quests; the screen is built here, hidden.
func _open_day() -> void:
	if _dailies == null:
		_dailies = DAILIES_SCENE.instantiate()
		_dailies.hide()
		add_child(_dailies)
		move_child(_dailies, _soon.get_index())
		_dailies.offset_bottom = _soon.offset_bottom
		_dailies.clock = clock
		_dailies.setup(DataLoader.new())
		_dailies.back_requested.connect(show_home)
		_fade_when_shown(_dailies)
		_audio.attach_buttons(_dailies)
	var given := {}
	_save_together(func() -> void: given.merge(_dailies.open_day(player)))
	_dailies.show_state(player)
	if not given.is_empty():
		_chest_given = given


## The ground of the placement is the one of the fight to come.
func _set_placement_place() -> void:
	if _is_boss_target():
		var week := Echo.load_from(DataLoader.new()).of_day(GameDay.of(clock.call())) if _target == BossScreen.ECHO else {}
		_placement.set_place(_target, week.get("element", ""))
	elif _target in [WELL_TARGET, CHALLENGE_TARGET, LOST_TARGET, ARENA_TARGET]:
		_placement.set_place(WELL_TARGET)
	elif not _campaign.level(_target).is_empty():
		_placement.set_place(_campaign.level(_target)["region"])


## The team of the fight to come in its places, each unit with its `level`; [] if none is known.
func _placement_enemies() -> Array:
	var loader := DataLoader.new()
	var day := GameDay.of(clock.call())
	var units: Array = []
	var level := 0
	if _is_boss_target():
		var boss: Dictionary = Echo.load_from(loader).of_day(day) if _target == BossScreen.ECHO \
				else Titan.load_from(loader).of_day(day)
		return [] if boss.is_empty() else [{"monster_id": boss["boss_id"], "row": 0, "col": 1,
				"level": boss["level"]}]
	if _target == ARENA_TARGET:
		var defense: Variant = Arena.whole(_arena_offer.get("defense"))
		return defense if defense is Array else []
	var data := {}
	if _target == WELL_TARGET:
		data = Well.load_from(loader).get_floor(_well.next_floor())
	elif _target == CHALLENGE_TARGET:
		data = Challenge.load_from(loader).of_day(day)
	elif _target == LOST_TARGET:
		var rules := LostEchoes.load_from(loader)
		data = rules.floor_at(int(rules.view(player, day).get("floor", 0)) + 1)
	elif _campaign:
		data = _campaign.level(_target)
	for spec: Dictionary in data.get("enemies", []):
		var unit := spec.duplicate()
		unit["level"] = data["enemy_level"]
		units.append(unit)
	return units


## Places `roster` on a new board, or shows the board as it was when `keep`.
func _open_placement(roster: Array[Dictionary], keep: bool,
		exhausted := PackedStringArray()) -> void:
	_close_fight()
	if _placement == null:
		_placement = PLACEMENT_SCENE.instantiate()
		add_child(_placement)
		_placement.team_confirmed.connect(_on_team_confirmed)
		_placement.back_requested.connect(_leave_placement)
		_placement.saved_team_changed.connect(_on_saved_team_changed)
		_build_team_level()
		_fade_when_shown(_placement)
	_team_level.close()
	_placement.set_level_shown(_target != CHALLENGE_TARGET)
	# A kept board keeps its cells and orders only: the rest comes from the player state (#903).
	if keep:
		roster = _placement.board.to_team()
	# The challenge's team and levels are imposed.
	if _target != CHALLENGE_TARGET:
		# A saved team may carry the levels of the day it was saved (#919): the player state rules,
		# except for the prototype fight, which has its own.
		var own_levels := not keep and _target == "" and not _saving_team
		for unit in roster:
			var owned := player.get_monster(unit.get("monster_id", ""))
			if not owned.is_empty() and not (own_levels and unit.has("level")):
				unit["level"] = owned["level"]
	# The owned monsters outside the roster fill the "+" cells, and Auto ranks them by power.
	var in_roster := PackedStringArray(roster.map(
			func(unit: Dictionary) -> String: return unit.get("monster_id", "")))
	var others: Array[Dictionary] = []
	# The challenge's team is imposed: none of the player's monsters.
	var owned_ids := PackedStringArray() if _target == CHALLENGE_TARGET else player.get_monster_ids()
	var powers := _powers_of(owned_ids)
	var stats := _stats_of(owned_ids)
	for id in owned_ids:
		if not id in in_roster:
			others.append({"monster_id": id, "level": player.get_monster(id)["level"]})
	_placement.setup(roster, FightScreen.load_elements(), exhausted, others, powers, stats)
	_set_placement_place()
	_placement.set_enemies([] if _saving_team else _placement_enemies())
	_placement.set_save_mode(_saving_team)
	_placement.set_saved_teams(player.get_saved_teams(), _target != CHALLENGE_TARGET)
	_placement.set_team_title(tr("ui.placement.team_%s" % _target)
			if _is_boss_target() and not _saving_team else "")
	if _target == CHALLENGE_TARGET:
		_placement.set_team_title(tr("ui.challenge.locked"))
	if _target == ARENA_TARGET:
		_placement.set_team_title(tr("ui.arena.defense" if _saving_team
				else "ui.arena.team_title"))
	_audio.attach_buttons(_placement)
	_hide_tabs()
	if _boss:
		_boss.hide()
	if _campaign_screen:
		_campaign_screen.hide()
	_placement.show()
	_audio.play_music(&"menu")


func _powers_of(ids: PackedStringArray) -> Dictionary:
	var powers := {}
	for id in ids:
		powers[id] = _insight.power(player, id)
	return powers


func _stats_of(ids: PackedStringArray) -> Dictionary:
	var stats := {}
	for id in ids:
		var combat := _insight.stats(player, id)
		stats[id] = {"hp": combat.hp, "atk": combat.atk, "def": combat.def, "spd": combat.spd}
	return stats


## "Monter l'équipe" (#898): its sheet over the placement, the dot of its button.
func _build_team_level() -> void:
	var rules := TeamLeveling.load_from(DataLoader.new())
	_team_level = TeamLevelSheet.new()
	_team_level.clock = clock
	if server:
		_team_level.cap_source = server.level_cap
	_placement.add_child(_team_level)
	_team_level.setup(rules, MonsterCatalog.load_from(DataLoader.new()))
	_placement.can_level = func(ids: Array) -> bool:
		return rules.can_level(player, ids, _level_cap())
	_placement.team_level_requested.connect(func(ids: Array) -> void: _team_level.open(player, ids))
	_team_level.leveled.connect(_on_team_leveled)


func _on_team_leveled() -> void:
	var levels := {}
	for id in player.get_monster_ids():
		levels[id] = player.get_monster(id)["level"]
	_placement.refresh_levels(levels, _powers_of(player.get_monster_ids()),
			_stats_of(player.get_monster_ids()))
	_refresh_badges()


func get_team_level() -> TeamLevelSheet:
	return _team_level


func _on_saved_team_changed(slot: int, team_name: String, units: Array) -> void:
	_save_together(func() -> void: player.set_saved_team(slot, team_name, units, clock.call()))
	_placement.set_saved_teams(player.get_saved_teams())


func _on_team_confirmed(team: Array[Dictionary]) -> void:
	if _saving_team and _target == ARENA_TARGET:
		_save_together(func() -> void: player.set_arena_defense(team, clock.call()))
		_saving_team = false
		# The screen sends it as it opens.
		show_tab(ARENA_TARGET)
		return
	if _target == ARENA_TARGET:
		_fight_arena(team)
		return
	if _saving_team:
		_save_together(func() -> void: player.set_team(team, clock.call()))
		_saving_team = false
		show_tab(_team_origin)
		return
	if _target == "":
		start_fight(team)
		return
	if _target == CHALLENGE_TARGET:
		_fight_challenge(team)
		return
	if _target == LOST_TARGET:
		_fight_lost_echoes(team)
		return
	var before := PlayerState.from_dict(player.to_dict())
	if _target == WELL_TARGET:
		var floor_result := _well.fight(team)
		if floor_result["errors"].is_empty():
			_submit(floor_result)
			_floor_cleared = floor_result["won"]
			_show_fight(floor_result["input"])
			_show_rewards(before, floor_result)
			if _floor_cleared:
				_offer_next_floor()
			else:
				_fight.get_result_screen().offer_well("")
				_offer_refight(true)
				_offer_level_retry(team, floor_result["input"])
		else:
			push_warning("well: %s" % "; ".join(floor_result["errors"]))
			show_tab("well")
		return
	if _is_boss_target():
		var tired := _boss.exhausted() if _target == BossScreen.TITAN else PackedStringArray()
		var attempt := _boss.fight(_target, team)
		if attempt["errors"].is_empty():
			ModeTeam.remember(player, _target, team, tired, clock.call())
			_submit(attempt)
			_show_fight(attempt["input"])
			_show_rewards(before, attempt)
			_offer_retry(_target)
		else:
			push_warning("%s: %s" % [_target, "; ".join(attempt["errors"])])
			show_tab(_target)
		return
	var unwon := player.get_level_stars(_target) == 0
	var three_stars := player.get_level_stars(_target) >= Campaign.STARS_MAX
	var result := _campaign_screen.fight(_target, team)
	if result["errors"].is_empty():
		_show_fight(result["input"])
		# After the fight screen: closing the previous one ends a run.
		if _auto_wanted and not unwon:
			_auto.begin(_target, team)
		_auto_wanted = false
		_show_rewards(before, result)
		var running := _auto.is_on()
		var entries := _reward_summary.of(before, player, result)
		if running:
			_after_auto_fight(entries, result["stars"] > 0)
		if running or three_stars:
			_open_auto_badge(team, entries, result["stars"] > 0, running, three_stars)
		if unwon and result["stars"] > 0:
			_won_level = _target
		if result["stars"] > 0:
			_offer_next(_target)
			# A region Titan beaten for the first time raises the level cap (#890).
			var cap := _insight.level_cap(player, _level_cap())
			if cap > _insight.level_cap(before, _level_cap()):
				_fight.get_result_screen().set_goal(tr("ui.level_cap.result") % cap)
		else:
			_show_defeat(_target, team, result)
	else:
		push_warning("campaign: %s" % "; ".join(result["errors"]))
		_leave_level_placement()


## Trial of the hand-fired ultimates (Jarod, 30/12): the team against the current level. Gives
## nothing, costs nothing, changes no save.
func play_trial() -> void:
	var level := _campaign.current_level(player)
	if level == "":
		level = _campaign.level_ids()[-1]
	var input := _campaign.combat_input(level, player, clock.call())
	_target = TRIAL_TARGET
	_show_fight(input)
	if _target == TRIAL_TARGET and _fight:
		_fight.get_result_screen().set_goal(tr("ui.trial.result"))


func _show_fight(input: Dictionary) -> void:
	_close_fight()
	_fight = FIGHT_SCENE.instantiate()
	add_child(_fight)
	_to_map = false
	_fight.leave_requested.connect(_leave_result)
	_fight.pause_opening.connect(_report.snap)
	_fight.report_requested.connect(_report.open)
	_fight.get_pause_popup().set_report_shown(reports != null)
	_fight.home_requested.connect(show_home)
	_fight.next_requested.connect(_play_next)
	_fight.edit_team_requested.connect(_edit_team)
	_audio.attach_buttons(_fight)
	if _in_veille():
		_fight.hide()
		move_child(_veille, -1)
	_fight.set_quit_confirmation(_is_boss_target())
	_hide_tabs()
	if _placement:
		_placement.hide()
	var elements := FightScreen.load_elements()
	_set_fight_place(input, elements)
	_fight.get_replay().quiet_moments = _auto.is_on()
	# The fight is already credited: what it added to the duos seen is new.
	var seen := player.get_duos_seen() if player else []
	_fight.get_replay().new_duos = seen.filter(
			func(id: String) -> bool: return not id in _duos_told)
	_duos_told = seen
	var engine := FightScreen.load_engine()
	if _target == TRIAL_TARGET:
		_fight.play_by_hand(engine)
	if not _fight.start(input, engine, elements):
		_edit_team()


## The scenery of the fight: the region of the level, the Well, or the Echo or Titan tinted by the
## element of its boss.
func _set_fight_place(input: Dictionary, elements: Dictionary) -> void:
	_audio.play_music(_fight_track())
	if _target in ["", CHALLENGE_TARGET, LOST_TARGET, ARENA_TARGET, TRIAL_TARGET]:
		return
	if _is_boss_target():
		_fight.set_place(_target, elements.get(input["teams"]["enemy"][0]["monster_id"], ""))
	elif _target == WELL_TARGET:
		_fight.set_place(WELL_TARGET)
	else:
		_fight.set_place(_campaign.level(_target)["region"])


## The music of the fight to come: the region of the level, the boss track for the Titan, the Echo
## and the Guardians, the common fight track elsewhere.
func _fight_track() -> StringName:
	if _is_boss_target():
		return &"boss"
	var level := _campaign.level(_target) if _target else {}
	if level.is_empty():
		return &"combat"
	return &"boss" if level["guardian"] else StringName(level["region"])


## Queues the score of a ranked fight, if it gave one. Left running: the fight does not wait for
## the network.
func _submit(result: Dictionary) -> void:
	if scores and not result["submission"].is_empty():
		scores.submit(result["submission"])


## Puts what the fight gave on its result screen.
func _show_rewards(before: PlayerState, result: Dictionary) -> void:
	if _fight:
		var screen := _fight.get_result_screen()
		screen.set_rewards(_reward_summary.of(before, player, result))
		screen.set_heart_gain(Friendship.best_of(result.get("hearts", [])))


## A lost fight that costs nothing to try again: "Réessayer" on its result. Its seed is fixed, so
## it opens the placement: the same team would replay the same defeat.
func _offer_refight(leave := false) -> void:
	var screen := _fight.get_result_screen()
	screen.offer_retry(leave)
	screen.retry_requested.connect(_edit_team)


## A lost level shows the power gap and what to do about it (`DefeatTips`).
func _show_defeat(level_id: String, team: Array, result: Dictionary) -> void:
	if _defeat_tips == null:
		_defeat_tips = DefeatTips.load_from(DataLoader.new())
	var level: Dictionary = _campaign.level(level_id)
	var info := _defeat_tips.power(player, result["input"])
	info["line"] = tr("ui.defeat.level_line") % [level["number"],
			tr(Campaign.region_key(level["region"], true)), roundi(result["log"]["events"][-1]["t"])]
	info["life"] = FightSummary.enemy_life_left(result["log"])
	var tips := _defeat_tips.tips(player, result["input"], _level_cap())
	# The team card says it better than a tip for one monster (#916).
	if _level_retry_plan(team)["count"] > 0:
		tips = tips.filter(func(tip: Dictionary) -> bool:
			return not tip["kind"] in [DefeatTips.LEVEL, DefeatTips.TRAIN])
	info["tips"] = tips.slice(0, 1 if _level_retry_plan(team)["count"] > 0 else 2).map(_tip_entry)
	var screen := _fight.get_result_screen()
	screen.set_defeat(info)
	screen.retry_requested.connect(func() -> void: _on_team_confirmed(team))
	screen.tip_requested.connect(_follow_tip)
	_offer_level_retry(team, result["input"])


## Levels the five who fought as far as Souls and gold pay, and fights the same fight again with
## the same places (#916). Nothing to pay: the result stays as it is.
func _offer_level_retry(team: Array, input: Dictionary) -> void:
	var plan := _level_retry_plan(team)
	if plan["count"] == 0:
		return
	if _defeat_tips == null:
		_defeat_tips = DefeatTips.load_from(DataLoader.new())
	var info := _defeat_tips.power(player, input)
	info["plan"] = plan
	info["elements"] = FightScreen.load_elements()
	info["short"] = DefeatTips.still_short(plan["power_after"], info["recommended"])
	var screen := _fight.get_result_screen()
	screen.offer_level_retry(info)
	screen.level_retry_requested.connect(func() -> void:
		var paid := _level_retry_plan(team)
		var errors: PackedStringArray = _team_leveling.apply(player, paid, _level_cap(),
				clock.call())
		if not errors.is_empty():
			push_warning("level and retry: %s" % "; ".join(errors))
			_edit_team()
			return
		_refresh_badges()
		screen.show_level_up(paid["power_before"], paid["power_after"]))
	screen.level_retry_shown.connect(func() -> void: _on_team_confirmed(team))


func _level_retry_plan(team: Array) -> Dictionary:
	if _team_leveling == null:
		_team_leveling = TeamLeveling.load_from(DataLoader.new())
	var ids := team.map(func(unit: Dictionary) -> String: return unit["monster_id"])
	return _team_leveling.plan(player, ids, TeamLeveling.MAX, _level_cap())


func _tip_entry(tip: Dictionary) -> Dictionary:
	match tip["kind"]:
		DefeatTips.LEVEL:
			tip["text"] = tr("ui.defeat.tip_level") % [tr("monster.%s.name" % tip["monster_id"]),
					tip["level"]]
			tip["icon"] = "currency_souls"
			tip["sub"] = tr("ui.defeat.sub_level")
		DefeatTips.CRAFT:
			tip["text"] = tr("ui.defeat.tip_craft") % tr("gear.%s.name" % tip["model"])
			tip["icon"] = "currency_cloth"
			tip["sub"] = tr("ui.defeat.sub_craft")
		DefeatTips.TRAIN:
			tip["text"] = tr("ui.defeat.tip_level") % [tr("monster.%s.name" % tip["monster_id"]),
					tip["level"]]
			tip["icon"] = "currency_souls"
			tip["sub"] = tr("ui.defeat.sub_train")
		DefeatTips.FRONT:
			tip["text"] = tr("ui.defeat.tip_front")
			tip["icon"] = "nav_team"
			tip["sub"] = tr("ui.defeat.sub_front")
		DefeatTips.REPLAY:
			tip["text"] = tr("ui.defeat.tip_replay")
			tip["icon"] = "mode_campaign"
			tip["sub"] = tr("ui.defeat.sub_replay")
		_:
			tip["text"] = tr("ui.defeat.tip_element") % [tr("monster.%s.name" % tip["monster_id"]),
					tr("element.%s.name" % tip["element"])]
			tip["icon"] = "nav_team"
	return tip


func _follow_tip(tip: Dictionary) -> void:
	match tip["kind"]:
		DefeatTips.LEVEL, DefeatTips.TRAIN:
			show_tab("grimoire")
			_grimoire.open_upgrade(tip["monster_id"])
		DefeatTips.CRAFT:
			show_tab("storyteller")
			_storyteller.open_atelier()
		DefeatTips.REPLAY:
			show_campaign()
		_:
			_edit_team()


## The result of a won campaign level offers the next one and the map.
func _offer_next(level_id: String) -> void:
	var next := _campaign.next_level(level_id, player)
	var label := "" if next == "" \
			else tr("ui.result.next_level") % _campaign.level(next)["number"]
	_to_map = true
	_fight.get_result_screen().offer_campaign(label)
	_show_chapter(_campaign.level(level_id)["region"])


## The progress of the chapter of `region`, nothing once finished.
func _show_chapter(region: String) -> void:
	var left := _campaign.levels_left(region, player)
	if left == 0:
		return
	var total := Array(_campaign.level_ids()).filter(
			func(id: String) -> bool: return _campaign.level(id)["region"] == region).size()
	_fight.get_result_screen().set_progress(_campaign.regions().find(region) + 1, total - left,
			total)


## The result of a cleared Well floor offers the next one and the way back to the Well.
func _offer_next_floor() -> void:
	var next := _well.next_floor()
	var label := "" if next == 0 else tr("ui.result.next_floor") % next
	_fight.get_result_screen().offer_well(label)


## The result of a Titan or Echo attempt offers another one while attempts are left.
func _offer_retry(boss: String) -> void:
	var left := _boss.attempts_left(boss)
	var label := ""
	if left > 0:
		label = tr("ui.result.retry_one") if left == 1 else tr("ui.result.retry") % left
	_fight.get_result_screen().offer_boss(label)


## The second button of a result: the Well or the map after a win there, else home.
func _leave_result() -> void:
	if _target == TRIAL_TARGET:
		_target = ""
		show_home()
		return
	if _is_boss_target():
		show_tab("events")
		return
	if _target in [CHALLENGE_TARGET, LOST_TARGET, ARENA_TARGET]:
		show_tab(_target)
		return
	if _target == WELL_TARGET and _floor_cleared:
		show_tab("well")
		return
	if not _to_map:
		show_home()
		return
	var region: String = _campaign.level(_target)["region"]
	show_campaign()
	_campaign_screen.show_region(region)


## The placement of the level after the one just won, of the next Well floor with the same board, or
## of another attempt against the boss.
func _play_next() -> void:
	if _target == TRIAL_TARGET:
		_leave_result()
		return
	if _is_boss_target():
		show_boss_placement(_target)
		return
	if _target == WELL_TARGET:
		show_well_placement()
		return
	if _target == LOST_TARGET:
		show_lost_echoes_placement(true)
		return
	if _target == ARENA_TARGET:
		show_tab(ARENA_TARGET)
		await _arena_screen.show_opponents()
		return
	var next := _campaign.next_level(_target, player)
	if next != "":
		show_level_placement(next)


## From a fight back to its placement.
func _edit_team() -> void:
	if _target == TRIAL_TARGET:
		_leave_result()
		return
	if _target == ARENA_TARGET:
		# The fight is counted: there is no other placement of it.
		show_tab(ARENA_TARGET)
	elif _target == "":
		show_placement()
	elif _target == CHALLENGE_TARGET:
		show_challenge_placement(true)
	elif _target == LOST_TARGET:
		# A cleared floor leads back to the tower.
		if _lost_won:
			_lost_won = false
			show_tab(LOST_TARGET)
		else:
			show_lost_echoes_placement(true)
	elif _is_boss_target():
		show_tab(_target)
	elif _target != WELL_TARGET:
		show_level_placement(_target)
	elif _floor_cleared:
		show_tab("well")
	else:
		show_well_placement()


## From a placement back to where it was opened from: nothing is spent.
func _leave_placement() -> void:
	if _saving_team:
		_saving_team = false
		show_tab(_team_origin)
	elif _target == WELL_TARGET:
		show_tab("well")
	elif _is_boss_target() or _target in [CHALLENGE_TARGET, LOST_TARGET, ARENA_TARGET]:
		show_tab(_target)
	elif _target != "":
		_leave_level_placement()
	else:
		show_home()


## From a level's placement back to the map, its panel open.
func _leave_level_placement() -> void:
	var level_id := _target
	show_campaign()
	_campaign_screen.show_region(_campaign.level(level_id)["region"])
	_campaign_screen.open_level(level_id)


func _hide_tabs() -> void:
	if _storyteller:
		_storyteller.hide()
	if _catch_up:
		_catch_up.hide()
	if _unique_shop:
		_unique_shop.hide()
	if _events:
		_events.hide()
	if _market:
		_market.hide()
	if _leaderboard:
		_leaderboard.hide()
	if _boss:
		_boss.hide()
	if _grimoire:
		_grimoire.hide()
	if _well:
		_well.hide()
	if _mine:
		_mine.hide()
	if _garden:
		_garden.hide()
	if _fishing:
		_fishing.hide()
	if _challenge:
		_challenge.hide()
	if _race:
		_race.hide()
	if _lost:
		_lost.hide()
	if _arena_screen:
		_arena_screen.hide()
	if _dailies:
		_dailies.hide()
	_home.hide()
	_nav.hide()


func _close_fight() -> void:
	if not _auto_restarting:
		_auto.stop()
	if _fight == null:
		return
	remove_child(_fight)
	_fight.queue_free()
	_fight = null
	# The auto mode never skips a scene: it waits until the player is back (#878).
	if _won_level != "" and not _auto.is_on() and not _auto_wanted:
		var level_id := _won_level
		_won_level = ""
		_play_story(level_id, Dialogues.AFTER_WIN)


## First launch of a new player: the intro video, once, over the tutorial. Other players never see it
## on their own (the Book replays it).
func _start_intro() -> void:
	if intro_seen == null or intro_seen.is_seen():
		return
	if player.get_level_stars(_campaign.level_ids()[0]) > 0:
		intro_seen.mark_seen()
		return
	_opening = true
	play_intro()


## Plays the intro video over everything and marks it seen; the music waits for its end.
func play_intro() -> void:
	if _intro == null:
		_intro = IntroPlayer.new()
		_intro.finished.connect(_on_intro_finished)
		add_child(_intro)
		_audio.attach_buttons(_intro)
	_audio.pause_music(true)
	_intro.play(_audio.settings.sound)


func get_intro() -> IntroPlayer:
	return _intro


func _on_intro_finished() -> void:
	_audio.pause_music(false)
	if intro_seen:
		intro_seen.mark_seen()
	# Seen or skipped, the story starts at once and leads to the first fight.
	if _opening:
		_opening = false
		show_campaign()
		show_level_placement(_campaign.level_ids()[0])
