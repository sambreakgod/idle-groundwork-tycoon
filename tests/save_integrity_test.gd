extends SceneTree

const Game = preload("res://scripts/game.gd")
const Store = preload("res://scripts/save_store.gd")
const FILE := "user://groundworks-save-integrity-test.json"
const BACKUP := FILE + ".bak"
const NOW := 1700000000
var passed := 0
var failed := 0

func check(condition: bool, description: String) -> void:
	if condition:
		passed += 1
	else:
		failed += 1
		push_error(description)

func clean_up() -> void:
	for path: String in [FILE, BACKUP, FILE + ".tmp", BACKUP + ".tmp"]:
		if FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(path):
			DirAccess.remove_absolute(path)

func put(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()

func read_save() -> Dictionary:
	return Store.load_state(Game.catalog, FILE)

func _initialize() -> void:
	clean_up()
	test_offline()
	clean_up()
	test_recovery()
	clean_up()
	test_protection()
	clean_up()
	test_write_failure()
	clean_up()
	print("Save integrity checks: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 and passed > 0 else 1)

func test_offline() -> void:
	var game := Game.new()
	game.state = read_save()
	check(Store.last_load_status == "new" and game.offline.settle(game, NOW).is_empty(), "New save gets no back pay")
	check(game.offline.settle(game, NOW + 60).is_empty(), "No crew means no earnings")
	game.state.levels.crew = 1
	check(game.offline.settle(game, NOW + 60).is_empty(), "A new hire cannot work the previous interval")
	var summary := game.offline.settle(game, NOW + 120)
	check(summary.get("cash", 0) > 0 and summary.get("elapsed") == 60, "One minute of crew earnings")
	var settled := game.state.duplicate(true)
	check(game.offline.settle(game, NOW + 120).is_empty() and game.state == settled, "Repeat settlement before saving is a no-op")
	check(game.offline.settle(game, NOW - 500).is_empty() and game.state == settled, "Clock rollback cannot lower the settlement time")
	check(Store.write(game.state, NOW - 500, FILE) == OK and game.state.stamp == NOW + 120, "Rollback during autosave keeps the later timestamp")
	put(FILE, "{")
	game.state = read_save()
	check(Store.last_load_status == "recovered" and game.state.stamp == NOW + 120, "Mirror retains the paid checkpoint")
	check(game.offline.settle(game, NOW + 120).is_empty() and is_equal_approx(game.state.balance, settled.balance), "Recovered save does not pay twice")
	var next := game.offline.settle(game, NOW + 180)
	check(is_equal_approx(next.get("cash", 0), summary.get("cash", -1)), "Clock recovery pays only the new minute")
	check(Store.write(game.state, NOW + 180, FILE) == OK and read_save().stamp == NOW + 180 and Store.last_load_status == "ok", "Normal saving repairs damaged primary")
	var late := Game.new()
	late.state.site = 1
	late.state.levels.crew = 1
	late.state.stamp = NOW
	var later := NOW + 72 * 3600
	check(not late.offline.settle(late, later).is_empty() and late.state.stamp == later, "Capped absence consumes the entire interval")
	check(late.offline.settle(late, later).is_empty(), "Excess time cannot fund a second shift")

func test_recovery() -> void:
	var state := Store.fresh()
	state.balance = 450
	state.company_name = "Dig & Build"
	state.levels.crew = 4
	check(Store.write(state, NOW, FILE) == OK and Store.last_write_mirrored, "First save creates a verified mirror")
	state.balance = 470
	check(Store.write(state, NOW + 60, FILE) == OK, "Second checkpoint persists")
	var contents := FileAccess.get_file_as_string(FILE)
	check(contents == FileAccess.get_file_as_string(BACKUP), "Both copies reflect the latest checkpoint")
	DirAccess.remove_absolute(FILE)
	var restored := read_save()
	check(Store.last_load_status == "recovered" and restored.balance == 470 and restored.company_name == "Dig & Build", "Missing primary restores the company")
	var invalid: Dictionary = JSON.parse_string(contents)
	invalid.levels.crew = 100000
	for bad: String in ["[]", "null", "{", JSON.stringify({"version":Store.VERSION}), JSON.stringify(invalid), contents.replace('"balance":470', '"balance":-470')]:
		put(FILE, bad)
		restored = read_save()
		check(Store.last_load_status == "recovered" and restored.balance == 470 and restored.levels.crew == 4, "Malformed primary uses the intact mirror")
	put(FILE, contents)
	put(BACKUP, "{")
	restored = read_save()
	check(Store.last_load_status == "ok" and restored.balance == 470 and Store.write(restored, NOW + 90, FILE) == OK, "Valid primary repairs damaged mirror")
	check(FileAccess.get_file_as_string(FILE) == FileAccess.get_file_as_string(BACKUP), "Mirror repaired byte for byte")
	put(FILE, JSON.stringify({"version":1, "balance":89, "stage":1, "work":21, "levels":{"crew":2}}))
	restored = read_save()
	check(Store.last_load_status == "ok" and restored.balance == 89 and restored.levels.crew == 2, "Legacy primary takes priority over a newer-schema backup")
	check(Store.write(restored, NOW, FILE) == OK and read_save().balance == 89, "Migrated state survives a reload")

func test_protection() -> void:
	put(FILE, "{")
	put(BACKUP, "[]")
	var state := read_save()
	check(Store.last_load_status == "damaged", "Distinguish corrupt data from a first launch")
	state.balance = 450
	check(Store.write(state, NOW, FILE) != OK and FileAccess.get_file_as_string(FILE) == "{" and FileAccess.get_file_as_string(BACKUP) == "[]", "Autosave cannot overwrite two damaged copies")
	var fresh := Store.fresh()
	check(Store.reset(fresh, NOW, FILE) == OK and Store.last_load_status == "ok", "Confirmed reset unlocks a damaged save")
	fresh.balance = 600
	check(Store.write(fresh, NOW + 20, FILE) == OK, "Normal saving resumes after reset")
	var valid := FileAccess.get_file_as_string(FILE)
	var newer := JSON.stringify({"version": Store.VERSION + 1, "balance":999})
	for path: String in [FILE, BACKUP]:
		put(path, newer)
		state = read_save()
		check(Store.last_load_status == "incompatible" and Store.write(state, NOW, FILE) != OK, "Never downgrade an unsupported version in either slot")
		check(Store.write(fresh, NOW, FILE) != OK and FileAccess.get_file_as_string(path) == newer, "An older live session cannot overwrite a future save")
		put(path, valid)
	put(FILE, newer)
	check(Store.reset(Store.fresh(), NOW + 60, FILE) == OK, "Only a confirmed reset replaces unsupported data")
	DirAccess.remove_absolute(FILE)
	state = read_save()
	check(Store.last_load_status == "recovered" and state.balance == 0 and state.stamp == NOW + 60, "Recovery after reset cannot resurrect previous progress")

func test_write_failure() -> void:
	var state := Store.fresh()
	state.balance = 321
	check(Store.write(state, NOW, FILE) == OK, "Create prior checkpoint")
	var original := FileAccess.get_file_as_string(FILE)
	for temp: String in [FILE + ".tmp", BACKUP + ".tmp"]:
		DirAccess.make_dir_absolute(temp)
		state.balance += 1
		check(Store.write(state, NOW + 500, FILE) != OK and state.stamp == NOW, "Failed staging does not advance the timestamp")
		check(Store.reset(Store.fresh(), NOW + 500, FILE) != OK, "Failed reset reports failure")
		check(FileAccess.get_file_as_string(FILE) == original and FileAccess.get_file_as_string(BACKUP) == original, "Failed staging leaves both old copies intact")
		DirAccess.remove_absolute(temp)
	state.balance = NAN
	check(Store.write(state, NOW + 30, FILE) != OK and read_save().balance == 321, "Invalid runtime values do not poison both slots")
	state = read_save()
	state.site = 10000
	check(Store.write(state, NOW + 30, FILE) != OK and read_save().balance == 321, "Invalid site rejected before indexing the catalogue")
	DirAccess.remove_absolute(BACKUP)
	DirAccess.make_dir_absolute(BACKUP)
	state = read_save()
	check(Store.last_load_status == "unavailable" and Store.write(state, NOW + 30, FILE) != OK, "Unavailable storage is protected")
	check(Store.reset(Store.fresh(), NOW + 30, FILE) != OK and FileAccess.get_file_as_string(FILE) == original, "Reset does not proceed with an inaccessible mirror")
	DirAccess.remove_absolute(BACKUP)
	check(Store.write(state, NOW + 30, FILE) != OK and read_save().balance == 321, "Session-only data cannot overwrite progress after storage recovers")
