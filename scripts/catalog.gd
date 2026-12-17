extends RefCounted

static var balance: Dictionary = read_json("balance")
static var contracts: Dictionary = load_contracts()

static func load_contracts() -> Dictionary:
	var data: Dictionary = read_json("contracts")
	for index in range(data.playable.size()):
		var scales: Array = balance.workload_multipliers[index] if index < balance.workload_multipliers.size() else [balance.future_workload_multiplier]
		var stages: Array = data.playable[index].stages
		for stage_index in range(stages.size()):
			stages[stage_index][3] *= scales[mini(stage_index, scales.size() - 1)]
	return data

static var upgrades: Array = read_json("upgrades")
static var trades: Array = upgrades.filter(func(item: Dictionary) -> bool: return item.scope == "crew")
static var fleet: Array = upgrades.filter(func(item: Dictionary) -> bool: return item.scope == "machine")
static var events: Array = read_json("events")

static func read_json(key: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/" + key + ".json"))

static func title(index: int) -> String:
	return contracts.chapters[index / 5][1][index % 5]
