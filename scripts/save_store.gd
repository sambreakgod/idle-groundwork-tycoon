extends RefCounted

const VERSION := 4
const Contract = preload("res://scripts/contract.gd")
const VERSION_TWO_WORK := [[120,230,520,790],[800,960,1250,1600,1800],[2800,3450,4300,5400,6600]]
const LEGACY_WORK := [[20,42,58,75],[150,185,225,260,275],[395,490,545,645,750]]
const FILE := "user://groundworks.json"

static func fresh() -> Dictionary:
	return {
		"revenue": 0.0, "earned": 0.0, "bonus": 0.0, "employed": 0, "hires": 0, "purchases": 0, "partial": false,
		"version": VERSION, "ad_available": 0, "stage_workload": 0.0, "balance": 0.0, "site": 0, "house": 0, "stage": 0, "work": 0.0,
		"done": false, "levels": {}, "hq": 0, "auto": false, "spend": 25,
		"allowance": 0.0, "tutorial": 0, "sfx": 0.65, "music": 0.25,
		"reduced_motion": false, "stamp": 0
	}

static func number(value: Variant, minimum: float, maximum: float, fallback: float = 0.0) -> float:
	if (value is int or value is float) and is_finite(float(value)) and value >= minimum and value <= maximum:
		return float(value)
	return fallback

static func load_state(catalog, path: String = FILE) -> Dictionary:
	var data := fresh()
	if not FileAccess.file_exists(path):
		return data
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(path)) != OK:
		return data
	var raw: Variant = parser.data
	if not raw is Dictionary or (raw.get("version") != 1 and raw.get("version") != 2 and raw.get("version") != 3 and raw.get("version") != VERSION):
		return data
	var sites: Array = catalog.contracts.playable
	data.site = int(number(raw.get("site"), 0, sites.size() - 1))
	var stages: Array = sites[data.site].stages
	data.stage = int(number(raw.get("stage"), 0, stages.size() - 1))
	data.house = int(number(raw.get("house"), 0, Contract.HOUSES - 1))
	if raw.version < VERSION and raw.get("done") == true and data.stage == stages.size() - 1:
		# Honour old sign-offs without awarding the completion bonus again.
		data.house = Contract.HOUSES - 1
	data.done = raw.get("done") == true and data.house == Contract.HOUSES - 1 and data.stage == stages.size() - 1
	var required := float(catalog.stages_at(data.site,data.house)[data.stage][3])
	var legacy: bool = raw.version == 1
	var prior := number(raw.get("stage_workload"), 0.00001, 1e18, float(stages[data.stage][3]))
	if legacy and data.site < LEGACY_WORK.size():
		prior = LEGACY_WORK[data.site][data.stage]
	elif raw.version == 2 and data.site < VERSION_TWO_WORK.size():
		prior = VERSION_TWO_WORK[data.site][data.stage]
	data.ad_available = int(number(raw.get("ad_available"), 0, 4102444800))
	data.work = required if data.done else number(raw.get("work"),0,prior) / prior * required
	data.partial = legacy or raw.get("partial")==true
	for key in ["earned","bonus"]:
		data[key] = number(raw.get(key),0,1e18)
	# Earlier saves only tracked gross revenue for the current contract.
	data.revenue = number(raw.get("revenue"), 0, 1e18, data.earned)
	for key in ["hires","purchases","employed"]:
		data[key] = int(number(raw.get(key),0,100000))
	data.balance = number(raw.get("balance"), 0.0, 1e18)
	data.hq = int(number(raw.get("hq"), 0, 2))
	data.auto = raw.get("auto") == true and data.hq == 2
	data.spend = int(number(raw.get("spend"), 5, 75, 25))
	data.allowance = number(raw.get("allowance"), 0.0, data.balance)
	data.tutorial = int(number(raw.get("tutorial"), 0, 6))
	data.sfx = number(raw.get("sfx"), 0, 1, data.sfx)
	data.music = number(raw.get("music"), 0, 1, data.music)
	data.reduced_motion = raw.get("reduced_motion") == true
	data.stamp = int(number(raw.get("stamp"), 0, 4102444800))
	var levels: Variant = raw.get("levels")
	if levels is Dictionary:
		for item: Dictionary in catalog.upgrades:
			data.levels[item.id] = int(number(levels.get(item.id), 0, int(item.max)))
	return data

static func write(data: Dictionary, now: int, path: String = FILE) -> Error:
	var snapshot := data.duplicate(true)
	snapshot.stamp = now
	var catalog = preload("res://scripts/catalog.gd")
	snapshot.stage_workload = catalog.stages_at(data.site,data.house)[data.stage][3]
	var pending := path + ".tmp"
	var file := FileAccess.open(pending, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(snapshot))
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK:
		return error
	return DirAccess.rename_absolute(pending, path)
