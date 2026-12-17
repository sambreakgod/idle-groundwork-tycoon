extends RefCounted

const CREW_POWER := {"crew": 1.4, "grounder": 5.0, "driver": 8.0, "ganger": 13.0, "manager": 20.0}

static func manual(game) -> float:
	var contribution: float = automatic(game) * game.catalog.contracts.manual_crew_share
	return contribution + float(game.catalog.contracts.work_scale) * (1.0 + game.level("dig")) * (1.0 + game.level("manual") * 0.35) * workflow(game)

static func automatic(game, offline: bool = false) -> float:
	var crew := 0.0
	var plant := 0.0
	for id: String in CREW_POWER:
		crew += game.level(id) * float(CREW_POWER[id])
	for item: Dictionary in game.catalog.upgrades:
		if item.scope == "machine":
			if not offline and game.event_state.id == "digger" and item.id in ["mini", "excavator"]:
				continue
			plant += game.level(item.id) * float(item.power)
	crew = crew * (1.0 + game.level("staff") * 0.18) + game.level("temp") * 2.0
	crew *= 1.0 + game.level("tempo") * 0.12
	plant *= (1.0 + game.level("machine") * 0.15) * (1.0 + game.level("plant") * 0.12)
	var boost := 1.0
	if not offline:
		if game.event_state.id == "tea":
			boost *= 0.75
		if game.event_state.boost > 0:
			boost *= 1.5
	return float(game.catalog.contracts.work_scale) * (crew + plant) * workflow(game) * (1.0 + game.level("capacity") * 0.10) * boost

static func workflow(game) -> float:
	var delivery := 1.0
	if game.stage_data()[2] in ["gravel", "pipe", "chambers"]:
		delivery += game.level("supply") * 0.08
	return (1.0 + game.level("pace") * 0.06) * (1.0 + game.state.hq * 0.10) * delivery
