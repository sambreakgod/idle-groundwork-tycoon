extends RefCounted

const HQ_NAMES := ["Garden shed", "Site cabin", "Small company office", "Construction yard", "Machinery depot", "Corporate headquarters"]
const COLOURS := ["#e6b33e", "#3c82bb", "#38856c", "#b54e49", "#7858a4", "#53606b"]
const COLOUR_NAMES := ["Yellow", "Blue", "Green", "Red", "Purple", "Slate"]
const GROUPS := {
	"Workforce": ["manual", "staff", "training", "construction"],
	"Machinery": ["machine", "fleet_capacity", "fleet_speed", "fleet_discount"],
	"Finance": ["pay", "discount", "completion_pay", "recruit_discount"],
	"Automation": ["auto_recruit", "auto_plant", "auto_site", "account_efficiency"],
	"Offline progression": ["offline", "offline_speed", "offline_cash"]
}
const STAFF := ["accountant", "recruiter", "contracts_manager", "plant_manager", "operations_manager"]
const AUTO_KEYS := ["company", "crew", "machine", "site"]

static func staff_level(game, id: String) -> int:
	# The original office included an accountant; its first level remains free.
	return maxi(1, game.level(id)) if id == "accountant" and game.state.hq >= 2 else game.level(id)

static func available(game, item: Dictionary) -> bool:
	var site := int(item.get("site", 0))
	var unlocked := int(game.state.site) > site or (int(game.state.site) == site and int(game.state.house) >= int(item.get("zone", 0)))
	return unlocked and game.state.hq >= int(item.get("hq", 0))

static func automation_available(game, scope: String) -> bool:
	match scope:
		"company": return game.state.hq >= 2
		"crew": return game.state.hq >= 2 # Original accountant can recruit.
		"machine": return staff_level(game, "plant_manager") > 0 and game.level("auto_plant") > 0
		"site": return staff_level(game, "operations_manager") > 0 and game.level("auto_site") > 0
	return false

static func owned_staff(game) -> int:
	var total := 0
	for id: String in STAFF:
		total += int(staff_level(game, id) > 0)
	return total

static func fleet_units(game) -> int:
	var total := 0
	for item: Dictionary in game.catalog.fleet:
		total += game.level(item.id)
	return total

static func clean_name(value: String) -> String:
	var cleaned := value.strip_edges().replace("\n", " ").replace("\r", " ").replace("\t", " ").substr(0, 24)
	return "My Groundworks" if cleaned.is_empty() else cleaned

static func track_work(game, stage: Array, applied: float) -> void:
	game.state.total_work += applied
	if stage.size() < 8 or float(stage[3]) <= 0.0:
		return
	var quantity := applied / float(stage[3]) * float(stage[6])
	var description := str(stage[7]).to_lower()
	if "soil excavated" in description:
		game.state.excavated += quantity
	if "drainage laid" in description or "drainage installed" in description:
		game.state.drainage += quantity

static func discount(game, item: Dictionary) -> float:
	var extra := 0.0
	if item.scope == "crew":
		extra = game.level("recruit_discount") * 0.015
	elif item.scope == "machine":
		extra = game.level("fleet_discount") * 0.015
	return extra
