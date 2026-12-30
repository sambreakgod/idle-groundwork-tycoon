extends RefCounted

const GOALS := [
	["Hire five employees", 5],
	["Purchase an excavator", 1],
	["Complete five contracts", 5],
	["Earn £10,000 in contract revenue", 10000],
	["Own five fleet vehicles", 5],
	["Upgrade headquarters", 1],
	["Earn £1,000 lifetime", 1000],
	["Earn £10,000 lifetime", 10000],
	["Earn £100,000 lifetime", 100000],
	["Become a millionaire (lifetime earnings)", 1000000],
	["Hire ten workers", 10],
	["Hire fifty workers", 50],
	["Own ten machines", 10],
	["Reach corporate headquarters", 5],
	["Paint the first parking bay", 1],
]

static func progress(game) -> Array:
	var employees := 0
	for role: String in game.production.CREW_POWER:
		employees += game.level(role)
	return [
		employees,
		int(game.has_excavator()),
		int(game.state.site) + int(game.state.done),
		int(game.state.revenue),
		game.machine_count(),
		int(game.state.hq),
		int(game.state.lifetime_cash),
		int(game.state.lifetime_cash),
		int(game.state.lifetime_cash),
		int(game.state.lifetime_cash),
		int(game.state.lifetime_hires),
		int(game.state.lifetime_hires),
		game.company.fleet_units(game),
		int(game.state.hq),
		int(game.catalog.contracts.playable.size() > 5 and game.signed_off_houses(5) > 0),
	]

static func multiplier(game) -> float:
	# Keep early contracts on their existing curve. The bonus applies from Patio onward.
	if game.state.site < 3:
		return 1.0
	var values := progress(game)
	var earned := 0
	for index in range(GOALS.size()):
		earned += int(values[index] >= int(GOALS[index][1]))
	return 1.0 + earned * float(game.catalog.balance.milestone_bonus)
