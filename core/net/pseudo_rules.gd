class_name PseudoRules
extends RefCounted
## What a player name may be (E6-12): 3 to 16 letters (accents included), digits, spaces, `-` and
## `_`, without a word of `data/pseudo_blocklist.csv`. The server checks the same
## (`players.pseudo`, migration `pseudo`).

const LENGTH_MIN := 3
const LENGTH_MAX := 16
const ALLOWED := "^[A-Za-zÀ-ÖØ-öø-ÿŒœŸ0-9 _-]+$"
## Accented letters and what they count as when looking for blocked words.
const ACCENTED := "àáâãäåçèéêëìíîïñòóôõöøùúûüýÿœæ"
const PLAIN := "aaaaaaceeeeiiiinoooooouuuuyyoa"
const KEPT := "abcdefghijklmnopqrstuvwxyz0123456789"

var _allowed := RegEx.create_from_string(ALLOWED)
var _blocked := PackedStringArray()


func _init(words: Array) -> void:
	for word: String in words:
		_blocked.append(_key(word))


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> PseudoRules:
	return PseudoRules.new(loader.load_table("pseudo_blocklist", data_dir).keys())


## The name as it is stored.
static func clean(raw: String) -> String:
	return raw.strip_edges()


## The name a player has before choosing one.
static func default_name(number: int) -> String:
	return "Conteur-%04d" % number


## "" if `raw` is a good name, else "length", "characters" or "blocked".
func error_of(raw: String) -> String:
	var name := clean(raw)
	if name.length() < LENGTH_MIN or name.length() > LENGTH_MAX:
		return "length"
	# A line break would slip past the end anchor.
	if name.contains("\n") or _allowed.search(name) == null:
		return "characters"
	var key := _key(name)
	for word in _blocked:
		if key.contains(word):
			return "blocked"
	return ""


## Lower case, without accents, spaces or signs: how blocked words are searched.
static func _key(text: String) -> String:
	var key := ""
	for character in text.to_lower():
		var accent := ACCENTED.find(character)
		var plain := character if accent < 0 else PLAIN[accent]
		if KEPT.contains(plain):
			key += plain
	return key
