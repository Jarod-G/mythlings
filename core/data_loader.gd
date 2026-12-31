class_name DataLoader
extends RefCounted
## Charge les CSV de data/ en dictionnaires typés.
##
## Chaque table est un Dictionary[String, Dictionary] indexé par la colonne `id`.
## Chaque ligne est un Dictionary dont les valeurs sont converties selon SCHEMAS.
## Les erreurs (colonne manquante, valeur mal typée, id en double…) sont
## collectées dans `errors` ; une ligne invalide est ignorée.

const DATA_DIR := "res://data/"

## Tables écrites en un dossier de CSV (`data/<table>/*.csv`) au lieu d'un seul fichier, pour que
## deux PR n'écrivent pas le même (#571).
const FOLDER_TABLES: Array[String] = ["patch_notes"]

## Type attendu de chaque colonne, par table. Toute colonne d'un CSV doit y figurer.
const SCHEMAS := {
	"camp_hours": {
		"id": TYPE_STRING,
		"from_hour": TYPE_INT,
	},
	"friendship": {
		"id": TYPE_STRING,
		"value": TYPE_INT,
		"opens": TYPE_STRING,
	},
	"monsters": {
		"id": TYPE_STRING,
		"element": TYPE_STRING,
		"rarity": TYPE_STRING,
		"lineage": TYPE_STRING,
		"role": TYPE_STRING,
		"hp": TYPE_INT,
		"atk": TYPE_INT,
		"def": TYPE_INT,
		"spd": TYPE_INT,
		"passive_id": TYPE_STRING,
		"ultimate_id": TYPE_STRING,
		"hover_px": TYPE_INT,
	},
	"side_race": {
		"id": TYPE_STRING,
		"value": TYPE_INT,
		"description": TYPE_STRING,
	},
	"side_race_courses": {
		"id": TYPE_STRING,
		"element": TYPE_STRING,
		"element_bonus": TYPE_INT,
		"role": TYPE_STRING,
		"role_bonus": TYPE_INT,
	},
	"skills": {
		"id": TYPE_STRING,
		"kind": TYPE_STRING,
		"side": TYPE_STRING,
		"shape": TYPE_STRING,
	},
	"skill_effects": {
		"id": TYPE_STRING,
		"skill_id": TYPE_STRING,
		"trigger": TYPE_STRING,
		"type": TYPE_STRING,
		"side": TYPE_STRING,
		"shape": TYPE_STRING,
		"value": TYPE_FLOAT,
		"duration": TYPE_FLOAT,
	},
	"side_lost_echoes": {
		"id": TYPE_STRING,
		"enemies": TYPE_STRING,
		"enemy_level": TYPE_INT,
		"gold": TYPE_INT,
		"cloth": TYPE_INT,
		"mist_thread": TYPE_INT,
		"awakening_shards": TYPE_INT,
	},
	"side_lost_echoes_modifiers": {
		"id": TYPE_STRING,
		"max_rarity": TYPE_STRING,
		"banned_role": TYPE_STRING,
		"distinct_elements": TYPE_INT,
	},
	"enemies": {
		"id": TYPE_STRING,
		"element": TYPE_STRING,
		"lineage": TYPE_STRING,
		"role": TYPE_STRING,
		"hp": TYPE_INT,
		"atk": TYPE_INT,
		"def": TYPE_INT,
		"spd": TYPE_INT,
		"is_boss": TYPE_BOOL,
	},
	"campaign_levels": {
		"id": TYPE_STRING,
		"region": TYPE_STRING,
		"number": TYPE_INT,
		"guardian": TYPE_BOOL,
		"enemy_level": TYPE_INT,
		"enemies": TYPE_STRING,
		"captures": TYPE_STRING,
		"gold": TYPE_INT,
		"souls": TYPE_INT,
	},
	"pseudo_blocklist": {
		"id": TYPE_STRING,
	},
	"starter_team": {
		"id": TYPE_STRING,
		"row": TYPE_INT,
		"col": TYPE_INT,
	},
	"sim_profiles": {
		"id": TYPE_STRING,
		"minutes_per_day": TYPE_INT,
		"collections_per_day": TYPE_INT,
		"target_min_days": TYPE_INT,
		"target_max_days": TYPE_INT,
	},
	"side_garden": {
		"id": TYPE_STRING,
		"hours": TYPE_INT,
		"cost_currency": TYPE_STRING,
		"cost": TYPE_INT,
		"reward_currency": TYPE_STRING,
		"reward": TYPE_INT,
	},
	"side_garden_plots": {
		"id": TYPE_STRING,
		"rank": TYPE_INT,
	},
	"echo_bosses": {
		"id": TYPE_STRING,
		"level": TYPE_INT,
		"essences": TYPE_INT,
	},
	"duo_effects": {
		"id": TYPE_STRING,
		"skill_id": TYPE_STRING,
		"trigger": TYPE_STRING,
		"type": TYPE_STRING,
		"side": TYPE_STRING,
		"shape": TYPE_STRING,
		"value": TYPE_FLOAT,
		"duration": TYPE_FLOAT,
	},
	"hidden_links": {
		"id": TYPE_STRING,
		"monster_a": TYPE_STRING,
		"monster_b": TYPE_STRING,
		"shield": TYPE_FLOAT,
	},
	"quests": {
		"id": TYPE_STRING,
		"kind": TYPE_STRING,
		"target": TYPE_STRING,
		"goal": TYPE_INT,
		"scales": TYPE_INT,
		"awakening_shards": TYPE_INT,
		"xp": TYPE_INT,
	},
	"dialogues": {
		"id": TYPE_STRING,
		"level_id": TYPE_STRING,
		"moment": TYPE_STRING,
		"speaker": TYPE_STRING,
		"kind": TYPE_STRING,
		"action": TYPE_STRING,
		"value": TYPE_STRING,
		"answer": TYPE_STRING,
	},
	"story_questions": {
		"id": TYPE_STRING,
		"season": TYPE_INT,
		"opened_by": TYPE_STRING,
		"answered_by": TYPE_STRING,
	},
	"story_page": {
		"id": TYPE_STRING,
		"season": TYPE_INT,
		"chapter": TYPE_INT,
	},
	"titans": {
		"id": TYPE_STRING,
		"level": TYPE_INT,
	},
	"affixes": {
		"id": TYPE_STRING,
		"effect": TYPE_STRING,
		"value": TYPE_FLOAT,
	},
	"boss_phases": {
		"id": TYPE_STRING,
		"phase": TYPE_INT,
		"threshold": TYPE_FLOAT,
		"effect": TYPE_STRING,
		"value": TYPE_FLOAT,
	},
	"titan_tiers": {
		"id": TYPE_STRING,
		"damage": TYPE_INT,
		"scales": TYPE_INT,
		"mist_shards": TYPE_INT,
	},
	"titan_ranks": {
		"id": TYPE_STRING,
		"max_rank": TYPE_INT,
		"percent": TYPE_FLOAT,
		"scales": TYPE_INT,
		"mist_shards": TYPE_INT,
		"mist_thread": TYPE_INT,
	},
	"catchup_wind": {
		"id": TYPE_STRING,
		"min_gap": TYPE_INT,
		"multiplier": TYPE_FLOAT,
	},
	"tutorials": {
		"id": TYPE_STRING,
		"trigger": TYPE_STRING,
		"target": TYPE_STRING,
		"text_key": TYPE_STRING,
		"next": TYPE_STRING,
		"forced": TYPE_INT,
	},
	"level_rules": {
		"id": TYPE_STRING,
		"rule": TYPE_STRING,
		"value": TYPE_INT,
		"enemy_level": TYPE_INT,
	},
	"vigil_powers": {
		"id": TYPE_STRING,
		"kind": TYPE_STRING,
		"effect": TYPE_STRING,
		"value": TYPE_INT,
		"upgrade": TYPE_INT,
		"need": TYPE_STRING,
		"count": TYPE_INT,
	},
	"mode_unlocks": {
		"id": TYPE_STRING,
		"rank": TYPE_INT,
		"chapter": TYPE_INT,
	},
	"patch_notes": {
		"id": TYPE_STRING,
		"date": TYPE_STRING,
		"kind": TYPE_STRING,
		"text_key": TYPE_STRING,
	},
	"seasons": {
		"id": TYPE_STRING,
		"start": TYPE_STRING,
		"end": TYPE_STRING,
	},
	"events": {
		"id": TYPE_STRING,
		"screen": TYPE_STRING,
		"unlock": TYPE_STRING,
		"reset": TYPE_STRING,
		"period": TYPE_STRING,
		"order": TYPE_INT,
		"art": TYPE_STRING,
	},
	"shop": {
		"id": TYPE_STRING,
		"kind": TYPE_STRING,
		"amount": TYPE_INT,
		"price": TYPE_INT,
		"weekly_limit": TYPE_INT,
	},
	"unique_relics": {
		"id": TYPE_STRING,
		"element": TYPE_STRING,
		"effect": TYPE_STRING,
		"value": TYPE_FLOAT,
		"price": TYPE_INT,
	},
	"grimoire_rewards": {
		"id": TYPE_STRING,
		"region": TYPE_STRING,
		"percent": TYPE_INT,
		"scales": TYPE_INT,
		"awakening_shards": TYPE_INT,
	},
	"region_chests": {
		"id": TYPE_STRING,
		"region": TYPE_STRING,
		"stars": TYPE_INT,
		"scales": TYPE_INT,
		"awakening_shards": TYPE_INT,
		"cloth": TYPE_INT,
	},
	"camp_stages": {
		"id": TYPE_STRING,
		"rank": TYPE_INT,
	},
	"arena": {
		"id": TYPE_STRING,
		"value": TYPE_INT,
	},
	"arena_grades": {
		"id": TYPE_STRING,
		"min_rating": TYPE_INT,
		"reset_rating": TYPE_INT,
		"season_reward": TYPE_INT,
	},
	"titles": {
		"id": TYPE_STRING,
		"kind": TYPE_STRING,
		"value": TYPE_INT,
		"rarity": TYPE_STRING,
	},
	"outfits": {
		"id": TYPE_STRING,
		"price": TYPE_INT,
		"currency": TYPE_STRING,
		"order": TYPE_INT,
	},
	"storyteller_gear": {
		"id": TYPE_STRING,
		"slot": TYPE_STRING,
		"main_stat": TYPE_STRING,
		"unique_stat": TYPE_STRING,
		"common": TYPE_FLOAT,
		"rare": TYPE_FLOAT,
		"epic": TYPE_FLOAT,
		"legendary": TYPE_FLOAT,
		"mythic": TYPE_FLOAT,
	},
	"gear_rarities": {
		"id": TYPE_STRING,
		"rank": TYPE_INT,
		"main_base": TYPE_FLOAT,
		"forge_step": TYPE_FLOAT,
		"fusion_count": TYPE_INT,
	},
	"gear_stats": {
		"id": TYPE_STRING,
		"scale": TYPE_FLOAT,
	},
	"gear_forge": {
		"id": TYPE_STRING,
		"level": TYPE_INT,
		"gold": TYPE_INT,
		"cloth": TYPE_INT,
		"milestone_bonus": TYPE_FLOAT,
	},
	"gear_recipes": {
		"id": TYPE_STRING,
		"gold": TYPE_INT,
		"cloth": TYPE_INT,
		"mist_thread": TYPE_INT,
	},
	"gear_recycle": {
		"id": TYPE_STRING,
		"cloth": TYPE_INT,
		"mist_thread": TYPE_INT,
	},
	"gear_collection": {
		"id": TYPE_STRING,
		"cloth": TYPE_INT,
		"mist_thread": TYPE_INT,
		"look": TYPE_STRING,
	},
	"shops": {
		"id": TYPE_STRING,
		"screen": TYPE_STRING,
		"currency": TYPE_STRING,
	},
	"side_challenges": {
		"id": TYPE_STRING,
		"team": TYPE_STRING,
		"team_level": TYPE_INT,
		"stars": TYPE_INT,
		"enemies": TYPE_STRING,
		"enemy_level": TYPE_INT,
		"solution": TYPE_STRING,
		"target_turns": TYPE_INT,
		"cloth": TYPE_INT,
		"awakening_shards": TYPE_INT,
		"bonus_mist_thread": TYPE_INT,
	},
	"side_mine": {
		"id": TYPE_STRING,
		"value": TYPE_INT,
		"description": TYPE_STRING,
	},
	"side_fishing": {
		"id": TYPE_STRING,
		"value": TYPE_INT,
		"description": TYPE_STRING,
	},
	"side_fishing_rarities": {
		"id": TYPE_STRING,
		"chance_start": TYPE_INT,
		"chance_max": TYPE_INT,
		"xp": TYPE_INT,
	},
	"side_fishing_catches": {
		"id": TYPE_STRING,
		"rarity": TYPE_STRING,
		"currency": TYPE_STRING,
		"amount": TYPE_INT,
		"page": TYPE_STRING,
	},
	"economy": {
		"id": TYPE_STRING,
		"value": TYPE_FLOAT,
		"description": TYPE_STRING,
	},
	"balance": {
		"id": TYPE_STRING,
		"value": TYPE_FLOAT,
		"description": TYPE_STRING,
	},
	"lineages": {
		"id": TYPE_STRING,
		"lineage": TYPE_STRING,
		"count": TYPE_INT,
		"effect": TYPE_STRING,
		"value": TYPE_FLOAT,
	},
	"awakening": {
		"id": TYPE_STRING,
		"stars": TYPE_INT,
		"fragments": TYPE_INT,
		"essences": TYPE_INT,
		"stat_bonus": TYPE_FLOAT,
		"shard_fragments_max": TYPE_INT,
	},
	"relic_stats": {
		"id": TYPE_STRING,
		"base_bonus": TYPE_FLOAT,
		"bonus_per_plus": TYPE_FLOAT,
	},
	"talents": {
		"id": TYPE_STRING,
		"role": TYPE_STRING,
		"tier": TYPE_INT,
		"effect": TYPE_STRING,
		"value": TYPE_FLOAT,
	},
	"talent_tiers": {
		"id": TYPE_STRING,
		"tier": TYPE_INT,
		"min_level": TYPE_INT,
		"essences": TYPE_INT,
	},
	"kit_values": {
		"id": TYPE_STRING,
		"kit_value": TYPE_FLOAT,
	},
	"rare_colours": {
		"id": TYPE_STRING,
		"hue": TYPE_FLOAT,
		"saturation": TYPE_FLOAT,
		"brightness": TYPE_FLOAT,
		"tint_hue": TYPE_FLOAT,
		"tint_strength": TYPE_FLOAT,
	},
	"capture": {
		"id": TYPE_STRING,
		"chance": TYPE_FLOAT,
		"rare_chance": TYPE_FLOAT,
		"guaranteed_at": TYPE_INT,
		"duplicate_fragments": TYPE_INT,
	},
	"well_floors": {
		"id": TYPE_STRING,
		"floor": TYPE_INT,
		"enemy_level": TYPE_INT,
		"enemies": TYPE_STRING,
		"gold": TYPE_INT,
		"mist_shards": TYPE_INT,
		"capture": TYPE_STRING,
	},
}

var errors: PackedStringArray = []


## Charge toutes les tables connues. Clé : nom de table ("monsters", …).
func load_all(data_dir: String = DATA_DIR) -> Dictionary[String, Dictionary]:
	var tables: Dictionary[String, Dictionary] = {}
	for table_name: String in SCHEMAS:
		tables[table_name] = load_table(table_name, data_dir)
	return tables


## Charge `<data_dir>/<table_name>.csv` avec le schéma de SCHEMAS.
func load_table(table_name: String, data_dir: String = DATA_DIR) -> Dictionary[String, Dictionary]:
	if not SCHEMAS.has(table_name):
		errors.append("Table inconnue : %s" % table_name)
		return {}
	if table_name in FOLDER_TABLES:
		return _parse_folder(data_dir.path_join(table_name), SCHEMAS[table_name])
	return parse_file(data_dir.path_join(table_name + ".csv"), SCHEMAS[table_name])


## Les lignes de tous les CSV de `folder`, dans l'ordre des noms de fichier ; {} sans fichier. Un id
## présent deux fois est une erreur et la première ligne reste.
func _parse_folder(folder: String, schema: Dictionary) -> Dictionary[String, Dictionary]:
	var rows: Dictionary[String, Dictionary] = {}
	if not DirAccess.dir_exists_absolute(folder):
		return rows
	var files := Array(DirAccess.get_files_at(folder))
	files.sort()
	for file: String in files:
		if file.get_extension() != "csv":
			continue
		var found := parse_file(folder.path_join(file), schema)
		for id in found:
			if rows.has(id):
				errors.append("%s : id en double « %s »" % [folder.path_join(file), id])
			else:
				rows[id] = found[id]
	return rows


## Lit un CSV quelconque selon `schema` (nom de colonne -> TYPE_*).
func parse_file(path: String, schema: Dictionary) -> Dictionary[String, Dictionary]:
	var rows: Dictionary[String, Dictionary] = {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		errors.append("%s : impossible d'ouvrir le fichier (%s)" % [path, error_string(FileAccess.get_open_error())])
		return rows

	var header := file.get_csv_line()
	if not _check_header(path, header, schema):
		return rows

	var line_number := 1
	while not file.eof_reached():
		var fields := file.get_csv_line()
		line_number += 1
		if fields.size() == 1 and fields[0].strip_edges().is_empty():
			continue  # ligne vide (souvent la dernière)
		if fields.size() != header.size():
			errors.append("%s:%d : %d colonnes au lieu de %d" % [path, line_number, fields.size(), header.size()])
			continue
		var row := _parse_row(path, line_number, header, fields, schema)
		if row.is_empty():
			continue
		var id: String = row["id"]
		if rows.has(id):
			errors.append("%s:%d : id en double « %s »" % [path, line_number, id])
			continue
		rows[id] = row
	return rows


func _check_header(path: String, header: PackedStringArray, schema: Dictionary) -> bool:
	var ok := true
	if not "id" in header:
		errors.append("%s : colonne « id » absente" % path)
		ok = false
	for column in header:
		if not schema.has(column):
			errors.append("%s : colonne inconnue « %s »" % [path, column])
			ok = false
	for column: String in schema:
		if not column in header:
			errors.append("%s : colonne manquante « %s »" % [path, column])
			ok = false
	return ok


func _parse_row(path: String, line_number: int, header: PackedStringArray,
		fields: PackedStringArray, schema: Dictionary) -> Dictionary:
	var row := {}
	for i in header.size():
		var column := header[i]
		var raw := fields[i].strip_edges()
		var parsed: Variant = _convert(raw, schema[column])
		if parsed == null:
			errors.append("%s:%d : « %s » n'est pas un %s valide (colonne %s)"
					% [path, line_number, raw, type_string(schema[column]), column])
			return {}
		row[column] = parsed
	if (row["id"] as String).is_empty():
		errors.append("%s:%d : id vide" % [path, line_number])
		return {}
	return row


## Renvoie la valeur convertie, ou null si `raw` n'est pas du type attendu.
func _convert(raw: String, type: int) -> Variant:
	match type:
		TYPE_STRING:
			return raw
		TYPE_INT:
			if raw.is_valid_int():
				return raw.to_int()
			return null
		TYPE_FLOAT:
			if raw.is_valid_float():
				return raw.to_float()
			return null
		TYPE_BOOL:
			var lower := raw.to_lower()
			if lower == "true":
				return true
			if lower == "false":
				return false
			return null
	return null
