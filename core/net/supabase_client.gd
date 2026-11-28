class_name SupabaseClient
extends RefCounted
## Client Supabase minimal (sans addon) : connexion anonyme et lecture des classements.
##
## Reste un RefCounted (règle de core/) : les requêtes passent par HTTPClient et
## attendent les frames du SceneTree, sans créer de nœud HTTPRequest.
## Toutes les méthodes réseau sont asynchrones : `var res := await client.sign_in_anonymously()`.
##
## Chaque réponse est un Dictionary { ok: bool, status: int, data: Variant, error: String }.

const ENV_PATH := "res://config/env.cfg"
const ENV_SECTION := "supabase"
const TOP_LIMIT := 100
const SCORE_COLUMNS := "id,player_id,mode,period,score,floor,team_power,created_at"

var base_url: String
var anon_key: String
## Jeton de session renvoyé par la connexion anonyme (vide tant qu'on n'est pas connecté).
var access_token := ""
## auth.uid() du joueur connecté.
var user_id := ""


func _init(p_base_url: String, p_anon_key: String) -> void:
	base_url = p_base_url.strip_edges().trim_suffix("/")
	anon_key = p_anon_key.strip_edges()


## Construit un client depuis config/env.cfg (copie de config/env.example).
## Renvoie null si le fichier manque ou est incomplet.
static func from_env_file(path: String = ENV_PATH) -> SupabaseClient:
	var cfg := ConfigFile.new()
	var err := cfg.load(path)
	if err != OK:
		push_error("SupabaseClient : impossible de lire %s (erreur %d). Copiez config/env.example." % [path, err])
		return null
	var url: String = cfg.get_value(ENV_SECTION, "SUPABASE_URL", "")
	var key: String = cfg.get_value(ENV_SECTION, "SUPABASE_ANON_KEY", "")
	if url.is_empty() or key.is_empty():
		push_error("SupabaseClient : SUPABASE_URL ou SUPABASE_ANON_KEY manquant dans %s." % path)
		return null
	return SupabaseClient.new(url, key)


func is_signed_in() -> bool:
	return not access_token.is_empty()


## Crée un utilisateur anonyme et garde son jeton pour les requêtes suivantes.
func sign_in_anonymously() -> Dictionary:
	var res := await _request(HTTPClient.METHOD_POST, "/auth/v1/signup", {})
	if res.ok and res.data is Dictionary:
		access_token = res.data.get("access_token", "")
		var user: Variant = res.data.get("user", {})
		user_id = user.get("id", "") if user is Dictionary else ""
		if access_token.is_empty():
			res.ok = false
			res.error = "Réponse sans access_token (auth anonyme désactivée ?)"
	return res


## Top `limit` des scores d'un mode, du meilleur au moins bon.
## `period` vide = toutes périodes confondues.
func fetch_top_scores(mode: String, period: String = "", limit: int = TOP_LIMIT) -> Dictionary:
	return await _request(HTTPClient.METHOD_GET, top_scores_path(mode, period, limit))


## Chemin REST (PostgREST) du top d'un mode. Statique pour être testé sans réseau.
static func top_scores_path(mode: String, period: String = "", limit: int = TOP_LIMIT) -> String:
	var query := PackedStringArray([
		"select=" + SCORE_COLUMNS,
		"mode=eq." + mode.uri_encode(),
	])
	if not period.is_empty():
		query.append("period=eq." + period.uri_encode())
	query.append("order=score.desc,created_at.asc")
	query.append("limit=%d" % clampi(limit, 1, 1000))
	return "/rest/v1/scores?" + "&".join(query)


## Découpe une URL http(s)://hote[:port][/chemin] pour HTTPClient.
## Renvoie {} si l'URL est invalide.
static func parse_url(url: String) -> Dictionary:
	var tls: bool
	var rest: String
	if url.begins_with("https://"):
		tls = true
		rest = url.substr(8)
	elif url.begins_with("http://"):
		tls = false
		rest = url.substr(7)
	else:
		return {}
	var slash := rest.find("/")
	var authority := rest if slash == -1 else rest.substr(0, slash)
	var path := "" if slash == -1 else rest.substr(slash).trim_suffix("/")
	var host := authority
	var port := 443 if tls else 80
	var colon := authority.rfind(":")
	if colon != -1:
		host = authority.substr(0, colon)
		var port_text := authority.substr(colon + 1)
		if not port_text.is_valid_int():
			return {}
		port = port_text.to_int()
	if host.is_empty():
		return {}
	return {"tls": tls, "host": host, "port": port, "path": path}


func _headers(has_body: bool) -> PackedStringArray:
	var bearer := access_token if is_signed_in() else anon_key
	var headers := PackedStringArray([
		"apikey: " + anon_key,
		"Authorization: Bearer " + bearer,
		"Accept: application/json",
	])
	if has_body:
		headers.append("Content-Type: application/json")
	return headers


func _request(method: int, path: String, body: Variant = null) -> Dictionary:
	var target := parse_url(base_url)
	if target.is_empty():
		return _failure(0, "URL Supabase invalide : %s" % base_url)

	var http := HTTPClient.new()
	var tls_options: TLSOptions = TLSOptions.client() if target.tls else null
	var err := http.connect_to_host(target.host, target.port, tls_options)
	if err != OK:
		return _failure(0, "Connexion impossible (erreur %d)" % err)
	while http.get_status() in [HTTPClient.STATUS_RESOLVING, HTTPClient.STATUS_CONNECTING]:
		http.poll()
		await _next_frame()
	if http.get_status() != HTTPClient.STATUS_CONNECTED:
		return _failure(0, "Connexion impossible (statut %d)" % http.get_status())

	var body_text := "" if body == null else JSON.stringify(body)
	err = http.request(method, target.path + path, _headers(body != null), body_text)
	if err != OK:
		http.close()
		return _failure(0, "Requête impossible (erreur %d)" % err)
	while http.get_status() == HTTPClient.STATUS_REQUESTING:
		http.poll()
		await _next_frame()

	var status := http.get_response_code()
	var bytes := PackedByteArray()
	while http.get_status() == HTTPClient.STATUS_BODY:
		http.poll()
		var chunk := http.read_response_body_chunk()
		if chunk.is_empty():
			await _next_frame()
		else:
			bytes.append_array(chunk)
	http.close()

	var text := bytes.get_string_from_utf8()
	var data: Variant = JSON.parse_string(text) if not text.is_empty() else null
	var ok := status >= 200 and status < 300
	var error := ""
	if not ok:
		error = "HTTP %d" % status
		if data is Dictionary:
			error += " : %s" % data.get("msg", data.get("message", data.get("error_description", "")))
	return {"ok": ok, "status": status, "data": data, "error": error}


func _failure(status: int, message: String) -> Dictionary:
	return {"ok": false, "status": status, "data": null, "error": message}


func _next_frame() -> void:
	await (Engine.get_main_loop() as SceneTree).process_frame
