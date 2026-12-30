extends SceneTree
const N=1798624800; var W=360; var H=800; var out="/home/claude/atlas/cap/"; var f:Control; var m; var st
func w(k:=20): 
	for i in k: await process_frame
func dl(): return load("res://core/data_loader.gd").new()
func up(mid,l,s): return {"level":l,"stars":s,"relics":[null,null],"talents":[null,null,null],"obtained_at":N-864000}
func save():
	var P=load("res://core/player/player_state.gd"); var d=P.new_game(N-20*86400).to_dict()
	var own=["ember_fox","tide_sprite","granite_ram","lantern_wisp","storm_hare","moss_toad","scarab_ward","sun_cobra","bennu_phoenix","tanuki_drummer","kodama_sprout","pond_kappa","karasu_tengu","kyubi_kitsune","reef_hippocamp","abyss_scylla","amarok_wolf","dvergr_smith"]
	for i in own.size(): d["monsters"][own[i]]=up(own[i],[42,40,38,41,36,20,18,30,35,12,10,22,16,28,14,9,33,5][i],[5,3,2,4,2,1,1,2,3,0,0,1,0,2,0,0,2,0][i])
	d["monsters"]["ember_fox"]["relics"]=[{"stat":"atk","plus":7},{"unique":"ember_fang"}]; d["monsters"]["tide_sprite"]["relics"]=[{"stat":"hp","plus":3},null]
	d["uniques"]=["ember_fang","tide_chalice","storm_feather","stone_aegis"]
	for i in 5: d["team"].append({"monster_id":own[i],"row":int(i/3.0),"col":i%3})
	for i in range(1,21):
		d["campaign"]["stars"]["dunes_%02d"%i]=3; d["campaign"]["stars"]["archipelago_%02d"%i]=3 if i%4 else 2; d["campaign"]["stars"]["forest_%02d"%i]=3 if i%3 else 1
	d["campaign"]["stars"]["forges_01"]=3; d["campaign"]["stars"]["forges_02"]=2
	d["storyteller"]["rank"]=61; d["storyteller"]["xp"]=900; d["well"]["floor"]=23
	d["gear"]=[]
	st=P.from_dict(d)
	if st==null: print(P.validate(d)," s")
	if st==null or st.get_owned_ids().is_empty() if (st and st.has_method("get_owned_ids")) else st==null: print("SAVE REFUSED s")
	for c in ["gold","souls","cloth","mist_thread","scales","mist_shards","awakening_shards"]: st.add_currency(c,18100 if c=="gold" else 2436 if c=="souls" else 445,N)
	for g in [["scholar_hat","rare",0],["scholar_hat","common",0],["duelist_hat","common",1],["healer_robe","common",0],["wind_cape","rare",0]]: 
		for k in 3: st.change_gear(g[0],g[1],g[2],1,N)
	for k in ["scholar_hat:rare:0"]: st.set_equipped("hat",k,N)
	st.set_equipped("cape","wind_cape:rare:0",N)
	for i in own: st.add_fragments(i,24,N)
func fresh():
	if f: f.queue_free(); await process_frame
	save()
	f=Control.new(); f.size=Vector2(W,H); f.theme=load("res://ui/themes/main_theme.tres"); root.add_child(f)
	m=load("res://scenes/main.tscn").instantiate(); m.player=st; m.clock=func(): return N
	m.quit_app=func(): pass
	m.safe_area.source=func(): return {"safe":Rect2(0,30,W,H-30),"window":Vector2(W,H)}
	m.safe_area.mobile=true
	load("res://scenes/home/camp_art.gd").clock=func(): return 20
	f.add_child(m); await w(12); m.skip_tutorials(); await w(6)
	if m.get_expedition_popup().visible: m.collect_expeditions(); await w(4)
	if m.get_chest_popup(): m.get_chest_popup().hide()
func _initialize():
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED; await process_frame; root.size=Vector2i(W,H)
	var only=OS.get_environment("ONLY"); var from=OS.get_environment("FROM")
	for q in get_method_list():
		var n:String=q["name"]
		if not n.begins_with("s_") or (only!="" and not n in only.split(",")) or (from!="" and n<from): continue
		await fresh(); await call(n); await w(24)
		for t in m.find_children("*","",true,false):
			if t.get_script() and str(t.get_script().resource_path).ends_with("toast.gd"): t.visible=false
		await w(2); root.get_texture().get_image().save_png(out+n.substr(2)+".png"); print(n," s")
	quit()
func tab(t): m.show_tab(t); await w(8)
func s_a01_accueil(): pass
func s_a02_accueil_reglages(): m.get_home().open_settings()
func s_a03_accueil_trophees(): m.get_home().open_shelf()
func s_a04_accueil_trophee(): m.get_home().open_trophy("amber_dunes")
func s_a05_accueil_visiteur(): m.get_home().show_visitor({"id":"stone_troll","region":"granite_forges"},"rock"); m.get_home().get_visitor().pressed.emit()
func s_a06_accueil_courrier(): m.show_letter()
func s_a09_accueil_expeditions(): st._data["expeditions"]["last_collected_at"]=N-8*3600; m.offer_expeditions()
func s_a10_accueil_quetes(): m.show_dailies()
func s_a11_accueil_credits(): m.get_home().get_credits_button().pressed.emit()
func s_a12_accueil_niveau_equipe(): 
	for b in m.get_home().find_children("*","Button",true,false):
		if "level" in str(b.name).to_lower(): b.pressed.emit()
	m.show_team_editor()
func s_b01_profil(): m.show_profile()
func s_b02_profil_titres(): m.open_titles()
func s_b03_profil_nom(): m.show_profile(); m.get_profile_screen().get_pencil_button().pressed.emit()
func s_c01_livre(): m.show_book()
func s_c03_livre_carnet(): m.show_book(); m.get_book().show_notebook()
func s_c05_livre_page(): m.show_book("elements")
func s_d01_conteur(): await tab("storyteller")
func s_d02_conteur_emplacement(): await tab("storyteller"); m.get_storyteller_screen().open_slot("hat")
func s_d03_conteur_apparence(): await tab("storyteller"); m.get_storyteller_screen().open_appearance()
func at(t): await tab("storyteller"); m.get_storyteller_screen().open_atelier(); m.get_storyteller_screen().get_atelier().open_tab(t); await w(8)
func s_d04_atelier_fabriquer(): await at("craft")
func s_d05_atelier_fusionner(): await at("fuse")
func s_d06_atelier_forger(): await at("forge")
func s_d07_atelier_recycler(): await at("recycle")
func s_d08_atelier_collection(): await at("collection")
func s_e01_grimoire(): await tab("grimoire")
func s_e02_grimoire_tri(): await tab("grimoire"); m.get_grimoire().open_sort_menu()
func s_e03_grimoire_regions(): await tab("grimoire"); m.get_grimoire().open_regions()
func s_e04_grimoire_duos(): await tab("grimoire"); m.get_grimoire().open_duos()
func sh(id,t): await tab("grimoire"); m.get_grimoire().open_sheet(id); m.get_grimoire().get_sheet().show_tab(t); await w(8)
func s_e05_fiche_stats(): await sh("ember_fox","stats")
func s_e06_fiche_competences(): await sh("ember_fox","skills")
func s_e07_fiche_histoire(): await sh("ember_fox","story")
func s_e08_fiche_non_capture(): await sh("stone_troll","stats")
func s_e09_reliques(): await sh("ember_fox","stats"); m.get_grimoire().get_upgrade_screen().get_relic_slot(0).pressed.emit()
func s_e10_reliques_unique(): await sh("tide_sprite","stats"); var M=m.get_grimoire().get_upgrade_screen(); M.get_relic_slot(1).pressed.emit(); await w(8); M.get_relic_panel()._pick_button.pressed.emit()
func s_e11_atouts(): await sh("ember_fox","stats"); m.get_grimoire().get_upgrade_screen().get_talents_button().pressed.emit()
func s_e12_fiche_infos(): await sh("ember_fox","stats"); m.get_grimoire().get_sheet().get_info_button().pressed.emit()
func s_f01_carte(): m.show_campaign()
func s_f02_carte_regions(): m.show_campaign(); m.get_campaign().get_region_title_button().pressed.emit()
func s_f03_carte_niveau(): m.show_campaign(); m.get_campaign().show_region("amber_dunes"); await w(4); m.get_campaign().open_level("dunes_07")
func s_f04_carte_gardien(): m.show_campaign(); m.get_campaign().show_region("amber_dunes"); await w(4); m.get_campaign().open_level("dunes_10")
func s_f05_carte_coffre(): m.show_campaign(); m.get_campaign().show_region("amber_dunes"); await w(4); m.get_campaign().open_chest(20)
func s_f06_placement(): m.show_campaign(); m.show_level_placement("forges_03")
func s_f07_placement_choix(): m.show_campaign(); m.show_level_placement("forges_03"); await w(8); m.get_placement().open_picker(1,2)
func s_f08_placement_equipes(): m.show_campaign(); m.show_level_placement("forges_03"); await w(8); m.get_placement().open_saved_teams()
func s_f09_placement_niveau(): m.show_campaign(); m.show_level_placement("forges_03"); await w(8); m.get_placement().get_level_button().pressed.emit()
func fg(lv): m.show_campaign(); m.show_level_placement(lv); await w(8); m.get_placement().confirm(); await w(8)
func s_g01_combat(): await fg("forges_03"); await w(150)
func s_g02_combat_pause(): await fg("forges_03"); await w(60); m.go_back()
func s_g03_victoire(): await fg("dunes_07"); m.get_fight().get_replay().skip_to_result(); await w(200)
func s_g04_defaite():
	for id in ["ember_fox","tide_sprite","granite_ram","lantern_wisp","storm_hare"]: st._data["monsters"][id]["level"]=8
	await fg("forges_03"); m.get_fight().get_replay().skip_to_result(); await w(200)
func s_g05_bilan(): await fg("dunes_07"); m.get_fight().get_replay().skip_to_result(); await w(200); m.get_fight().get_result_screen().open_summary()
func s_g06_capture(): await fg("dunes_07"); var R=m.get_fight().get_result_screen(); m.get_fight().get_replay().skip_to_result(); await w(200); R.get_reveal().play([{"monster_id":"kyubi_kitsune","new":true}]); await w(160)
func s_h01_evenements_jour(): await tab("events")
func s_h02_evenements_semaine(): await tab("events"); m.get_events().show_tab("weekly")
func s_h03_evenements_mois(): await tab("events"); m.get_events().show_tab("monthly")
func ev(t): await tab("events"); m.show_tab(t); await w(20)
func s_h04_echo(): await ev("echo")
func s_h05_titan(): await ev("titan")
func s_h06_puits(): await ev("well")
func s_h07_mine(): await ev("mine")
func s_h08_jardin(): await ev("garden")
func s_h09_peche(): await ev("fishing")
func s_h10_course(): await ev("race")
func s_h11_defi(): await ev("challenge")
func s_h12_echos_perdus(): await ev("lost_echoes")
func s_h13_arene(): await ev("arena")
func s_h14_classement(): await ev("well"); m.show_leaderboard("well","well")
func s_i01_marche(): await tab("shop")
func s_i02_comptoir(): await tab("shop"); m.get_market().get_card("catch_up").pressed.emit()
func s_i03_comptoir_achat(): await tab("shop"); m.get_market().get_card("catch_up").pressed.emit(); await w(8); m.get_catch_up().find_children("*","Button",true,false).filter(func(b): return b.is_visible_in_tree() and not b.disabled and b.get_global_rect().position.y>200)[0].pressed.emit()
func s_i04_reliques_boutique(): await tab("shop"); m.get_market().get_card("unique_relics").pressed.emit()
func s_i05_reliques_achat(): await tab("shop"); m.get_market().get_card("unique_relics").pressed.emit(); await w(8); m.get_unique_shop().get_card("sylvan_bark").pressed.emit()
func s_j01_rang(): m.open_rank_sheet(70)
func reg(r): m.show_campaign(); m.get_campaign().show_region(r); await w(8)
func s_z1(): await reg("amber_dunes")
func s_z2(): await reg("deep_archipelago")
func s_z3(): await reg("forest_lanterns")
func s_z4(): await reg("granite_forges")
func mid(r):
	await reg(r)
	for c in m.get_campaign().find_children("*","ScrollContainer",true,false): c.scroll_vertical=330
	await w(4)
func s_y1(): await mid("amber_dunes")
func s_y2(): await mid("deep_archipelago")
func s_y3(): await mid("forest_lanterns")
