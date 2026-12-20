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
		for property: Dictionary in data.playable[index].get("properties", []):
			for source in ["manual","crew","barrow","dumper","compactor","excavation","handler","saw","mixer","roller"]:
				var key: String = source+"_stages"
				if property.has(key):
					property[key] = property[key].map(func(stage: float) -> int: return int(stage))
			if property.has("runs"):
				load_drainage_layout(property)
			var quantities: Array = property.get("quantities",[])
			var property_stages := stages.duplicate(true)
			for stage_index in range(stages.size()):
				var factor: float = property.workload[stage_index]
				var stage: Array = property_stages[stage_index]
				stage[0] = property.get("stages_named", {}).get(str(stage_index), stage[0])
				stage[3] *= factor
				stage[6] = quantities[stage_index] if not quantities.is_empty() else maxf(1.0,roundf(stage[6]*factor))
			property.stages = property_stages
	return data

static func load_drainage_layout(property: Dictionary) -> void:
	var links := {}
	for run: Array in property.runs:
		var point := Vector2i(int(run[0]),int(run[1]))
		var end := Vector2i(int(run[2]),int(run[3]))
		var direction := (end-point).sign()
		if not links.has(point):
			links[point] = []
		while point != end:
			var next := point+direction
			if not links.has(next):
				links[next] = []
			if next not in links[point]:
				links[point].append(next)
				links[next].append(point)
			point = next
	property.links = links
	var chambers: Array[Vector2i] = []
	for cell: Array in property.chambers:
		chambers.append(Vector2i(int(cell[0]),int(cell[1])))
	property.chamber_cells = chambers

static var upgrades: Array = read_json("upgrades")
static var trades: Array = upgrades.filter(func(item: Dictionary) -> bool: return item.scope == "crew")
static var fleet: Array = upgrades.filter(func(item: Dictionary) -> bool: return item.scope == "machine")
static var events: Array = read_json("events")

static func read_json(key: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/" + key + ".json"))

static func title(index: int) -> String:
	return contracts.chapters[index / 5][1][index % 5]


static func property_at(site: int, house: int) -> Dictionary:
	var properties: Array = contracts.playable[site].get("properties", [])
	return properties[house] if house < properties.size() else {}

static func stages_at(site: int, house: int) -> Array:
	return property_at(site, house).get("stages", contracts.playable[site].stages)


static func work_unit(site: int) -> String:
	return contracts.playable[site].get("work_unit","house")
