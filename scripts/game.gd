extends RefCounted

signal checkpoint
signal feedback(kind: String, amount: float)
signal structure_changed

const catalog = preload("res://scripts/catalog.gd")
const economy = preload("res://scripts/economy.gd")
const production = preload("res://scripts/production.gd")
const contract = preload("res://scripts/contract.gd")
const save_store = preload("res://scripts/save_store.gd")
const offline = preload("res://scripts/offline.gd")
const milestones = preload("res://scripts/milestones.gd")
const Events = preload("res://scripts/events.gd")
static var HQ_COSTS: Array = catalog.balance.headquarters_prices
const company = preload("res://scripts/company.gd")
const HQ_NAMES := company.HQ_NAMES

var state := save_store.fresh()
var event_state := Events.new()

func site_data() -> Dictionary:
	return catalog.contracts.playable[state.site]

func stage_data() -> Array:
	return catalog.stages_at(state.site,state.house)[state.stage]

func property_output(source: String) -> float:
	var property := catalog.property_at(state.site,state.house)
	var stages: Array = property.get(source+"_stages", [])
	return float(property.get(source,1.0)) if stages.is_empty() or state.stage in stages else 1.0

func signed_off_houses(site: int) -> int:
	if site < state.site or (site == state.site and state.done):
		return contract.HOUSES
	return state.house if site == state.site else 0

func activity() -> String:
	var stage := stage_data()
	return stage[5] if stage.size() > 5 else ""

func has_excavator() -> bool:
	return level("mini") + level("excavator") + level("excavator_3t") > 0

func machine_count() -> int:
	var owned := 0
	for item: Dictionary in catalog.fleet:
		owned += int(level(item.id) > 0)
	return owned

func operator_for(item: Dictionary) -> String:
	if level(item.id) == 0:
		return "Unassigned"
	var role: String = item.operator
	if level(role) > 0:
		return {"labourer":"General labourers","driver":"Plant operators","hauler":"Dumper drivers","grounder":"Groundworkers","bricklayer":"Bricklayers","paver":"Paving specialists"}.get(role, "Site crew")
	return "Site crew" if milestones.progress(self)[0] > 0 else "Company owner"

func level(id: String) -> int:
	return maxi(1, int(state.levels.get(id, 0))) if id == "accountant" and state.hq >= 2 else int(state.levels.get(id, 0))

func credit(amount: float) -> void:
	state.balance += amount
	state.lifetime_cash += amount
	if state.auto:
		state.allowance += amount * state.spend / 100.0

func manual(held: bool = false) -> void:
	if state.done:
		return
	var tutorial_step: bool = state.tutorial == 0 or (state.tutorial == 1 and held)
	if tutorial_step:
		state.tutorial += 1
	var work := production.manual(self)
	if held:
		advance(work,true,contract.base_pay(self)*catalog.balance.manual_pay)
	else:
		advance(work,true,0.0,catalog.balance.tap_pay)
	if tutorial_step:
		checkpoint.emit()

func advance(work: float, by_hand: bool, pay_per_work: float, action_pay: float = 0.0) -> void:
	var result := contract.progress(self,work,pay_per_work,action_pay)
	if result.stage:
		if state.tutorial == 5:
			state.tutorial = 6
		if state.done:
			event_state.clear()
		if state.done:
			feedback.emit("contract", result.pay)
		elif result.house:
			feedback.emit("house", result.pay)
		else:
			feedback.emit("stage", result.pay)
		checkpoint.emit()
		if state.done:
			structure_changed.emit()
	elif by_hand and result.work > 0:
		feedback.emit("work", result.pay)

func tick(delta: float) -> void:
	state.play_seconds += delta
	event_state.tick(delta, self)
	var output := production.sources(self, false)
	var rate := output.dot(Vector2.ONE)
	if rate > 0.0:
		advance(rate * delta, false, production.income_for_sources(self, output) / rate)
	if state.tutorial == 4 and rate > 0.0:
		state.tutorial = 5
		checkpoint.emit()

static func _levels_to_cap(base: float, increment: float, cap: float) -> int:
	if increment <= 0.0 or base >= cap:
		return 0
	# Decimal rates can round a whole level slightly upwards.
	return ceili((cap - base) / increment - 1e-9)

func purchase_cap(item: Dictionary) -> int:
	var limit := int(item.max)
	if item.id not in ["offline", "offline_speed", "offline_cash"]:
		return limit
	var tuning: Dictionary = catalog.balance.offline
	# Match the specialist bonus in offline.settle. Night shift helps both
	# channels, so it remains useful until the lower one and the hours cap out.
	var specialist_rate := 0.03
	var useful: int
	if item.id == "offline":
		var lower_rate: float = tuning.efficiency + mini(level("offline_speed"), level("offline_cash")) * specialist_rate
		useful = maxi(_levels_to_cap(tuning.base_hours, tuning.hours_per_level, tuning.max_hours),
			_levels_to_cap(lower_rate, tuning.efficiency_per_level, 1.0))
	else:
		var base_rate: float = tuning.efficiency + level("offline") * tuning.efficiency_per_level
		useful = _levels_to_cap(base_rate, specialist_rate, 1.0)
	# Keep existing levels in older saves even if their bonuses now overlap.
	return maxi(level(item.id), mini(limit, useful))

func quote(item: Dictionary, amount: int, budget: float = -1.0) -> Dictionary:
	var cap := purchase_cap(item)
	if cap < int(item.max):
		# MAX buys and automation use the same cap without editing the catalogue.
		item = item.duplicate()
		item.max = cap
	return economy.quote(item, level(item.id), amount, state.balance if budget < 0 else budget, level("discount"), company.discount(self, item))

func upgrade_locked(item: Dictionary) -> bool:
	return not company.available(self, item)

func buy(item: Dictionary, amount: int, automatic: bool = false) -> bool:
	if upgrade_locked(item) or (state.done and item.scope == "site"):
		return false
	var budget := minf(maxf(0.0, state.balance - state.reserve), state.allowance) if automatic else float(state.balance)
	var order := quote(item, amount, budget)
	if order.count <= 0 or order.cost > budget:
		return false
	state.balance -= order.cost
	state.allowance = minf(state.balance, state.allowance - (order.cost if automatic else 0))
	if item.scope == "crew" or item.id == "temp":
		state.lifetime_hires += order.count
	elif item.get("office", false) and level(item.id) == 0:
		state.lifetime_hires += 1
	if not state.done:
		if item.scope=="crew" or item.id=="temp":
			state.hires += order.count
		if item.scope=="machine":
			state.purchases += order.count
	state.levels[item.id] = level(item.id) + order.count
	if state.tutorial == 2 and item.id == "dig":
		state.tutorial = 3
	if state.tutorial == 3 and item.id == "crew":
		state.tutorial = 4
	if not automatic:
		feedback.emit("purchase", 0)
	checkpoint.emit()
	return true

func reinvest() -> void:
	if not state.auto or state.hq < 2:
		return
	var purchases := 1 + maxi(0, level("accountant") - 1) + level("account_efficiency")
	for attempt in range(purchases):
		if not auto_buy():
			break
	if level("recruiter") > 0 and level("auto_recruit") > 0:
		for attempt in range(level("recruiter")):
			if not auto_buy("crew"):
				break

func auto_buy(only_scope: String = "") -> bool:
	var choice: Dictionary = {}
	var lowest := INF
	var budget := minf(maxf(0.0, state.balance - state.reserve), state.allowance)
	for item: Dictionary in catalog.upgrades:
		if item.get("office", false) or item.id in ["auto_recruit", "auto_plant", "auto_site", "account_efficiency"]:
			continue
		if (not only_scope.is_empty() and item.scope != only_scope) or upgrade_locked(item):
			continue
		if not state.auto_scopes.get(item.scope, false) or not company.automation_available(self, item.scope):
			continue
		if state.done and item.scope == "site":
			continue
		var order := quote(item, 1, budget)
		if order.count == 1 and order.cost <= budget and order.cost < lowest:
			choice = item
			lowest = order.cost
	return not choice.is_empty() and buy(choice, 1, true)

func expand_hq() -> bool:
	if state.hq >= HQ_COSTS.size() or state.balance < HQ_COSTS[state.hq]:
		return false
	state.balance -= HQ_COSTS[state.hq]
	state.allowance = minf(state.allowance, state.balance)
	state.hq += 1
	if state.hq == 2:
		state.levels.accountant = 1
		state.lifetime_hires += 1
	feedback.emit("purchase", 0)
	checkpoint.emit()
	structure_changed.emit()
	return true

func start_next() -> bool:
	if not state.done or state.site + 1 >= catalog.contracts.playable.size():
		return false
	for item: Dictionary in catalog.upgrades:
		if item.scope == "site":
			state.levels.erase(item.id)
	state.earned = 0.0
	state.bonus = 0.0
	state.partial = false
	state.purchases = 0
	state.hires = 0
	state.employed = 0
	state.site += 1
	state.house = 0
	state.stage = 0
	state.work = 0.0
	state.done = false
	state.tutorial = 6
	event_state = Events.new()
	checkpoint.emit()
	structure_changed.emit()
	return true
