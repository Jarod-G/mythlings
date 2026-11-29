extends GutTest
## E6-12: what a player name may be, the same on the phone and on the server.

const MIGRATION := "res://server/supabase/migrations/20261130010000_pseudo.sql"

var _rules: PseudoRules


func before_all() -> void:
	_rules = PseudoRules.load_from(DataLoader.new())


func test_good_names_are_trimmed() -> void:
	for name: String in ["Lune", "  Éloïse  ", "Chasseur_brume-1", "abc", "Zoé la Fée", "Œuf"]:
		assert_eq(_rules.error_of(name), "", name)
	assert_eq(PseudoRules.clean("  Éloïse  "), "Éloïse")


func test_length_is_three_to_sixteen_characters() -> void:
	for name: String in ["", "ab", "  ab  ", "a".repeat(17)]:
		assert_eq(_rules.error_of(name), "length", name)
	assert_eq(_rules.error_of("é".repeat(16)), "")


func test_other_characters_are_refused() -> void:
	for name: String in ["Lune!", "a.b.c", "tab\there", "Lune\n2", "×÷×", "🙂🙂🙂", "<b>x</b>"]:
		assert_eq(_rules.error_of(name), "characters", name)


func test_offensive_words_are_refused_however_written() -> void:
	for name: String in ["connard", "CONNARD77", "Le Bâtard", "e n c u l é", "P-U_T A I N", "xNaziX"]:
		assert_eq(_rules.error_of(name), "blocked", name)


func test_the_default_name_is_valid() -> void:
	for number: int in [0, 7, 9999]:
		assert_eq(_rules.error_of(PseudoRules.default_name(number)), "")
	assert_eq(PseudoRules.default_name(7), "Conteur-0007")


## The server must refuse the same words.
func test_the_server_blocklist_is_the_data_file() -> void:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	var block := RegEx.create_from_string(r"insert into public\.pseudo_blocklist \(word\) values([^;]*);") \
			.search(sql)
	assert_not_null(block)
	var server: Array = RegEx.create_from_string(r"'([^']+)'").search_all(block.get_string(1)) \
			.map(func(found: RegExMatch) -> String: return found.get_string(1))
	var local := Array(DataLoader.new().load_table("pseudo_blocklist").keys())
	server.sort()
	local.sort()
	assert_eq(server, local)
