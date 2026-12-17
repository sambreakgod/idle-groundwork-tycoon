extends SceneTree

const Game = preload("res://scripts/game.gd")
const TEST_SAVE := "user://groundworks-prototype-test.json"

var passed := 0
var failures: Array[String] = []

func check(condition: bool, description: String) -> void:
	if condition:
		passed += 1
	else:
		failures.append(description)
		push_error(description)

func item(id: String) -> Dictionary:
	for upgrade: Dictionary in Game.catalog.upgrades:
		if upgrade.id == id:
			return upgrade
	return {}

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	test_campaign()
	test_shop()
	test_offline()
	test_events()
	await test_scene_input()
	print("Prototype checks: %d passed, %d failed" % [passed,failures.size()])
	quit(0 if passed > 0 and failures.is_empty() else 1)

func test_campaign() -> void:
	var game := Game.new()
	check(Game.catalog.contracts.chapters.size() == 6 and Game.catalog.contracts.playable.size() == 3,"Three playable jobs across a six-chapter catalogue")
	check(not game.start_next(),"Cannot skip a contract")
	game.manual()
	check(game.state.work == 1.0 and game.state.balance == 2.5 and game.state.tutorial == 1,"Tap earns cash, adds work and teaches hold")
	for i in range(5):
		game.manual(true)
	check(game.state.tutorial == 2 and game.buy(item("dig"),1),"Hold leads to an affordable first upgrade")
	for i in range(6):
		game.manual()
	check(game.buy(item("crew"),1),"Crew can be bought with early work earnings")
	var work := float(game.state.work)
	var money := float(game.state.balance)
	game.tick(0.5)
	check(game.state.work > work and game.state.balance > money,"Hired crew adds work and income")
	check(game.state.tutorial == 5,"Tutorial acknowledges automation")
	var jobs_finished := 0
	for site in range(3):
		var stages: Array = game.site_data().stages
		for segment: int in range(stages.size()):
			game.advance(float(stages[segment][3]))
			check(game.state.done if segment == stages.size()-1 else game.state.stage == segment+1,"Stage advances within contract %d stage %d" % [site,segment])
		if game.state.done:
			jobs_finished += 1
		var saved_balance := float(game.state.balance)
		game.tick(60)
		check(game.state.site == site and game.state.balance == saved_balance,"A completed contract awaits confirmation")
		if site < 2:
			check(game.buy(item("manual"),1),"Permanent upgrade can be bought from contract earnings")
			check(game.buy(item("barrow"),1),"Machinery can be bought from contract earnings")
			check(game.start_next(),"Confirm next contract")
			check(game.level("crew") == 1 and game.level("manual") == site+1 and game.level("barrow") == site+1 and game.level("dig") == 0,"Carry employees, company upgrades and machinery across sites, reset temporary upgrades")
	check(jobs_finished == 3 and not game.start_next(),"All three contracts are completable and the fourth stays locked")

func test_shop() -> void:
	var game := Game.new()
	var shovel := item("dig")
	var sum := 0
	for level in range(10):
		sum += Game.economy.price(shovel,level,0)
	var quote := game.quote(shovel,10)
	check(quote.count == 10 and quote.cost == sum,"Bulk price equals ten individually rounded prices")
	check(game.quote(shovel,100).count == 40,"Bulk count respects the level cap")
	game.state.balance = sum-1
	check(not game.buy(shovel,10) and game.level("dig") == 0 and game.state.balance == sum-1,"Unaffordable purchases debit nothing")
	var max_order := game.quote(shovel,0)
	check(max_order.count == 9 and max_order.cost < game.state.balance,"MAX buys only levels within the balance")
	check(game.buy(shovel,0) and game.state.balance == sum-1-max_order.cost,"MAX debits the exact amount")
	check(not game.buy(item("mini"),1),"Plant cannot be bought early")
	game.state.balance = 1500.0
	check(game.expand_hq() and game.expand_hq() and game.state.hq == 2,"Shed upgrades to cabin and small office")
	check(not game.expand_hq() and game.state.balance == 70.0,"HQ caps at three models")
	game.state.auto = true
	game.credit(100.0)
	var old_balance := float(game.state.balance)
	game.reinvest()
	check(game.state.allowance == 25.0 and game.state.balance == old_balance,"Accountant stays within its allowance")
	game.credit(40.0)
	game.reinvest()
	check(game.level("crew") == 1 and game.state.allowance == 7.0 and game.state.balance >= 0.0,"Accountant debits only its permitted share")
	game.state.auto = false
	game.credit(200.0)
	game.reinvest()
	check(game.level("crew") == 1,"Disabling the accountant stops purchases")

func test_offline() -> void:
	var game := Game.new()
	var now := 1700000000
	game.state.levels.crew = 1
	game.state.levels.offline = 4
	game.state.stamp = now
	game.state.sfx = 0.4
	game.state.reduced_motion = true
	check(game.offline.settle(game,now-500).is_empty(),"Backward timestamps give no reward")
	check(game.save_store.write(game.state,now,TEST_SAVE) == OK,"Write versioned save")
	game.state = game.save_store.load_state(game.catalog,TEST_SAVE)
	check(game.level("crew") == 1 and game.level("offline") == 4 and game.state.reduced_motion and is_equal_approx(game.state.sfx,0.4),"Read saved worker, permanent upgrade and settings")
	var summary := game.offline.settle(game,now+3600)
	check(summary.done and summary.stages == 4 and summary.cash > 0 and game.state.site == 0,"Offline settles all current stages without starting a new site")
	var earned := float(game.state.balance)
	check(game.save_store.write(game.state,now+3600,TEST_SAVE) == OK,"Checkpoint before displaying the offline payout")
	game.state = game.save_store.load_state(game.catalog,TEST_SAVE)
	check(game.offline.settle(game,now+3600).is_empty() and is_equal_approx(earned,game.state.balance),"Relaunch cannot repeat the payout")
	var newer := Game.new()
	newer.state.levels.crew = 1
	newer.state.stamp = now
	check(not newer.offline.settle(newer,now+15).is_empty() and not newer.state.done,"Short offline session writes partial work")
	newer.save_store.write(newer.state,now+15,TEST_SAVE)
	newer.state = newer.save_store.load_state(newer.catalog,TEST_SAVE)
	check(newer.offline.settle(newer,now+15).is_empty(),"Partial offline payout is also idempotent")
	var corrupt := FileAccess.open(TEST_SAVE,FileAccess.WRITE)
	corrupt.store_string("{")
	corrupt.close()
	game.state = game.save_store.load_state(game.catalog,TEST_SAVE)
	check(game.state.balance == 0 and game.state.site == 0,"Malformed saves fall back safely")
	DirAccess.remove_absolute(TEST_SAVE)

func test_events() -> void:
	var game := Game.new()
	game.state.site = 1
	game.state.levels.mini = 1
	var normal := Game.production.automatic(game)
	game.event_state.start(Game.catalog.events[0])
	check(game.event_state.tap(game) and game.state.balance == 64 and game.event_state.id.is_empty(),"Find apprentice for a cash reward")
	game.event_state.start(Game.catalog.events[1])
	check(Game.production.automatic(game) == 0,"Broken digger temporarily reduces effective machine output")
	for n in range(6):
		game.event_state.tap(game)
	check(game.event_state.id.is_empty() and Game.production.automatic(game) > normal,"Six repair taps grant a productivity boost")
	game.event_state.boost = 0.0
	game.event_state.start(Game.catalog.events[2])
	check(Game.production.automatic(game) < normal,"Tea break briefly reduces output")
	game.event_state.tick(30,game)
	check(Game.production.automatic(game) == normal,"Ignoring the event has no lasting penalty")
	game.event_state.start(Game.catalog.events[2])
	game.event_state.tap(game)
	check(Game.production.automatic(game) > normal,"Tapping the tea event activates the boost")

func test_scene_input() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1080,1920)
	root.add_child(viewport)
	var scene: Control = load("res://main.tscn").instantiate()
	viewport.add_child(scene)
	scene.game.state = Game.save_store.fresh()
	scene.game.checkpoint.disconnect(scene.save)
	scene.rebuild()
	await process_frame
	await process_frame
	check(scene.view.size.x >= 1000 and scene.view.size.y >= 700,"Main scene includes portrait site area")
	var p: Vector2 = scene.view.get_global_rect().get_center()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = p
	click.pressed = true
	viewport.push_input(click)
	check(scene.game.state.work == 1,"The construction area accepts mouse taps")
	scene.view._process(0.60)
	check(scene.game.state.work > 1,"Holding the construction area repeats work")
	click.pressed = false
	viewport.push_input(click)
	var progress: float = scene.game.state.work
	scene.view._process(0.60)
	check(scene.game.state.work == progress,"Releasing stops work")
	var touch := InputEventScreenTouch.new()
	touch.index = 0
	touch.pressed = true
	touch.position = p
	viewport.push_input(touch)
	check(scene.game.state.work == progress + 1,"The construction area accepts touch taps")
	touch.pressed = false
	viewport.push_input(touch)
	var shop_button: Button = scene.prices[0].button
	click.position = shop_button.get_global_rect().get_center()
	click.pressed = true
	viewport.push_input(click)
	check(scene.game.state.work == progress + 1,"Shop input cannot perform construction work")
	viewport.free()
