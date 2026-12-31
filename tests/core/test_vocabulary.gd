extends GutTest
## One word per thing in the player-facing text (E12-7, `docs/VOCABULARY.md`).

const STRINGS := "res://data/i18n/strings.csv"
## Banned variant -> the word to use.
const BANNED := {
	"Fil du destin": "Fil du Destin",
	"Mythling": "monstre",
	"rangée": "ligne",
	"tentative": "essai",
	"capacité": "compétence / ultime",
	"Recevoir": "Récupérer",
	"Réclame": "Récupérer",
}
## Here "Mythlings" is the name of the game.
const GAME_NAME_KEYS: Array[String] = ["ui.update.permission"]
## The prologue names the little spirits once, in the words validated by the human (#1036).
const SPIRIT_NAME_KEYS: Array[String] = ["dialogue.dunes_01_chapter_intro_3.text"]
## The words of the characters keep their own voice.
const VOICE_AREAS: Array[String] = ["dialogue.", "link.", "monster."]


func test_no_banned_variant() -> void:
	var texts := _texts()
	for key: String in texts:
		for variant: String in BANNED:
			if variant == "Mythling" and key in GAME_NAME_KEYS + SPIRIT_NAME_KEYS:
				continue
			assert_false(texts[key].contains(variant),
					"%s: \"%s\" -> \"%s\"" % [key, variant, BANNED[variant]])


func test_the_game_says_vous() -> void:
	var informal := RegEx.create_from_string("(?i)(^|[ '])(tu|ton|ta|tes|toi)([ ,.!?]|$)|^(Gagne|Lance|Monte) ")
	var texts := _texts()
	for key: String in texts:
		if VOICE_AREAS.any(func(area: String) -> bool: return key.begins_with(area)):
			continue
		assert_null(informal.search(texts[key]), "%s: %s" % [key, texts[key]])


func _texts() -> Dictionary:
	var file := FileAccess.open(STRINGS, FileAccess.READ)
	file.get_csv_line()
	var texts := {}
	while not file.eof_reached():
		var line := file.get_csv_line()
		if line.size() == 2:
			texts[line[0]] = line[1]
	assert_gt(texts.size(), 100)
	return texts
