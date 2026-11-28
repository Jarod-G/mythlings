extends GutTest
## Tests hors réseau du SupabaseClient (découpage d'URL, requêtes, configuration).


func test_parse_url_local_http_with_port() -> void:
	var target := SupabaseClient.parse_url("http://127.0.0.1:54321")
	assert_eq(target, {"tls": false, "host": "127.0.0.1", "port": 54321, "path": ""})


func test_parse_url_https_defaults_to_443() -> void:
	var target := SupabaseClient.parse_url("https://abcd.supabase.co/")
	assert_eq(target, {"tls": true, "host": "abcd.supabase.co", "port": 443, "path": ""})


func test_parse_url_keeps_base_path() -> void:
	var target := SupabaseClient.parse_url("https://proxy.example.com/supabase/")
	assert_eq(target.path, "/supabase")


func test_parse_url_rejects_invalid_urls() -> void:
	assert_eq(SupabaseClient.parse_url("ftp://host"), {})
	assert_eq(SupabaseClient.parse_url("http://host:abc"), {})
	assert_eq(SupabaseClient.parse_url("http://"), {})


func test_top_scores_path_filters_mode_and_sorts_by_score() -> void:
	var path := SupabaseClient.top_scores_path("tower")
	assert_string_starts_with(path, "/rest/v1/scores?select=")
	assert_string_contains(path, "&mode=eq.tower&")
	assert_string_contains(path, "&order=score.desc,created_at.asc&")
	assert_string_ends_with(path, "&limit=100")
	assert_false(path.contains("period="), "Pas de filtre de période attendu : %s" % path)


func test_top_scores_path_with_period_and_encoding() -> void:
	var path := SupabaseClient.top_scores_path("boss rush", "2026-W48", 10)
	assert_string_contains(path, "mode=eq.boss%20rush")
	assert_string_contains(path, "period=eq.2026-W48")
	assert_string_ends_with(path, "&limit=10")


func test_top_scores_path_clamps_limit() -> void:
	assert_string_ends_with(SupabaseClient.top_scores_path("tower", "", 0), "&limit=1")
	assert_string_ends_with(SupabaseClient.top_scores_path("tower", "", 5000), "&limit=1000")


func test_from_env_file_reads_url_and_key() -> void:
	var path := "user://test_env.cfg"
	var cfg := ConfigFile.new()
	cfg.set_value("supabase", "SUPABASE_URL", "http://127.0.0.1:54321/")
	cfg.set_value("supabase", "SUPABASE_ANON_KEY", "cle-anon")
	assert_eq(cfg.save(path), OK)
	var client := SupabaseClient.from_env_file(path)
	assert_not_null(client)
	assert_eq(client.base_url, "http://127.0.0.1:54321")
	assert_eq(client.anon_key, "cle-anon")
	assert_false(client.is_signed_in())
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_from_env_file_returns_null_when_missing() -> void:
	var client := SupabaseClient.from_env_file("user://n_existe_pas.cfg")
	assert_null(client)
	assert_push_error("impossible de lire")
