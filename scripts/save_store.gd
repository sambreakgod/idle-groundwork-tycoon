extends RefCounted

const VERSION := 5
const Catalog = preload("res://scripts/catalog.gd")
const Company = preload("res://scripts/company.gd")
const Contract = preload("res://scripts/contract.gd")
const VERSION_TWO_WORK := [[120,230,520,790],[800,960,1250,1600,1800],[2800,3450,4300,5400,6600]]
const LEGACY_WORK := [[20,42,58,75],[150,185,225,260,275],[395,490,545,645,750]]
const FILE := "user://groundworks.json"
const MAX_BYTES := 1024 * 1024
const LOCKED := ["incompatible", "damaged", "unavailable"]

static var last_load_status := "new"
static var last_write_mirrored := false

static func fresh() -> Dictionary:
	return {
		"revenue": 0.0, "earned": 0.0, "bonus": 0.0, "employed": 0, "hires": 0, "purchases": 0, "partial": false,
		"version": VERSION, "ad_available": 0, "stage_workload": 0.0, "balance": 0.0, "site": 0, "house": 0, "stage": 0, "work": 0.0,
		"done": false, "levels": {}, "hq": 0, "auto": false, "spend": 25,
		"allowance": 0.0, "tutorial": 0, "sfx": 0.65, "music": 0.25,
		"reduced_motion": false, "stamp": 0,
		"company_name": "My Groundworks", "company_colour": 0, "reserve": 0.0,
		"auto_scopes": {"company": true, "crew": true, "machine": false, "site": false},
		"lifetime_cash": 0.0, "lifetime_hires": 0, "total_work": 0.0, "excavated": 0.0,
		"drainage": 0.0, "play_seconds": 0.0, "offline_cash": 0.0, "stats_partial": false
	}

static func number(value: Variant, minimum: float, maximum: float, fallback: float = 0.0) -> float:
	if (value is int or value is float) and is_finite(float(value)) and value >= minimum and value <= maximum:
		return float(value)
	return fallback

static func _whole(value: Variant, maximum: int) -> bool:
	var n := number(value, 0, maximum, -1)
	return n >= 0 and n == floor(n)

static func _valid(raw: Dictionary, catalog, from_disk := true) -> bool:
	# Earlier versions omitted many fields. A current save must contain a
	# complete progression record, not just a parseable version number.
	if raw.get("version") == VERSION:
		if not raw.has_all(["balance", "stamp", "levels", "site", "house", "stage", "work", "stage_workload", "done"]):
			return false
		if not _whole(raw.get("hq", 0), Company.HQ_NAMES.size() - 1) or not _whole(raw.get("tutorial", 0), 6):
			return false
		if not raw.get("company_name", "") is String or not raw.get("auto_scopes", {}) is Dictionary:
			return false
		for key: String in ["earned", "bonus", "revenue", "allowance", "reserve", "lifetime_cash", "total_work", "offline_cash"]:
			if number(raw.get(key, 0), 0, 1e18, -1) < 0:
				return false
	elif not from_disk or (not raw.has("balance") and not raw.has("work") and not raw.has("levels")):
		return false
	if not _whole(raw.get("site", 0), catalog.contracts.playable.size() - 1) or not _whole(raw.get("house", 0), Contract.HOUSES - 1):
		return false
	var stages: Array = catalog.contracts.playable[int(raw.get("site", 0))].stages
	if not _whole(raw.get("stage", 0), stages.size() - 1) or not _whole(raw.get("stamp", 0), 4102444800):
		return false
	if number(raw.get("balance", 0), 0, 1e18, -1) < 0 or number(raw.get("work", 0), 0, 1e18, -1) < 0:
		return false
	if from_disk and raw.has("stage_workload"):
		var workload := number(raw.stage_workload, 0.00001, 1e18, -1)
		if workload < 0 or raw.get("work", 0) > workload:
			return false
	if not raw.get("done", false) is bool or not raw.get("levels", {}) is Dictionary:
		return false
	if raw.get("done", false) and (raw.get("stage") != stages.size() - 1 or (raw.version >= 4 and raw.get("house") != Contract.HOUSES - 1)):
		return false
	var levels: Dictionary = raw.get("levels", {})
	for item: Dictionary in catalog.upgrades:
		if levels.has(item.id) and not _whole(levels[item.id], int(item.max)):
			return false
	return true

static func _read_slot(path: String, catalog) -> Dictionary:
	if DirAccess.dir_exists_absolute(path):
		return {"status": "unavailable"}
	if not FileAccess.file_exists(path):
		return {"status": "new"}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"status": "unavailable"}
	var length := file.get_length()
	if length > MAX_BYTES:
		file.close()
		return {"status": "unavailable"}
	var contents := file.get_as_text()
	var error := file.get_error()
	file.close()
	if error != OK and error != ERR_FILE_EOF:
		return {"status": "unavailable"}
	var parser := JSON.new()
	if parser.parse(contents) != OK or not parser.data is Dictionary:
		return {"status": "damaged"}
	var raw: Dictionary = parser.data
	if not raw.has("version"):
		return {"status": "damaged"}
	if not _whole(raw.version, VERSION) or raw.version < 1:
		return {"status": "incompatible"}
	if not _valid(raw, catalog):
		return {"status": "damaged"}
	return {"status": "ok", "raw": raw}

static func _read_pair(path: String, catalog) -> Dictionary:
	var primary := _read_slot(path, catalog)
	var backup := _read_slot(path + ".bak", catalog)
	# Never downgrade a newer save, even if one copy can still be read.
	for slot: Dictionary in [primary, backup]:
		if slot.status in ["incompatible", "unavailable"]:
			return slot
	if primary.status == "ok":
		return primary
	if backup.status == "ok":
		return {"status": "recovered", "raw": backup.raw}
	return {"status": "new" if primary.status == "new" and backup.status == "new" else "damaged"}

static func load_state(catalog, path: String = FILE) -> Dictionary:
	var data := fresh()
	var result := _read_pair(path, catalog)
	last_load_status = result.status
	if last_load_status in LOCKED:
		# Keep the session read-only even if storage becomes available later.
		data._save_locked = true
	if not result.has("raw"):
		return data
	var raw: Dictionary = result.raw
	var sites: Array = catalog.contracts.playable
	data.site = int(number(raw.get("site"), 0, sites.size() - 1))
	var stages: Array = sites[data.site].stages
	data.stage = int(number(raw.get("stage"), 0, stages.size() - 1))
	data.house = int(number(raw.get("house"), 0, Contract.HOUSES - 1))
	if raw.version < 4 and raw.get("done") == true and data.stage == stages.size() - 1:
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
	data.hq = int(number(raw.get("hq"), 0, Company.HQ_NAMES.size()-1))
	data.auto = raw.get("auto") == true and data.hq >= 2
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
	if data.hq >= 2:
		data.levels.accountant = maxi(1, int(data.levels.get("accountant", 0)))
	data.company_name = Company.clean_name(str(raw.get("company_name", data.company_name)))
	data.company_colour = int(number(raw.get("company_colour"), 0, Company.COLOURS.size()-1))
	data.reserve = number(raw.get("reserve"), 0, 1e18)
	var scopes: Variant = raw.get("auto_scopes")
	if scopes is Dictionary:
		for scope: String in Company.AUTO_KEYS:
			data.auto_scopes[scope] = scopes.get(scope) == true
	data.stats_partial = raw.version < VERSION or raw.get("stats_partial") == true
	for key in ["lifetime_cash", "total_work", "excavated", "drainage", "play_seconds", "offline_cash"]:
		data[key] = number(raw.get(key), 0, 1e18, data.revenue if key == "lifetime_cash" else 0.0)
	var known_hires := int(data.levels.get("temp", 0))
	for item: Dictionary in catalog.trades:
		known_hires += int(data.levels.get(item.id, 0))
	data.lifetime_hires = int(number(raw.get("lifetime_hires"), 0, 1e12, maxi(known_hires, data.hires)))
	return data

static func write(data: Dictionary, now: int, path: String = FILE) -> Error:
	if data.get("_save_locked", false) or _read_pair(path, Catalog).status in LOCKED:
		return ERR_UNAUTHORIZED
	return _commit(data, now, path)

# Only call after explicit confirmation. Replace the mirror too so a later
# recovery cannot unexpectedly restore the previous company.
static func reset(clean: Dictionary, now: int, path: String = FILE) -> Error:
	if clean != fresh():
		return ERR_INVALID_DATA
	var error := _commit(clean, now, path)
	if error == OK:
		last_load_status = "ok"
	return error

static func _commit(data: Dictionary, now: int, path: String) -> Error:
	last_write_mirrored = false
	if not _valid(data, Catalog, false):
		return ERR_INVALID_DATA
	if DirAccess.dir_exists_absolute(path) or DirAccess.dir_exists_absolute(path + ".bak"):
		return ERR_CANT_CREATE
	var snapshot := data.duplicate(true)
	snapshot.stamp = maxi(now, int(data.stamp))
	snapshot.stage_workload = Catalog.stages_at(data.site,data.house)[data.stage][3]
	if snapshot.work > snapshot.stage_workload or snapshot.stamp > 4102444800:
		return ERR_INVALID_DATA
	var encoded := JSON.stringify(snapshot, "", true, true)
	if encoded.to_utf8_buffer().size() > MAX_BYTES:
		return ERR_INVALID_DATA
	var backup := path + ".bak"
	var pending := path + ".tmp"
	var mirror := backup + ".tmp"
	var error := _stage(pending, encoded)
	if error != OK:
		return error
	error = _stage(mirror, encoded)
	if error != OK:
		DirAccess.remove_absolute(pending)
		return error
	error = DirAccess.rename_absolute(pending, path)
	if error != OK:
		DirAccess.remove_absolute(pending)
		DirAccess.remove_absolute(mirror)
		return error
	# The primary is now durable. Reporting a failed transaction here would
	# roll back offline earnings in memory despite a successful disk commit.
	data.stamp = snapshot.stamp
	last_write_mirrored = DirAccess.rename_absolute(mirror, backup) == OK
	if not last_write_mirrored:
		DirAccess.remove_absolute(mirror)
		if FileAccess.file_exists(backup):
			DirAccess.remove_absolute(backup)
	return OK

static func _stage(pending: String, encoded: String) -> Error:
	var file := FileAccess.open(pending, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(encoded)
	file.flush()
	var error := file.get_error()
	file.close()
	if error == OK and FileAccess.get_file_as_string(pending) != encoded:
		error = ERR_FILE_CORRUPT
	if error != OK:
		DirAccess.remove_absolute(pending)
	return error
