class_name SupabaseConfig
extends RefCounted
## The server address and its public ("anon") key, from `config/env.cfg` (see `config/env.example`).
## Without that file the game simply stays offline. The service_role key never goes there.

const PATH := "res://config/env.cfg"
const SECTION := "supabase"


## {url, anon_key}, or {} when the file or a value is missing.
static func load_from(path: String = PATH) -> Dictionary:
	var file := ConfigFile.new()
	if not FileAccess.file_exists(path) or file.load(path) != OK:
		return {}
	var url := str(file.get_value(SECTION, "SUPABASE_URL", "")).strip_edges()
	var key := str(file.get_value(SECTION, "SUPABASE_ANON_KEY", "")).strip_edges()
	return {} if url.is_empty() or key.is_empty() else {"url": url, "anon_key": key}
