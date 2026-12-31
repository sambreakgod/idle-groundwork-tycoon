extends SceneTree

# Run with XDG_DATA_HOME="$(mktemp -d)" godot --headless --path . -s res://tests/beta_test.gd
const Game = preload("res://scripts/game.gd")
const TEST_SAVE := "user://beta-test.json"
var checks := 0
var failed := 0
var scene: Control
var viewport: SubViewport

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(description)

func clear_test_files() -> void:
	for suffix in ["", ".bak", ".tmp", ".bak.tmp"]:
		if FileAccess.file_exists(TEST_SAVE + suffix):
			DirAccess.remove_absolute(TEST_SAVE + suffix)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	clear_test_files()
	viewport = SubViewport.new()
	viewport.size = Vector2i(1080, 1920)
	root.add_child(viewport)
	scene = load("res://main.tscn").instantiate()
	scene.save_path = TEST_SAVE
	viewport.add_child(scene)
	await layout()
	check(scene.size == Vector2(viewport.size), "The game fills the portrait viewport")
	check(FileAccess.file_exists(TEST_SAVE), "The scene writes to the isolated test save")
	test_tutorial()
	await test_dialogs()
	await test_practice()
	await test_resume()
	viewport.free()
	clear_test_files()
	print("Beta scene checks: %d passed, %d failed" % [checks - failed, failed])
	quit(0 if failed == 0 else 1)

func layout() -> void:
	await process_frame
	await process_frame

func test_tutorial() -> void:
	scene.game.state.tutorial = 2
	scene.update_display()
	check("£23" in scene.hint.text, "The shovel step gives the remaining £23 at zero balance")
	scene.game.state.balance = 23.0
	for upgrade: Dictionary in Game.catalog.upgrades:
		if upgrade.id == "dig":
			check(scene.game.buy(upgrade, 1), "Purchase the first shovel with exactly £23")
	scene.update_display()
	check(scene.game.state.tutorial == 3 and "£135" in scene.hint.text,
		"Alfie's step gives the remaining £135 after buying a shovel")

func test_dialogs() -> void:
	scene.open_settings()
	await layout()
	check_dialog("Settings")
	scene.open_feedback()
	await layout()
	check_dialog("Feedback")
	scene.dismiss()
	check(not is_instance_valid(scene.overlay), "Feedback closes")
	scene.open_practice()
	await layout()
	check_dialog("Practice picker")
	scene.dismiss()

func check_dialog(title: String) -> void:
	check(is_instance_valid(scene.overlay), title + " opens")
	if not is_instance_valid(scene.overlay):
		return
	var bounds := viewport.get_visible_rect().grow(1.0)
	var buttons := 0
	var outside: Array[String] = []
	for control: Control in scene.overlay.find_children("*", "Control", true, false):
		if not control.is_visible_in_tree():
			continue
		if control is BaseButton:
			buttons += 1
		if not bounds.encloses(control.get_global_rect()):
			outside.append("%s %s" % [control.get_class(), control.get_global_rect()])
	check(buttons > 0, title + " contains controls")
	check(outside.is_empty(), "%s stays inside 1080×1920: %s" % [title, outside])

func test_practice() -> void:
	scene.game.state.company_name = "Live Groundworks"
	scene.game.state.balance = 1234.5
	scene.save()
	check(Game.catalog.contracts.playable.size() == 6, "All six sites can be tested")
	for site in range(6):
		var live: Dictionary = scene.game.state
		var prior := live.duplicate(true)
		scene.open_practice()
		scene.start_practice(site)
		await layout()
		check(scene.game.state.site == site and is_instance_valid(scene.view), "Practice loads site %d" % site)
		var saved := FileAccess.get_file_as_string(TEST_SAVE)
		var mirror := FileAccess.get_file_as_string(TEST_SAVE + ".bak")
		var checkpoint: Dictionary = JSON.parse_string(saved)
		check(checkpoint.balance == prior.balance and checkpoint.site == prior.site,
			"Entering site %d keeps the live company checkpoint" % site)
		var stage: int = scene.game.state.stage
		var house: int = scene.game.state.house
		scene.game.manual()
		scene.finish_practice_stage()
		await layout()
		check(scene.game.state.stage != stage or scene.game.state.house != house or scene.game.state.done,
			"Practice advances a stage on site %d" % site)
		scene.pause_work()
		scene.resume_work()
		scene.save()
		check(live.balance == prior.balance and live.levels == prior.levels,
			"Practice on site %d leaves the live balance and equipment alone" % site)
		check(FileAccess.get_file_as_string(TEST_SAVE) == saved and FileAccess.get_file_as_string(TEST_SAVE + ".bak") == mirror,
			"Stage completion, pause and save on site %d leave both save files untouched" % site)
		scene.exit_practice()
		await layout()
		var restored: Dictionary = scene.game.state
		check(restored.balance == prior.balance and restored.work == prior.work and restored.site == prior.site
			and restored.house == prior.house and restored.stage == prior.stage and restored.levels == prior.levels
			and restored.company_name == prior.company_name and restored.tutorial == prior.tutorial,
			"Exit restores the live company after site %d" % site)

func test_resume() -> void:
	scene.dismiss()
	scene.switch_tab(scene.Tab.SITE)
	await layout()
	var touch := InputEventScreenTouch.new()
	touch.index = 0
	touch.pressed = true
	touch.position = scene.view.get_global_rect().get_center()
	viewport.push_input(touch)
	check(scene.view.pointer == 0, "A real touch starts a hold")
	var work: float = scene.game.state.work
	scene.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	scene.view._process(0.60)
	scene.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	scene.view._process(0.60)
	check(scene.view.pointer == -2 and scene.game.state.work == work, "Losing focus cancels the hold until the next touch")
	touch.pressed = false
	viewport.push_input(touch)
	scene.game.state.levels.crew = 1
	scene.pause_work()
	check(scene.stopped, "Pausing stops foreground work")
	scene.game.state.stamp -= 60
	var expected := Game.new()
	expected.state = scene.game.state.duplicate(true)
	scene.resume_work()
	var once := Game.offline.settle(expected, scene.game.state.stamp)
	check(not scene.stopped and not once.is_empty() and is_equal_approx(expected.state.balance, scene.game.state.balance)
		and is_equal_approx(expected.state.work, scene.game.state.work), "A minute away credits exactly one offline shift")
	scene.resume_work()
	scene.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	check(scene.game.state.balance == expected.state.balance and scene.game.state.work == expected.state.work,
		"Repeated resume and focus signals cannot duplicate credit")
	var saved := Game.save_store.load_state(Game.catalog, TEST_SAVE)
	check(is_equal_approx(saved.balance, expected.state.balance) and is_equal_approx(saved.work, expected.state.work),
		"The credited shift is persisted")
