extends SceneTree

const Game = preload("res://scripts/game.gd")
var checks := 0
var failures := 0

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(description)

func eligible(game) -> Array:
	return game.event_state.candidates(game).map(func(item): return item.id)

func _initialize() -> void:
	var game := Game.new()
	var events := game.event_state
	var config: Dictionary = Game.catalog.balance.events
	events.tick(config.interval_max, game)
	check(events.id.is_empty() and events.cooldown == config.interval_min, "Tutorial pauses events")
	game.state.tutorial = 6
	check("biscuit" in eligible(game) and "cone" not in eligible(game), "Garden events")
	game.state.site = 1
	check("cone" in eligible(game) and "key" not in eligible(game), "Driveway events")
	check("digger" not in eligible(game), "No breakdown without a digger")
	game.state.levels.mini = 1
	check("digger" in eligible(game), "Owned digger enables repairs")
	game.state.site = 2
	check("key" in eligible(game), "Key unlocks at drainage")
	game.state.done = true
	events.tick(config.interval_max, game)
	check(events.id.is_empty(), "No events on signed-off sites")
	game.state.done = false
	events.tick(config.interval_min, game)
	check(not events.id.is_empty(), "First event starts after cooldown")
	var expired := events.id
	events.tick(events.timer, game)
	check(events.id.is_empty() and not events.tap(game), "Expired event rejects taps")
	check(expired not in eligible(game), "Expired event cannot repeat immediately")
	check(events.cooldown >= config.interval_min and events.cooldown <= config.interval_max, "Cooldown in range")
	check(game.state.balance == 0 and events.boost == 0, "Expiry pays nothing")

	for item: Dictionary in Game.catalog.events:
		var normal := Game.production.automatic(game)
		var before := float(game.state.balance)
		events.start(item)
		if item.id in ["biscuit", "cone", "key"]:
			check(Game.production.automatic(game) == normal, item.id + " leaves idle work alone")
		for tap in range(int(item.hits) - 1):
			check(events.tap(game) and events.id == item.id, item.id + " needs all taps")
			check(game.state.balance == before and events.boost == 0, "No partial reward")
		check(events.tap(game) and not events.tap(game), item.id + " only pays once")
		check(item.id not in eligible(game), item.id + " cannot repeat after success")
		if item.id in ["apprentice", "biscuit", "key"]:
			var cash := float(game.site_data().pay) * float(config.cash_work_units)
			check(is_equal_approx(game.state.balance - before, cash) and events.boost == 0, item.id + " pays cash")
		else:
			check(game.state.balance == before and events.boost == config.boost_seconds, item.id + " boosts crew")
			check(Game.production.automatic(game, true) == normal, "No offline boost")
			events.tick(config.boost_seconds, game)
			check(Game.production.automatic(game) == normal, "Boost expires")
	print("Site events: %d passed, %d failed" % [checks - failures, failures])
	quit(1 if failures else 0)
