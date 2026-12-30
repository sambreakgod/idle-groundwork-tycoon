extends RefCounted

const Catalog = preload("res://scripts/catalog.gd")

var id := ""
var previous_id := ""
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
	if not id.is_empty():
		previous_id = id
	id = ""
	definition = {}
	timer = 0.0
	hits = 0
	cooldown = randf_range(Catalog.balance.events.interval_min, Catalog.balance.events.interval_max)

func candidates(game) -> Array[Dictionary]:
	var available: Array[Dictionary] = []
	for item: Dictionary in game.catalog.events:
		if item.id == previous_id or game.state.site < item.site:
			continue
		if item.id == "digger" and not game.has_excavator():
			continue
		available.append(item)
	return available

func tick(delta: float, game) -> void:
	boost = maxf(0.0, boost - delta)
	if game.state.done or game.state.tutorial < 6:
		if not id.is_empty():
			clear()
		return
	if not id.is_empty():
		timer -= delta
		if timer <= 0:
			clear()
		return
	cooldown -= delta
	if cooldown > 0:
		return
	var available := candidates(game)
	if available.is_empty():
		clear()
	else:
		start(available.pick_random())

func tap(game) -> bool:
	if id.is_empty() or game.state.done:
		return false
	hits -= 1
	if hits > 0:
		return true
	var reward := 0.0
	match definition.reward:
		"cash":
			reward = float(game.site_data().pay) * Catalog.balance.events.cash_work_units
		"boost":
			boost = Catalog.balance.events.boost_seconds
	clear()
	game.credit(reward)
	game.feedback.emit("event", reward)
	game.checkpoint.emit()
	return true
