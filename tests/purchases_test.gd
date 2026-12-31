extends SceneTree

const Game = preload("res://scripts/game.gd")
var checks := 0
var failed := 0

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(description)

func item(id: String) -> Dictionary:
	for entry: Dictionary in Game.catalog.upgrades:
		if entry.id == id:
			return entry
	return {}

func _initialize() -> void:
	test_offline_limits()
	test_mixed_levels()
	test_automation()
	test_availability()
	print("Purchasing checks: %d passed, %d failed" % [checks - failed, failed])
	quit(0 if failed == 0 else 1)

func test_offline_limits() -> void:
	var game := Game.new()
	game.state.hq = 2
	game.state.balance = 1e9
	var night := item("offline")
	var speed := item("offline_speed")
	var pay := item("offline_cash")
	check(game.purchase_cap(night) == 9, "Night shift still improves efficiency after reaching 24 hours")
	check(game.purchase_cap(speed) == 10, "The catalogue limit still applies to specialists")
	var expected := 0
	for n in range(9):
		expected += game.economy.price(night, n, 0)
	for amount in [0, 10, 100]:
		var order := game.quote(night, amount)
		check(order.count == 9 and order.cost == expected, "Bulk quote charges only for beneficial levels")
	var affordable := game.quote(night, 0, expected - 1)
	check(affordable.count == 8 and affordable.cost <= expected - 1, "MAX also respects the available budget")
	check(game.buy(night, 100) and game.level("offline") == 9, "Bulk purchase stops at full efficiency")
	var balance: float = game.state.balance
	for upgrade in [night, speed, pay]:
		check(game.quote(upgrade, 1).count == 0 and not game.buy(upgrade, 0), "No extra purchase for capped " + upgrade.id)
	check(game.state.balance == balance, "Rejected purchases leave the balance intact")
	check(night.max == 12 and pay.max == 10 and speed.max == 10, "Quoting never changes the shared catalogue")
	game.state.levels = {"offline": 12, "offline_speed": 8, "offline_cash": 5}
	for upgrade in [night, speed, pay]:
		check(game.purchase_cap(upgrade) == game.level(upgrade.id) and not game.buy(upgrade, 1),
			"Existing levels above the effective cap are preserved for " + upgrade.id)

func test_mixed_levels() -> void:
	var game := Game.new()
	game.state.hq = 2
	game.state.balance = 1e9
	var night := item("offline")
	var speed := item("offline_speed")
	var pay := item("offline_cash")
	game.state.levels = {"offline": 6}
	check(game.purchase_cap(speed) == 5, "Exact decimal boundary does not offer a sixth speed level")
	game.state.levels.offline = 8
	check(game.buy(speed, 0) and game.level("offline_speed") == 2, "A partial final efficiency increase is useful")
	check(game.purchase_cap(night) == 9, "Night shift can still improve pay after speed caps")
	check(game.buy(pay, 10) and game.level("offline_cash") == 2, "The two specialist caps are independent")
	check(game.purchase_cap(night) == 8 and not game.buy(night, 1), "Both bonuses and hours are now capped")
	game.state.levels = {"offline": 7, "offline_speed": 10, "offline_cash": 10}
	check(game.buy(night, 0) and game.level("offline") == 8, "A longer offline shift remains worth buying on its own")

func test_automation() -> void:
	var game := Game.new()
	game.state.hq = 2
	game.state.auto = true
	game.state.auto_scopes = {"company": true}
	game.state.allowance = 1e9
	game.state.balance = 1e9
	for upgrade: Dictionary in Game.catalog.upgrades:
		if upgrade.scope == "company" and not upgrade.get("office", false):
			game.state.levels[upgrade.id] = int(upgrade.max)
	game.state.levels.account_efficiency = 0
	game.state.levels.offline = 9
	game.state.levels.offline_speed = 0
	game.state.levels.offline_cash = 0
	game.reinvest()
	check(game.state.balance == 1e9 and game.state.allowance == 1e9,
		"Automatic buying skips all ineffective levels and office staff")
	game.state.levels.offline = 8
	game.reinvest()
	check(game.level("offline_speed") == 1 and game.state.balance < 1e9, "Automation can still buy an effective level")

func test_availability() -> void:
	var game := Game.new()
	game.state.balance = 1e9
	game.state.site = 5
	var specialist := item("offline_speed")
	check(game.upgrade_locked(specialist) and not game.buy(specialist, 1), "Reaching a later contract cannot bypass the HQ gate")
	game.state.hq = 4
	game.state.auto = true
	game.state.auto_scopes = {"machine": true}
	game.state.allowance = 1e9
	game.state.levels = {"plant_manager": 1, "auto_plant": 1}
	for machine: Dictionary in Game.catalog.fleet:
		if machine.id != "roller":
			game.state.levels[machine.id] = int(machine.max)
	var roller := item("roller")
	game.state.house = 1
	check(game.upgrade_locked(roller) and not game.buy(roller, 1) and not game.auto_buy(),
		"Neither the shop nor auto-purchasing can bypass the roller zone gate")
	game.state.house = 2
	check(not game.upgrade_locked(roller) and game.auto_buy() and game.level("roller") == 1,
		"Fleet automation can purchase the roller in Visitor Row")
