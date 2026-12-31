extends SceneTree

const Estate = preload("res://scripts/estate.gd")
const TEST_SAVE := "user://groundworks-zoom-test.json"
var viewport: SubViewport
var scene: Control
var checks := 0
var failed := 0

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(message)

func clean_up() -> void:
	for suffix in ["", ".bak", ".tmp", ".bak.tmp"]:
		if FileAccess.file_exists(TEST_SAVE + suffix):
			DirAccess.remove_absolute(TEST_SAVE + suffix)

func _initialize() -> void:
	call_deferred("run")

func layout() -> void:
	await process_frame
	await process_frame

func run() -> void:
	clean_up()
	viewport = SubViewport.new()
	viewport.size = Vector2i(1080, 1920)
	root.add_child(viewport)
	scene = load("res://main.tscn").instantiate()
	scene.save_path = TEST_SAVE
	viewport.add_child(scene)
	scene.game.state.reduced_motion = true
	await layout()
	for house in range(Estate.LOTS.size()):
		inspect(house, false, true)
		inspect(house, true, false)
	test_camera()
	test_work()
	test_background_crew()
	# Even the final sign-off must leave all six finished houses inspectable.
	scene.game.state.house = 5
	scene.game.state.done = true
	scene.rebuild()
	await layout()
	inspect(0, false, false)
	inspect(5, true, true)
	# A tall screen exercises horizontal scaling and the map's vertical offset.
	viewport.size = Vector2i(1080, 2340)
	scene.start_practice(5)
	await layout()
	for zone in range(Estate.PARK_LOTS.size()):
		inspect(zone, true, true)
	viewport.free()
	clean_up()
	print("Estate zoom checks: %d passed, %d failed" % [checks - failed, failed])
	quit(0 if failed == 0 else 1)

func press(point: Vector2, touch: bool, down: bool) -> void:
	var position: Vector2 = scene.view.get_global_transform() * point
	if touch:
		var finger := InputEventScreenTouch.new()
		finger.index = 0
		finger.position = position
		finger.pressed = down
		viewport.push_input(finger)
	else:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = position
		click.pressed = down
		viewport.push_input(click)

func roof(index: int) -> Vector2:
	return scene.view.lot_origin(index) + Vector2(500, 220) * scene.view.estate_scale() * Estate.LOT_SCALE

func inspect(index: int, badge: bool, touch: bool) -> void:
	var state: Dictionary = scene.game.state
	var before := [state.balance, state.house, state.stage, state.work, state.tutorial]
	var point := roof(index)
	if badge:
		var centre: Vector2 = (Estate.PARK_LOTS if scene.view.commercial else Estate.LOTS)[index]
		point = scene.view.estate_origin() + (centre + Vector2(-8, 137)) * scene.view.estate_scale()
	var description := "%s %d on site %d" % ["Badge" if badge else "Roof", index + 1, state.site + 1]
	press(point, touch, true)
	scene.view._process(0.55)
	press(point, touch, false)
	check(scene.view.closeup and scene.view.plot.house_index == index and scene.view.plot.visual_house == index,
		description + " opens the selected property")
	check(before == [state.balance, state.house, state.stage, state.work, state.tutorial],
		description + " neither earns money nor changes the active job")
	scene.view.set_closeup(false)
	check(not scene.view.closeup and scene.view.estate_layer.visible, description + " returns to the map")

func test_work() -> void:
	var centre: Vector2 = scene.view.size * 0.5
	press(centre, true, true)
	press(centre, true, false)
	check(not scene.view.closeup and scene.game.state.balance == 1.0, "A road tap still earns exactly £1")
	scene.view.set_closeup(true)
	press(centre, false, true)
	var tapped: float = scene.game.state.work
	scene.view._process(0.55)
	press(centre, false, false)
	check(scene.game.state.work > tapped and scene.game.state.balance > 2.0, "Holding works inside the active house")
	scene.view.set_closeup(false)

func test_background_crew() -> void:
	var point := roof(3)
	press(point, true, true)
	press(point, true, false)
	var state: Dictionary = scene.game.state
	var work: float = state.work
	var balance: float = state.balance
	var centre: Vector2 = scene.view.size * 0.5
	press(centre, true, true)
	scene.view._process(0.55)
	press(centre, true, false)
	check(state.work == work and state.balance == balance, "Inspecting another house is read-only")
	state.levels.crew = 1
	scene.game.tick(1.0)
	scene.view._process(0.1)
	check(state.house == 0 and state.work > work and state.balance > balance and scene.view.plot.house_index == 3,
		"Alfie keeps earning on house 1 while the player views house 4")
	scene.view.set_closeup(false)


func test_camera() -> void:
	scene.game.state.reduced_motion = false
	var point := roof(1)
	var start: float = scene.view.art_scale()
	press(point,true,true)
	press(point,true,false)
	var origin: Vector2 = scene.view.lot_origin(1)
	check(scene.view.art_offset().is_equal_approx(origin), "Zoom starts on the tapped building")
	scene.view._process(0.08)
	var middle: float = scene.view.art_scale()
	scene.view._process(0.3)
	check(start < middle and middle < scene.view.art_scale(), "Camera moves towards the selected roof")
	check(scene.title.text == "Narrow Gate" and "Upcoming" in scene.stage.text, "Header names the selected house")
	check(scene.follow_job.visible, "The live job remains reachable during inspection")
	scene.follow_job.pressed.emit()
	check(scene.view.closeup and scene.view.plot.house_index == 0 and not scene.follow_job.visible,
		"Active job jumps to the working crew")
	var back := false
	for button: Button in scene.content.find_children("*","Button",true,false):
		if button.text == "Estate":
			button.pressed.emit()
			back = not scene.view.closeup and button.text == "Close-up"
			break
	check(back,"Estate button restores the six-house view")
	scene.game.state.reduced_motion = true
	press(point,false,true)
	press(point,false,false)
	check(scene.view.zoom_progress == 1.0 and not scene.view.estate_layer.visible, "Reduced motion jumps directly to the chosen house")
	scene.view.set_closeup(false)
