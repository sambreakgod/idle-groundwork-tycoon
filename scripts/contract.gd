extends RefCounted

const HOUSES := 6

static func base_pay(game) -> float:
	return float(game.site_data().pay) * pay_multiplier(game)

static func pay_multiplier(game) -> float:
	return 1.0 + game.level("pay") * 0.12

static func progress(game, units: float, pay_per_work: float, action_pay: float = 0.0) -> Dictionary:
	if game.state.done or units <= 0.0 or not is_finite(units):
		return {"work": 0.0, "stage": false, "house": false, "pay": 0.0}
	var left := float(game.stage_data()[3]) - float(game.state.work)
	var applied := minf(left, units)
	var multiplier: float = pay_multiplier(game) * (1.0 + game.level("completion_pay") * 0.03 + game.level("contracts_manager") * 0.03)
	var pay := applied * pay_per_work + action_pay
	game.company.track_work(game, game.stage_data(), applied)
	game.state.work += applied
	var finished := applied >= left
	var house_finished: bool = finished and game.state.stage + 1 == game.site_data().stages.size()
	if house_finished:
		pay += float(game.catalog.property_at(game.state.site,game.state.house).get("signoff",0.0))
	if finished:
		pay += float(game.stage_data()[4]) * multiplier * game.catalog.balance.stage_bonus
		if house_finished and game.state.house + 1 == HOUSES:
			game.state.done = true
			game.state.employed = game.level("temp")
			for role: String in game.production.CREW_POWER:
				game.state.employed += game.level(role)
			game.state.bonus = float(game.site_data().bonus) * multiplier * game.catalog.balance.contract_bonus
			pay += game.state.bonus
		elif house_finished:
			game.state.house += 1
			game.state.stage = 0
			game.state.work = 0.0
		else:
			game.state.stage += 1
			game.state.work = 0.0
	game.state.earned += pay
	game.state.revenue += pay
	game.credit(pay)
	return {"work": applied, "stage": finished, "house": house_finished, "pay": pay}
