extends RefCounted

static func settle(game, now: int) -> Dictionary:
	var previous := int(game.state.stamp)
	if now <= previous:
		return {}
	# Consume this interval once, even if the shift is capped or nobody can work.
	# The caller keeps a pre-settlement checkpoint until the write succeeds.
	game.state.stamp = now
	var elapsed := now - previous
	if previous <= 0 or elapsed < 15 or game.state.done:
		return {}
	var balance := float(game.state.balance)
	var stages := 0
	var houses := 0
	var tuning: Dictionary = game.catalog.balance.offline
	var hours := mini(tuning.max_hours, tuning.base_hours + game.level("offline") * tuning.hours_per_level)
	var remaining := float(mini(elapsed, hours * 3600))
	var efficiency := minf(1.0, tuning.efficiency + game.level("offline") * tuning.efficiency_per_level + game.level("offline_speed") * 0.03)
	var pay_efficiency := minf(1.0, tuning.efficiency + game.level("offline") * tuning.efficiency_per_level + game.level("offline_cash") * 0.03)
	var work := 0.0
	while remaining > 0.0 and not game.state.done:
		var output: Vector2 = game.production.sources(game, true)
		var rate := output.dot(Vector2.ONE) * efficiency
		if rate <= 0.0:
			break
		var needed := float(game.stage_data()[3]) - float(game.state.work)
		var result: Dictionary = game.contract.progress(game, minf(needed, remaining * rate), game.production.income_for_sources(game, output) * pay_efficiency / rate)
		stages += int(result.stage)
		houses += int(result.house)
		if result.work <= 0 and not result.stage:
			break
		work += float(result.work)
		remaining -= float(result.work) / rate
	if work <= 0.0:
		return {}
	game.state.offline_cash += float(game.state.balance) - balance
	return {"elapsed": elapsed, "work": work, "cash": float(game.state.balance) - balance,
		"stages": stages, "houses": houses, "done": game.state.done}
