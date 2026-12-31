extends RefCounted

const CREW_POWER := {"crew": 1.4, "grounder": 5.0, "driver": 8.0, "ganger": 13.0, "manager": 20.0, "labourer": 25.0, "hauler": 39.0, "paver": 46.0, "bricklayer": 65.0}

static func manual(game) -> float:
	var contribution: float = automatic(game) * game.catalog.balance.manual_crew_share
	return contribution + float(game.catalog.balance.manual_work) * (1.0 + game.level("dig")) * (1.0 + game.level("manual") * 0.35) * workflow(game) * game.property_output("manual")

static func automatic(game, offline: bool = false) -> float:
	return sources(game, offline).dot(Vector2.ONE)

static func automatic_income(game, offline: bool = false) -> float:
	return income_for_sources(game, sources(game, offline))

static func income_for_sources(game, output: Vector2) -> float:
	return output.dot(Vector2(game.catalog.balance.worker_pay, game.catalog.balance.machine_pay)) * game.contract.base_pay(game)

static func sources(game, offline: bool) -> Vector2:
	var crew := 0.0
	var plant := 0.0
	var activity: String = game.activity()
	for item: Dictionary in game.catalog.trades:
		var count: int = game.level(item.id)
		if count > 0:
			var specialty: float = game.catalog.balance.trade_activity_bonus if activity in item.activities else 0.0
			crew += count * float(CREW_POWER[item.id]) * (1.0 + specialty)
	for item: Dictionary in game.catalog.fleet:
		var count: int = game.level(item.id)
		if count == 0:
			continue
		if not offline and game.event_state.id == "digger" and item.art in ["micro", "excavator", "heavy_digger"]:
			continue
		plant += count * machine_power(game, item, activity)
	crew = crew * (1.0 + game.level("staff") * 0.18 + game.level("training") * 0.03) + game.level("temp") * 2.0
	crew *= (1.0 + game.level("tempo") * 0.12) * game.property_output("crew")
	plant *= (1.0 + game.level("machine") * 0.15 + game.level("fleet_capacity") * 0.03 + game.level("fleet_speed") * 0.02 + game.level("plant_manager") * 0.03) * (1.0 + game.level("plant") * 0.12)
	var boost := 1.0
	if not offline:
		if game.event_state.id == "tea":
			boost *= 0.75
		if game.event_state.boost > 0:
			boost *= 1.5
	var output: float = workflow(game) * (1.0 + game.level("capacity") * 0.10) * boost
	return Vector2(crew * game.catalog.balance.worker_work, plant * game.catalog.balance.machine_work) * output

static func machine_power(game, item: Dictionary, activity: String) -> float:
	var specialty: float = game.catalog.balance.machine_activity_bonus if activity in item.activities else 0.0
	var source: String = item.id
	if source == "dumper_3t":
		source = "dumper"
	elif source in ["mini","excavator","excavator_3t"]:
		source = "excavation"
	var access: float = game.property_output(source)
	return float(item.power) * (1.0 + specialty) * access

static func workflow(game) -> float:
	var delivery := 1.0
	if game.stage_data()[2] in ["gravel", "pipe", "chambers"] or game.activity() in ["drain","aggregate"]:
		delivery += game.level("supply") * 0.08
	var speeds: Array = game.catalog.balance.site_speed
	return float(speeds[mini(game.state.site, speeds.size() - 1)]) * (1.0 + game.level("pace") * 0.06) * (1.0 + game.state.hq * 0.10 + game.level("construction") * 0.02 + game.level("operations_manager") * 0.02) * delivery * game.milestones.multiplier(game)
