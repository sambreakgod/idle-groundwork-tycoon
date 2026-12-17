extends RefCounted

static var contracts: Dictionary = read_json("contracts")
static var upgrades: Array = read_json("upgrades")
static var events: Array = read_json("events")

static func read_json(key: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/" + key + ".json"))

static func title(index: int) -> String:
	return contracts.chapters[index / 5][1][index % 5]
