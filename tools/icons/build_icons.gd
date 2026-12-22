extends SceneTree
## Draws the interface icons (E10-1) from the 12×12 masks below into 16 px (padded) and 24 px (×2)
## PNGs: godot --headless -s res://tools/icons/build_icons.gd
## A mask letter is a color of Endesga 32 (COLORS); "." is transparent. A dark outline is added.

const OUTPUT := "res://assets/sprites/ui/icons/%s_%d.png"
const SIZE := 12
## Approved art drawn pixel by pixel (#712), used as is: {palette, transparent, sprites}. A sprite
## named `<icon>_<size>` is one interface icon; a list of frames becomes a horizontal strip.
const HAND_ART := "res://tools/icons/home_art.json"
const HAND_ICONS: Array[String] = ["menu_help"]
const STRIP_OUTPUT := "res://assets/sprites/%s.png"
const OUTLINE := Color("181425")
const COLORS := {
	"w": Color("c0cbdc"), "g": Color("8b9bb4"), "m": Color("5a6988"), "d": Color("3a4466"),
	"o": Color("f77622"), "y": Color("fee761"), "s": Color("e4a672"), "c": Color("c28569"),
	"p": Color("ead4aa"), "r": Color("a22633"), "R": Color("ff0044"), "b": Color("124e89"),
	"K": Color("181425"), "G": Color("3e8948"), "v": Color("68386c"), "k": Color("733e39"), "n": Color("265c42"),
}
const ICONS := {
	"role_guardian": ["............", ".wwwwwwwwww.", ".wggggggggw.", ".wgggssgggw.", ".wgggssgggw.",
		".wgssssssgw.", ".wgggssgggw.", "..wggssggw..", "..wggggggw..", "...wggggw...",
		"....wwww....", "............"],
	"role_blade": ["..........ww", ".........www", "........wwwg", ".......wwwg.", "......wwwg..",
		".s...wwwg...", ".ss.wwwg....", "..sswwg.....", "...ssg......", "..kkss......",
		".kk..ss.....", "kk.........."],
	"role_arcanist": [".....y......", ".....y......", "..y.yyy.y...", "...yyyyy....",
		".yyyywyyyy..", "...yyyyy....", "..y.yyy.y...", ".....yc.....", ".....ycc....",
		"......cc....", ".......cc...", "........cc.."],
	"role_support": ["............", "....GGGG....", "....GwwG....", "....GwwG....",
		".GGGGwwGGGG.", ".GwwwwwwwwG.", ".GwwwwwwwwG.", ".GGGGwwGGGG.", "....GwwG....",
		"....GwwG....", "....GGGG....", "............"],
	"role_binder": ["..ggg.......", ".g...g......", ".g...g......", ".g...ggg....", "..ggg...g...",
		"....g...g...", "....g...ggg.", ".....ggg...g", ".......g...g", ".......g...g",
		"........ggg.", "............"],
	"role_stalker": ["............", ".v........v.", ".vv......vv.", ".vvv....vvv.", ".vvvvvvvvvv.",
		"vvvvvvvvvvvv", "vvyyvvvvyyvv", "vvvyvvvvyvvv", ".vvvvvvvvvv.", "..vvvwwvvv..",
		"....vvvv....", "............"],
	"stat_hp": ["............", "..RR....RR..", ".RRRR..RRRR.", "RRwRRRRRRRRR", "RwRRRRRRRRRR",
		"RRRRRRRRRRRR", ".RRRRRRRRRR.", "..RRRRRRRR..", "...RRRRRR...", "....RRRR....",
		".....RR.....", "............"],
	"stat_atk": [".....oo.....", "....oooo....", "...oooooo...", "..oooyyooo..", ".oooyyyyooo.",
		"....yyyy....", "....yyyy....", "....oooo....", "....oooo....", "............",
		"..kkkkkkkk..", "............"],
	"stat_def": ["............", ".bbbbbbbbbb.", ".bwwwwbbbbb.", ".bwwwwbbbbb.", ".bwwwwbbbbb.",
		".bbbbbwwwwb.", ".bbbbbwwwwb.", "..bbbbwwwb..", "...bbbwwb...", "....bbwb....",
		".....bb.....", "............"],
	"stat_spd": ["......yyyy..", ".....yyyy...", "....yyyy....", "...yyyy.....", "..yyyyyyyy..",
		".....yyyy...", "....yyyy....", "...yyy......", "..yyy.......", "..yy........",
		".y..........", "............"],
	"currency_gold": ["............", "....yyyy....", "..yyooooyy..", ".yoooyyoooy.",
		".yooyoooooy.", "yooooyyooooy", "yooooooyoooy", ".yoooooyooy.", ".yoooyyoooy.",
		"..yyooooyy..", "....yyyy....", "............"],
	"currency_essences": [".....vv.....", ".....vv.....", "....vwvv....", "....vwvv....",
		"...vwvvvv...", "..vwwvvvvv..", "..vwvvvvvv..", ".vvwvvvvvvv.", ".vvvvvvvvvv.",
		"..vvvvvvvv..", "...vvvvvv...", "............"],
	"currency_scales": ["............", "...GGGGGG...", "..GnGGGGnG..", ".GnnGGGGnnG.",
		".GGnnnnnnGG.", ".GGGGGGGGGG.", "..GnGGGGnG..", "..GnnGGnnG..", "...GnnnnG...",
		"....GGGG....", ".....GG.....", "............"],
	"currency_mist_shards": [".......v....", "......vwv...", ".....vwvv...", ".....vwvv...",
		"..v.vwvvv...", ".vwvvwvvv.v.", ".vwvvvvvvvwv", "..vvvvvvvvwv", "..vvvvvvvvv.",
		"...vvvvvvv..", "....vvvvv...", "............"],
	"currency_awakening_shards": [".....y......", ".....y......", "....yyy.....", "....ywy.....",
		"yyyyywyyyyy.", "..yyywyyy...", "...yyyyy....", "...yyyyy....", "..yyy.yyy...",
		"..yy...yy...", ".y.......y..", "............"],
	"currency_souls": ["....ww......", "...wbbw.....", "..wbbbbw....", "..wbwbbw....",
		"..wbbbbbw...", "..wbbbbbbw..", "...wbbbbbw..", "...wbbwbbw..", "....wb.wbw..",
		".....w..wb..", "........w...", "............"],
	"currency_cloth": ["............", "..kkkkkkkk..", ".kppppppppk.", ".kpkppkppkk.",
		".kppppppppk.", "..kkkkkkkk..", ".kppppppppk.", ".kppkppkppk.", ".kppppppppk.",
		"..kkkkkkkk..", "............", "............"],
	"currency_mist_thread": ["............", "..kkkkkkk...", "..kwwwwwk...", "...kcckk....",
		"...cbbc.....", "...bccb.....", "...cbbc.....", "...kcckk....", "..kwwwwwk...",
		"..kkkkkkk.c.", "..........c.", "........cc.."],
	"nav_storyteller": ["....ddd...yy", "...ddddd.yyo", "..dddddddyo.", ".dddKKKKdoo.",
		".ddKKKKKKd..", ".ddKyKKyKdd.", ".ddKyKKyKdd.", ".dddKbbKddd.",
		"..ddbbbbdd..", ".dddyddyddd.", "ddddoyyodddd", "dddddooddddd"],
	"alert": ["....pppp....", "..ppRRRRpp..", ".pRRRwwRRRp.", ".pRRRwwRRRp.", "pRRRRwwRRRRp",
		"pRRRRwwRRRRp", "pRRRRwwRRRRp", "pRRRRRRRRRRp", ".pRRRwwRRRp.", ".pRRRwwRRRp.",
		"..ppRRRRpp..", "....pppp...."],
	"xp_storyteller": ["............", "..kkkkkkkk..", ".kppppppppk.", ".kkppppppkk.",
		"..kpkkkkpk..", "..kppppppk..", "..kpkkkkpk..", "..kppppppk..", "..kpkkpppk..",
		".kkppppppkk.", ".kppppppppk.", "..kkkkkkkk.."],
	"currency_fragments": ["............", ".ss.........", ".ssss...cc..", ".sssss.cccc.",
		"..sss..ccc..", "...s....c...", "............", "....pp......", "...pppp..s..",
		"..pppppp.ss.", "...ppp...sss", "............"],
	"mode_campaign": ["..k.........", "..kRRRRR....", "..kRRRRRRR..", "..kRRRRRRRR.",
		"..kRRRRRRR..", "..kRRRRR....", "..k.........", "..k.........", "..k.........",
		"..k.........", ".kkk........", "kkkkk......."],
	"mode_well": ["....kkkk....", "..kkkkkkkk..", ".kk......kk.", "..kkkkkkkk..", "..cccccccc..",
		"..cddddddc..", "..cdbbbbdc..", "..cdbbbbdc..", "..cddddddc..", "..cccccccc..",
		"..cccccccc..", "............"],
	"mode_echo": ["............", "....gggg....", "..gg....gg..", ".g..wwww..g.", ".g.w....w.g.",
		"g.w..ss..w.g", "g.w..ss..w.g", ".g.w....w.g.", ".g..wwww..g.", "..gg....gg..",
		"....gggg....", "............"],
	"mode_titan": ["w..........w", "ww........ww", ".ww......ww.", ".wwrrrrrrww.", "..rrrrrrrr..",
		".rrrrrrrrrr.", ".ryyrrrryyr.", ".rryrrrryrr.", ".rrrrrrrrrr.", "..rwrwwrwr..",
		"...rrrrrr...", "............"],
	"mode_expeditions": ["............", "....kkkk....", "...k....k...", "..cccccccc..",
		".cccccccccc.", ".cssssssssc.", ".ccccyycccc.", ".ccccyycccc.", ".cccccccccc.",
		".cccccccccc.", "..cccccccc..", "............"],
	"mode_quests": [".ppppppppp..", ".pppppppppp.", ".pGpkkkkkpp.", ".ppGpppppp..",
		".pppppppppp.", ".pGpkkkkkpp.", ".ppGppppppp.", ".pppppppppp.", ".pGpkkkkkpp.",
		".ppGppppppp.", "..ppppppppp.", "............"],
	"mode_mine": ["............", "..gggggg....", ".gwwwwwwg...", "gw......wg..", "g.....cc.g..",
		".....cc..g..", "....cc......", "...cc.......", "..cc........", ".cc.........",
		".c..........", "............"],
	"tool_dynamite": [".......y....", "......o.....", ".....k......", "...rrrrrr...", "..rRRRRRRr..",
		"..rRwwwwRr..", "..rRRRRRRr..", "..rRwwwwRr..", "..rRRRRRRr..", "...rrrrrr...",
		"............", "............"],
	"tool_drill": ["...kkkkkk...", "...kddddk...", "..gggggggg..", "..gwgwgwgg..", "...gggggg...",
		"...gwgwgg...", "....gggg....", "....gwgg....", ".....gg.....", ".....gg.....",
		".....w......", "............"],
	"tool_lantern": [".....kk.....", "....k..k....", "...kkkkkk...", "...kyyyyk...", "...kyyyyk...",
		"..kkyooykk..", "...kyyyyk...", "...kyyyyk...", "...kkkkkk...", "....kkkk....",
		"............", "............"],
	"mine_chest": ["............", ".kkkkkkkkkk.", "kcccccccccck", "kcccccccccck", "kkkkkyykkkkk",
		"kccccyycccck", "kccccyycccck", "kcccccccccck", "kcccccccccck", "kkkkkkkkkkkk",
		"............", "............"],
	"mine_page": ["............", "..pppppppp..", "..pkkkkkkp..", "..pppppppp..", "..pkkkkkkp..",
		"..pppppppp..", "..pkkkkkkp..", "..pppppppp..", "..pkkkkpp...", "..pppppppp..",
		"............", "............"],
	"garden_sprout": ["............", "............", "............", "............", "...GG..GG...",
		"..GGGGGGGG..", "...GGnnGG...", ".....nn.....", ".....nn.....", "....kkkk....",
		"...kkkkkk...", "............"],
	"garden_plant": ["....G..G....", "...GGGGGG...", "..GGGnnGGG..", "...GGnnGG...", ".G...nn...G.",
		".GG..nn..GG.", "..GGGnnGGG..", ".....nn.....", ".....nn.....", "....kkkk....",
		"...kkkkkk...", "............"],
	"mode_garden": ["....G..G....", "...GGGGGG...", "..GGGnnGGG..", "...GGnnGG...", "....Gnn.G...",
		".....nn.....", "..cccccccc..", "...cccccc...", "...cccccc...", "...cccccc...",
		"....cccc....", "............"],
	"mode_fishing": ["............", "............", "...bbbb...b.", "..bbbbbbbbb.", ".bwKbbbbbbbb",
		".bbbbbbbbbb.", "..bbbbbbbbb.", "...bbbb...b.", "............", "............",
		"............", "............"],
	"nav_team": ["............", "....pppp....", "....pkkp....", "....pppp....", ".cc.GGGG.cc.",
		".ccGGGGGGcc.", "....GGGG....", "bbbb....vvvv", "bkkb....vkkv", "bbbb....vvvv",
		"bbbb....vvvv", "............"],
	"nav_grimoire": ["............", ".vvvvvvvvvv.", ".vkvvvvvvvv.", ".vkvvyyvvvv.", ".vkvyyyyvvv.",
		".vkvyyyyvvv.", ".vkvvyyvvvv.", ".vkvvvvvvvv.", ".vkvvvvvvvv.", ".vkppppppppp",
		".vvvvvvvvvv.", "............"],
	"nav_home": [".....rr.....", "....rrrr....", "...rrrrrr...", "..rrrrrrrr..", ".rrrrrrrrrr.",
		"rrrrrrrrrrrr", ".ssssssssss.", ".ssssssssss.", ".sssskkssss.", ".sssskkssss.",
		".sssskkssss.", "............"],
	"nav_events": ["..kkkkkkkk..", "..k......k..", "..rrrrrrrr..", "..rrryyrrr..", "..rryyyyrr..",
		"..rryyyyrr..", "..rrryyrrr..", "..rrrrrrrr..", "..rrrrrrrr..", "..rrr..rrr..",
		"..rr....rr..", "............"],
	"nav_shop": ["............", ".rrwwrrwwrr.", "rrwwrrwwrrww", "rrwwrrwwrrww", ".r.w.r.w.r.w",
		".kssssssssk.", ".kssyyyyssk.", ".kssyyyyssk.", ".kssssssssk.", ".kkkkkkkkkk.",
		".kk......kk.", "............"],
	"nav_adventure": ["ww........ww", "www......www", ".www....www.", "..www..www..",
		"...wwwwww...", "....wwww....", "....wwww....", ".y.wwwwww.y.", "..ywww.wwy..",
		"..yyw...yy..", ".kk.y..y.kk.", "kk........kk"],
	"menu_settings": [".....gg.....", "..g.gwwg.g..", ".gwggwwggwg.", "..gwwwwwwg..", ".ggww..wwgg.",
		"gwww....wwwg", "gwww....wwwg", ".ggww..wwgg.", "..gwwwwwwg..", ".gwggwwggwg.",
		"..g.gwwg.g..", ".....gg....."],
	"result_replay": ["............", "............", ".....w....w.", "....ww...ww.", "...www..www.",
		"..wwww.wwww.", "..wwww.wwww.", "...www..www.", "....ww...ww.", ".....w....w.",
		"............", "............"],
	"menu_mark_on": ["............", "............", "....yyyy....", "...yyyyyy...", "..yyyyyyyy..",
		"..yyyyyyyy..", "..yyyyyyyy..", "..yyyyyyyy..", "...yyyyyy...", "....yyyy....",
		"............", "............"],
	"menu_mark_off": ["............", "............", "............", "............", "............",
		".....mm.....", ".....mm.....", "............", "............", "............",
		"............", "............"],
	"menu_pause": ["............", "..ww....ww..", "..ww....ww..", "..ww....ww..", "..ww....ww..",
		"..ww....ww..", "..ww....ww..", "..ww....ww..", "..ww....ww..", "..ww....ww..",
		"..ww....ww..", "............"],
	"menu_edit": ["............", "........rr..", ".......wrrr.", "......ywwr..", ".....yyyw...",
		"....yyyy....", "...yyyy.....", "..yyyy......", ".ssyy.......", ".sss........",
		".kk.........", "............"],
	"menu_ranking": ["............", "..yyyyyyyy..", "yyyyyyyyyyyy", "y.yyyyyyyy.y", "y.yyyyyyyy.y",
		".yyyyyyyyyy.", "...yyyyyy...", ".....yy.....", ".....yy.....", "...cccccc...",
		"..cccccccc..", "............"],
	"skill_passive": ["............", ".GGGGGGGGGG.", ".GGGGGGGGGG.", ".GRRGGGRRGG.", ".RRRRGRRRRG.",
		".RRRRRRRRRG.", "..RRRRRRRG..", "..GRRRRRGG..", "...GRRRGG...", "....GRGG....",
		".....GG.....", "............"],
	"skill_ultimate": [".....yy.....", ".....yy.....", ".o..yyyy..o.", "..o.yyyy.o..", "...yyyyyy...",
		"yyyyywwyyyyy", "yyyyywwyyyyy", "...yyyyyy...", "..o.yyyy.o..", ".o..yyyy..o.",
		".....yy.....", ".....yy....."],
	"skill_attack": ["..........ww", ".........wwg", "........wwg.", ".......wwg..", "......wwg...",
		".....wwg....", ".c..wwg.....", "..cwwg......", "...cc.......", "..kkcc......",
		".kk...c.....", "kk.........."],
	"status_stun": ["............", ".....yy.....", "....yyyy....", "yyyyyyyyyyyy", ".yyyyyyyyyy.",
		"..yyyyyyyy..", "...yyyyyy...", "..yyyyyyyy..", "..yyy..yyy..", ".yy......yy.",
		"............", "............"],
	"status_slow": ["............", ".wwwwwwwwww.", "..wbbbbbbw..", "...wbbbbw...", "....wbbw....",
		".....ww.....", ".....ww.....", "....w..w....", "...w.bb.w...", "..wbbbbbbw..",
		".wwwwwwwwww.", "............"],
	"status_taunt": ["....RRRR....", "....RRRR....", "....RRRR....", "....RRRR....", "....RRRR....",
		".....RR.....", ".....RR.....", "............", "....RRRR....", "....RRRR....",
		"............", "............"],
	"menu_letter": ["............", ".pppppppppp.", ".pwppppppwp.", ".ppwppppwpp.", ".pppwppwppp.",
		".ppppwwpppp.", ".pppprrpppp.", ".pppprrpppp.", ".pppppppppp.", ".pppppppppp.",
		"............", "............"],
	"note_new": ["............", ".....yy.....", "....yyyy....", "....yyyy....", "yyyyyyyyyyyy",
		".yyyyyyyyyy.", "..yyyyyyyy..", "...yyyyyy...", "..yyyyyyyy..", "..yyy..yyy..",
		".yy......yy.", "............"],
	"note_improved": ["............", ".....GG.....", "....GGGG....", "...GGGGGG...", "..GGGGGGGG..",
		".GGGGGGGGGG.", "....GGGG....", "....GGGG....", "....GGGG....", "....GGGG....",
		"............", "............"],
	"note_fixed": ["............", "..........bb", ".........bbb", "........bbb.", "bb.....bbb..",
		"bbb...bbb...", ".bbb.bbb....", "..bbbbb.....", "...bbb......", "....b.......",
		"............", "............"],
	"lock": ["............", "....gggg....", "...g....g...", "...g....g...", "...g....g...",
		".ssssssssss.", ".ssssssssss.", ".sssskkssss.", ".sssskkssss.", ".sssssssssss",
		".ssssssssss.", "............"],
}


## Element icons (E10-10): a round badge of the element color, a highlight and one 8×8 symbol
## ("#"), kept at the C2 path for 16 px and suffixed with the size above.
const ELEMENT_OUTPUT := "res://assets/sprites/icon_element_%s.png"
const ELEMENT_SIZED_OUTPUT := "res://assets/sprites/icon_element_%s_%d.png"
## Icon size -> whole scale of the symbol.
const ELEMENT_SIZES := {16: 1, 24: 2, 32: 3}
## element -> [badge, symbol, highlight], Endesga 32.
const ELEMENT_COLORS := {
	"flame": ["e43b44", "fee761", "f6757a"], "tide": ["0099db", "ead4aa", "c0cbdc"],
	"sylve": ["63c74d", "193c3e", "ead4aa"], "rock": ["b86f50", "3e2731", "e4a672"],
	"storm": ["feae34", "3e2731", "fee761"], "frost": ["2ce8f5", "124e89", "c0cbdc"],
	"light": ["ffffff", "f77622", "fee761"], "mist": ["b55088", "ead4aa", "f6757a"],
}
const ELEMENT_SYMBOLS := {
	"flame": ["...#....", "...##...", "..###.#.", ".####.#.", ".######.", "###..###",
		"##....##", ".##..##."],
	"tide": ["...##...", "...##...", "..####..", ".######.", "########", "##.#####",
		".#..###.", "..####.."],
	"sylve": [".....###", "...#####", "..####.#", ".####.##", ".###.###", ".##.###.",
		"..#.##..", ".#......"],
	"rock": ["........", "...##...", "..####..", "..####..", ".##..##.", ".######.",
		"########", "########"],
	"storm": ["....###.", "...###..", "..###...", ".######.", "...###..", "..###...",
		"..##....", ".#......"],
	"frost": ["...##...", ".#.##.#.", "..####..", "###..###", "###..###", "..####..",
		".#.##.#.", "...##..."],
	"light": ["...##...", ".#....#.", "...##...", "#.####.#", "#.####.#", "...##...",
		".#....#.", "...##..."],
	"mist": ["........", ".####...", "......#.", "########", "........", "..######",
		".#......", "...####."],
}

func _init() -> void:
	DirAccess.make_dir_recursive_absolute(OUTPUT.get_base_dir())
	for id: String in ICONS:
		var art := draw(ICONS[id])
		var small := Image.create(16, 16, false, Image.FORMAT_RGBA8)
		small.blit_rect(art, Rect2i(0, 0, SIZE, SIZE), Vector2i(2, 2))
		_outline(small)
		var large := art.duplicate()
		large.resize(24, 24, Image.INTERPOLATE_NEAREST)
		_outline(large)
		small.save_png(OUTPUT % [id, 16])
		large.save_png(OUTPUT % [id, 24])
	for id: String in ELEMENT_SYMBOLS:
		for icon_size: int in ELEMENT_SIZES:
			var path := ELEMENT_OUTPUT % id if icon_size == 16 \
					else ELEMENT_SIZED_OUTPUT % [id, icon_size]
			draw_element(id, icon_size).save_png(path)
	draw_hand_art()
	print("%d icons written" % (ICONS.size() + HAND_ICONS.size() + ELEMENT_SYMBOLS.size()))
	quit()


static func draw_hand_art() -> void:
	var art: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(HAND_ART))
	for id: String in art["sprites"]:
		var sprite: Array = art["sprites"][id]
		var frames: Array = sprite if sprite[0] is Array else [sprite]
		var side: int = frames[0].size()
		var image := Image.create(side * frames.size(), side, false, Image.FORMAT_RGBA8)
		for i in frames.size():
			for y in side:
				for x in side:
					var letter: String = (frames[i][y] as String)[x]
					if letter != art["transparent"]:
						image.set_pixel(i * side + x, y, Color(art["palette"][letter]))
		var path := STRIP_OUTPUT % id
		if id.get_slice("_", 0) + "_" + id.get_slice("_", 1) in HAND_ICONS:
			path = OUTPUT.get_base_dir().path_join(id + ".png")
		image.save_png(path)


static func draw_element(id: String, icon_size: int) -> Image:
	var colors: Array = ELEMENT_COLORS[id]
	var image := Image.create(icon_size, icon_size, false, Image.FORMAT_RGBA8)
	var middle := Vector2.ONE * icon_size / 2.0
	var radius := icon_size / 2.0
	for y in icon_size:
		for x in icon_size:
			var from := Vector2(x + 0.5, y + 0.5) - middle
			if from.length() > radius:
				continue
			# The highlight: a short arc near the top left edge.
			var lit := from.length() > radius - 2.2 and from.length() < radius - 0.8 \
					and absf(from.angle() + PI * 0.75) < 0.45
			image.set_pixel(x, y, Color(colors[2] if lit else colors[0]))
	var scale_by: int = ELEMENT_SIZES[icon_size]
	var symbol: Array = ELEMENT_SYMBOLS[id]
	var corner := Vector2i.ONE * ((icon_size - 8 * scale_by) / 2)
	for y in 8:
		for x in 8:
			if (symbol[y] as String)[x] == "#":
				image.fill_rect(Rect2i(corner + Vector2i(x, y) * scale_by, Vector2i.ONE * scale_by),
						Color(colors[1]))
	return image


static func draw(mask: Array) -> Image:
	var image := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for y in SIZE:
		for x in SIZE:
			var letter: String = (mask[y] as String)[x]
			if COLORS.has(letter):
				image.set_pixel(x, y, COLORS[letter])
	return image


## Paints the transparent pixels that touch the drawing.
static func _outline(image: Image) -> void:
	var source := image.duplicate()
	for y in image.get_height():
		for x in image.get_width():
			if source.get_pixel(x, y).a > 0.0:
				continue
			for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var near := Vector2i(x, y) + step
				if Rect2i(Vector2i.ZERO, image.get_size()).has_point(near) \
						and source.get_pixelv(near).a > 0.0:
					image.set_pixel(x, y, OUTLINE)
					break
