extends RefCounted

const Catalog = preload("res://scripts/catalog.gd")

var id := ""
var timer := 0.0
var boost := 0.0
var cooldown: float = Catalog.balance.events.interval_min
var hits := 0
var target := 0
var definition: Dictionary

func start(item: Dictionary) -> void:
	definition = item
	id = item.id
	timer = float(item.duration)
	hits = int(item.hits)
	target = randi_range(0, 2)

func clear() -> void:
	id = ""
	cooldown = randf_range(Catalog.balance.events.interval_min, Catalog.balance.events.interval_max)

func tick(delta: float, game) -> void:
	boost = maxf(0.0, boost - delta)
	if not id.is_empty():
		timer -= delta
		if timer <= 0 or game.state.done:
			clear()
		return
	if game.state.done or game.state.tutorial < 6:
		return
	cooldown -= delta
	if cooldown > 0:
		return
	var available: Array[Dictionary] = []
	for item: Dictionary in game.catalog.events:
		if game.state.site >= item.site and (item.id != "digger" or game.level("mini") + game.level("excavator") > 0):
			available.append(item)
	start(available.pick_random())

func tap(game) -> bool:
	if id.is_empty() or game.state.done:
		return false
	hits -= 1
	if hits > 0:
		return true
	var reward := 0.0
	match id:
		"apprentice":
			reward = float(game.site_data().pay) * Catalog.balance.events.cash_work_units
		"digger", "tea":
			boost = Catalog.balance.events.boost_seconds
	clear()
	game.credit(reward)
	game.feedback.emit("event", reward)
	game.checkpoint.emit()
	return true
