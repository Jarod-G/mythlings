extends GutTest
## PackStore (E9-30): what is loaded at boot.

const DIR := "user://test_pack_store"
const DOWNLOAD := "user://test_pack_download.bin"
const BUILD := {"code": 10, "engine": "4.7.2-abc"}

var _store: PackStore


func before_each() -> void:
	_store = PackStore.new(DIR)
	_store.clear()


func after_all() -> void:
	PackStore.new(DIR).clear()
	DirAccess.remove_absolute(DIR)


func _download(code: int, engine: String = "4.7.2-abc") -> Dictionary:
	var file := FileAccess.open(DOWNLOAD, FileAccess.WRITE)
	file.store_string("pack %d" % code)
	file.close()
	return {"code": code, "engine": engine, "sha256": FileAccess.get_sha256(DOWNLOAD)}


func test_a_newer_pack_is_loaded_at_each_launch_that_reaches_the_game() -> void:
	assert_eq(_store.start(BUILD), "", "nothing downloaded")
	assert_true(_store.install(DOWNLOAD, _download(11)))
	for launch in 2:
		assert_eq(_store.start(BUILD), DIR.path_join(PackStore.PACK))
		_store.confirm()


func test_a_pack_that_never_reached_the_game_is_dropped() -> void:
	_store.install(DOWNLOAD, _download(11))
	assert_ne(_store.start(BUILD), "")
	assert_eq(_store.start(BUILD), "", "no confirm in between")
	assert_false(FileAccess.file_exists(DIR.path_join(PackStore.PACK)))


func test_older_foreign_or_corrupted_packs_are_ignored() -> void:
	_store.install(DOWNLOAD, _download(10))
	assert_eq(_store.start(BUILD), "", "not newer than the APK")
	_store.install(DOWNLOAD, _download(11, "4.7.2-other"))
	assert_eq(_store.start(BUILD), "", "other engine")
	var meta := _download(11)
	meta["sha256"] = "0".repeat(64)
	assert_false(_store.install(DOWNLOAD, meta))
	assert_false(FileAccess.file_exists(DOWNLOAD), "bad download thrown away")
