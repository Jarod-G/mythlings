extends GutTest
## #861: one story page per monster, opened at heart 3.


func test_every_monster_has_its_page() -> void:
	for id: String in DataLoader.new().load_table("monsters"):
		var key := "monster.%s.page" % id
		var page := tr(key)
		assert_ne(page, key, "%s has no page" % id)
		var words := page.split(" ", false).size()
		assert_between(words, 40, 70, "%s: %d words" % [id, words])
		assert_ne(page, tr("monster.%s.grimoire" % id), id)
