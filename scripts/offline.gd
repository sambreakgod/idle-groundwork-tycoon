extends RefCounted

static func settle(game, now: int) -> Dictionary:
	var elapsed := now - int(game.state.stamp)
	if game.state.stamp <= 0 or elapsed < 15 or game.state.done:
		return {}
	var balance := float(game.state.balance)
	var stages := int(game.state.stage)
	var remaining := float(mini(elapsed, mini(24, 8 + game.level("offline") * 2) * 3600))
	var efficiency := minf(1.0, 0.55 + game.level("offline") * 0.05)
	var work := 0.0
	while remaining > 0.0 and not game.state.done:
		var rate: float = game.production.automatic(game, true) * efficiency
		if rate <= 0.0:
			break
		var needed := float(game.stage_data()[3]) - float(game.state.work)
		var result: Dictionary = game.contract.progress(game, minf(needed, remaining * rate))
		if result.work <= 0:
			break
		work += float(result.work)
		remaining -= float(result.work) / rate
	if work <= 0.0:
		return {}
	return {"elapsed": elapsed, "work": work, "cash": float(game.state.balance) - balance,
		"stages": int(game.state.stage) - stages + int(game.state.done), "done": game.state.done}
