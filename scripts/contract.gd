extends RefCounted

static func progress(game, units: float) -> Dictionary:
	if game.state.done or units <= 0.0 or not is_finite(units):
		return {"work": 0.0, "stage": false, "pay": 0.0}
	var left := float(game.stage_data()[3]) - float(game.state.work)
	var applied := minf(left, units)
	var multiplier: float = 1.0 + game.level("pay") * 0.12
	var pay: float = applied * float(game.site_data().pay) * multiplier
	game.state.work += applied
	var finished := applied >= left
	if finished:
		pay += float(game.stage_data()[4]) * multiplier
		if game.state.stage + 1 == game.site_data().stages.size():
			game.state.done = true
			game.state.employed = game.level("temp")
			for role: String in game.production.CREW_POWER:
				game.state.employed += game.level(role)
			game.state.bonus = float(game.site_data().bonus) * multiplier
			pay += game.state.bonus
		else:
			game.state.stage += 1
			game.state.work = 0.0
	game.state.earned += pay
	game.credit(pay)
	return {"work": applied, "stage": finished, "pay": pay}
