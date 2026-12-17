extends RefCounted

static func base_pay(game) -> float:
	return float(game.site_data().pay) * pay_multiplier(game)

static func pay_multiplier(game) -> float:
	return 1.0 + game.level("pay") * 0.12

static func progress(game, units: float, pay_per_work: float) -> Dictionary:
	if game.state.done or units <= 0.0 or not is_finite(units):
		return {"work": 0.0, "stage": false, "pay": 0.0}
	var left := float(game.stage_data()[3]) - float(game.state.work)
	var applied := minf(left, units)
	var multiplier := pay_multiplier(game)
	var pay := applied * pay_per_work
	game.state.work += applied
	var finished := applied >= left
	if finished:
		pay += float(game.stage_data()[4]) * multiplier * game.catalog.balance.stage_bonus
		if game.state.stage + 1 == game.site_data().stages.size():
			game.state.done = true
			game.state.employed = game.level("temp")
			for role: String in game.production.CREW_POWER:
				game.state.employed += game.level(role)
			game.state.bonus = float(game.site_data().bonus) * multiplier * game.catalog.balance.contract_bonus
			pay += game.state.bonus
		else:
			game.state.stage += 1
			game.state.work = 0.0
	game.state.earned += pay
	game.state.revenue += pay
	game.credit(pay)
	return {"work": applied, "stage": finished, "pay": pay}
