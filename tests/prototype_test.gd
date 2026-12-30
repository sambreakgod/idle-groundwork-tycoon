extends SceneTree

const Game = preload("res://scripts/game.gd")
const TEST_SAVE := "user://groundworks-prototype-test.json"

var passed := 0
var failures: Array[String] = []

func check(condition: bool, description: String) -> void:
	if condition:
		passed += 1
	else:
		failures.append(description)
		push_error(description)

func item(id: String) -> Dictionary:
	for upgrade: Dictionary in Game.catalog.upgrades:
		if upgrade.id == id:
			return upgrade
	return {}

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	test_campaign()
	test_car_park()
	test_properties()
	test_driveways()
	test_drainage()
	test_patios()
	test_extension_properties()
	test_shop()
	test_company()
	test_offline()
	test_events()
	test_pacing()
	test_expansion()
	await test_scene_input()
	print("Prototype checks: %d passed, %d failed" % [passed,failures.size()])
	quit(0 if passed > 0 and failures.is_empty() else 1)

func test_campaign() -> void:
	var game := Game.new()
	check(Game.catalog.contracts.chapters.size() == 6 and Game.catalog.contracts.playable.size() == 6,"Six playable jobs across a six-chapter catalogue")
	check(not game.start_next(),"Cannot skip a contract")
	game.manual()
	check(is_equal_approx(game.state.work,0.11) and is_equal_approx(game.state.balance,1.0) and game.state.tutorial == 1,"Tap earns cash, adds work and teaches hold")
	for i in range(309):
		game.manual(true)
	check(game.state.tutorial == 2 and game.buy(item("dig"),1),"Hold leads to an affordable first upgrade")
	for i in range(950):
		game.manual()
	check(game.buy(item("crew"),1),"Crew can be bought with early work earnings")
	var work := float(game.state.work)
	var money := float(game.state.balance)
	game.tick(0.5)
	check(game.state.work > work and game.state.balance > money,"Hired crew adds work and income")
	check(game.state.tutorial == 5,"Tutorial acknowledges automation")
	var signoff := Game.new()
	signoff.state.site = 4
	signoff.state.stage = signoff.site_data().stages.size()-1
	signoff.state.work = signoff.stage_data()[3]-0.001
	signoff.manual()
	check(signoff.state.house == 1 and signoff.state.balance == 1205.0 and signoff.state.earned == 1205.0,
		"A finishing tap earns the full £1 alongside the stage and property bonuses")
	var jobs_finished := 0
	for site in range(Game.catalog.contracts.playable.size()):
		var stages: Array = game.site_data().stages
		for house in range(Game.contract.HOUSES):
			for segment in range(stages.size()):
				game.advance(float(game.stage_data()[3]),false,game.contract.base_pay(game)*0.30)
				if segment < stages.size()-1:
					check(game.state.stage == segment+1 and game.state.house == house,
						"Advance within contract %d, house %d, stage %d" % [site,house,segment])
			if house < Game.contract.HOUSES-1:
				check(game.state.house == house+1 and game.state.stage == 0 and game.state.work == 0,
					"Next house starts from its first stage")
				check(not game.state.done and game.state.bonus == 0 and not game.start_next(),
					"Partial estate cannot sign off or earn the contract bonus")
		check(game.state.done and game.state.bonus > 0,"Sign off only after House 6")
		if game.state.done:
			jobs_finished += 1
		var saved_balance := float(game.state.balance)
		game.tick(60)
		check(game.state.site == site and game.state.balance == saved_balance,"A completed contract awaits confirmation")
		if site < 2:
			check(game.buy(item("manual"),1),"Permanent upgrade can be bought from contract earnings")
			check(game.buy(item("barrow"),1),"Machinery can be bought from contract earnings")
		if site < Game.catalog.contracts.playable.size()-1:
			check(game.start_next(),"Confirm next contract")
			var carried := mini(site+1,2)
			check(game.level("crew") == 1 and game.level("manual") == carried and game.level("barrow") == carried and game.level("dig") == 0,"Carry employees, company upgrades and machinery across sites, reset temporary upgrades")
	check(game.milestones.progress(game)[2] == 6 and game.milestones.multiplier(game) > 1.0, "The chapter one milestone remains earned after Car Park")
	check(jobs_finished == 6 and not game.start_next(),"All six contracts are completable and the seventh stays locked")

func test_car_park() -> void:
	var game := Game.new()
	# An existing chapter-one save can begin the new contract and keep its fleet.
	game.state.site = 4
	game.state.house = 5
	game.state.stage = 8
	game.state.done = true
	game.state.balance = 90000
	game.state.levels.dumper_3t = 1
	check(Game.save_store.write(game.state,1700000000,TEST_SAVE) == OK,"Save the completed extension contract")
	game.state = Game.save_store.load_state(Game.catalog,TEST_SAVE)
	check(game.start_next() and game.state.site == 5 and game.level("dumper_3t") == 1,
		"Older completed campaigns can begin Car Park without losing the fleet")
	check(game.catalog.work_unit(5) == "zone" and game.site_data().properties.size() == 6,
		"Car Park contains six zones at one site")
	var roller := item("roller")
	check(game.upgrade_locked(roller) and not game.buy(roller,1),"Trial Bay can finish before the roller unlocks")
	var plot: Control = preload("res://scripts/plot.gd").new()
	plot.house_index = 0
	for stage in range(game.site_data().stages.size()):
		game.state.stage = stage
		game.state.work = game.stage_data()[3]*0.6
		plot.update_plot(game)
		check(plot.completed > 0 and plot.completed < plot.cells.size() and
			plot.surface_at(plot.cells[0]) == game.stage_data()[2] and plot.surface_at(plot.cells[-1]) == game.stage_data()[1],
			"Trial Bay shows partial work for stage %d" % (stage+1))
	game.state.work = game.stage_data()[3]-0.001
	var cash := float(game.state.balance)
	game.manual()
	check(game.state.house == 1 and game.state.stage == 0 and game.state.balance == cash+1071.0,
		"Painting the first bay pays £1, a stage bonus and a sign-off bonus")
	plot.update_plot(game)
	check(plot.surface_at(plot.cells[-1]) == "park_marked" and game.milestones.progress(game)[-1] == 1,
		"The first painted bay remains visible and earns a company milestone")
	plot.free()
	check(game.upgrade_locked(roller),"The road roller stays locked through the accessible bays")
	game.state.house = 2
	game.state.stage = 2
	check(game.buy(roller,1) and game.level("roller") == 1,"Visitor Row unlocks the road roller")
	check(is_equal_approx(game.production.machine_power(game,roller,game.activity()),112*1.2*1.25),
		"Visitor Row gives the roller its compaction advantage")
	check(Game.save_store.write(game.state,1700000001,TEST_SAVE) == OK,"Save work in an active parking zone")
	game.state = Game.save_store.load_state(Game.catalog,TEST_SAVE)
	check(game.state.site == 5 and game.state.house == 2 and game.state.stage == 2 and game.level("roller") == 1,
		"Reload keeps the active zone and the owned roller")
	DirAccess.remove_absolute(TEST_SAVE)
	DirAccess.remove_absolute(TEST_SAVE + ".bak")

func test_properties() -> void:
	var game := Game.new()
	var profiles: Array = game.site_data().properties
	check(profiles.size() == Game.contract.HOUSES,"Garden Clearance has six property briefs")
	var start_work := float(game.stage_data()[3])
	var start_manual := Game.production.manual(game)
	var start_barrow := Game.production.machine_power(game,item("barrow"),game.activity())
	game.state.house = 1
	check(game.stage_data()[3] > start_work and game.stage_data()[0] == "Clear the side passage",
		"Narrow Gate has its own workload and stage")
	check(is_equal_approx(Game.production.manual(game),start_manual*1.18),
		"Narrow Gate gives the advertised hand-work bonus")
	check(is_equal_approx(Game.production.machine_power(game,item("barrow"),game.activity()),start_barrow*0.75),
		"Narrow Gate applies its wheelbarrow penalty")
	game.state.house = 2
	check(is_equal_approx(Game.production.machine_power(game,item("barrow"),game.activity()),start_barrow*1.30),
		"Rubble Yard rewards the wheelbarrow during clearance")
	game.state.stage = 3
	check(is_equal_approx(Game.production.machine_power(game,item("barrow"),game.activity()),start_barrow),
		"Rubble Yard wheelbarrow bonus ends before turf")
	game.state.house = 4
	game.state.levels.crew = 1
	var turf := Game.production.sources(game,true).x
	game.state.stage = 2
	check(is_equal_approx(turf,Game.production.sources(game,true).x*1.20),
		"Wide Lawn crew bonus also applies offline during turf laying")

	game.state = Game.save_store.fresh()
	for house in range(Game.contract.HOUSES):
		game.state.stage = game.site_data().stages.size()-1
		game.state.work = game.stage_data()[3]-0.01
		var expected: float = float(profiles[house].signoff) + float(game.stage_data()[4])*Game.catalog.balance.stage_bonus
		var result: Dictionary = Game.contract.progress(game,1.0,0.0)
		check(result.house and game.signed_off_houses(0) == house+1 and
			is_equal_approx(result.pay,expected + (game.state.bonus if game.state.done else 0.0)),
			"House %d grants one sign-off and the correct payment" % (house+1))
	check(Game.contract.progress(game,1.0,0.0).pay == 0.0,"Signed-off properties cannot pay twice")

	var old := FileAccess.open(TEST_SAVE,FileAccess.WRITE)
	var original_work: float = Game.catalog.contracts.playable[0].stages[3][3]
	old.store_string(JSON.stringify({"version":4,"house":1,"stage":3,"work":original_work/2.0,"stage_workload":original_work,"balance":100}))
	old.close()
	game.state = Game.save_store.load_state(game.catalog,TEST_SAVE)
	check(game.state.house == 1 and game.signed_off_houses(0) == 1 and game.state.balance == 100 and
		is_equal_approx(game.state.work,game.stage_data()[3]*0.5),
		"Existing estate saves preserve the signed-off houses, balance and current stage fraction")
	DirAccess.remove_absolute(TEST_SAVE)
	DirAccess.remove_absolute(TEST_SAVE + ".bak")

func test_driveways() -> void:
	var game := Game.new()
	game.state.site = 1
	var properties: Array = game.site_data().properties
	check(properties.size() == 6,"Driveway has six property briefs")
	var short_work := float(game.stage_data()[3])
	check(short_work < float(game.site_data().stages[0][3])*0.75,
		"Short Drive begins with a smaller excavation")
	check(is_equal_approx(game.production.manual(game),0.11*0.33*1.15),
		"Short Drive favours hand work")
	game.state.house = 1
	game.state.stage = 1
	var dumper := item("dumper")
	check(is_equal_approx(game.production.machine_power(game,dumper,game.activity()),13.0*1.20*1.30),
		"Long Drive uses the advertised dumper bonus during delivery")
	game.state.stage = 3
	check(is_equal_approx(game.production.machine_power(game,dumper,game.activity()),13.0),
		"Long Drive dumper bonus ends before paving")
	game.state.house = 2
	game.state.stage = 2
	game.state.levels.compactor = 1
	check(is_equal_approx(game.production.sources(game,true).y,18.0*1.20*1.35*0.10*0.33),
		"Steep Drive compactor bonus applies to offline production as well")
	game.state.levels.clear()
	game.state.house = 0
	game.state.stage = 4
	var plot: Control = preload("res://scripts/plot.gd").new()
	for house in range(properties.size()):
		plot.house_index = house
		plot.update_plot(game)
		check(plot.cells.size() > 0 and plot.cells.size() < 54,
			"Driveway %d has a distinct, bounded footprint" % (house+1))
		game.state.work = game.stage_data()[3]-0.01
		var expected: float = properties[house].signoff + 240.0*Game.catalog.balance.stage_bonus
		var result: Dictionary = Game.contract.progress(game,1.0,0.0)
		check(result.house and game.signed_off_houses(1) == house+1 and
			is_equal_approx(result.pay,expected + (game.state.bonus if game.state.done else 0.0)),
			"Driveway %d signs off and pays its bonus exactly once" % (house+1))
		if not game.state.done:
			game.state.stage = 4
	plot.free()
	check(game.state.done and game.signed_off_houses(0) == 6 and Game.contract.progress(game,1,0).pay == 0,
		"Completing Rowan Close preserves earlier sign-offs and never repeats its own payouts")

func test_drainage() -> void:
	var game := Game.new()
	game.state.site = 2
	var properties: Array = game.site_data().properties
	check(properties.size() == 6,"Garden Drainage has six property briefs")
	var plot: Control = preload("res://scripts/plot.gd").new()
	var previous_routes := []
	for house in range(properties.size()):
		var property: Dictionary = properties[house]
		plot.house_index = house
		game.state.stage = 1
		game.state.work = game.stage_data()[3]*0.6
		plot.update_plot(game)
		check(plot.completed > 0 and plot.completed < plot.cells.size() and plot.cells not in previous_routes,
			"Drainage property %d has its own route and installs pipes in sections" % (house+1))
		previous_routes.append(plot.cells.duplicate())
		check(plot.surface_at(plot.cells[0]) == "pipe" and plot.surface_at(plot.cells[-1]) == "trench",
			"An active pipe run shows installed pipe and an open trench ahead")
		game.state.stage = 2
		game.state.work = game.stage_data()[3]*0.6
		plot.update_plot(game)
		var chamber: Vector2i = plot.cells[0]
		check(plot.cells.size() == int(game.stage_data()[6]) and chamber in property.links and
			plot.surface_at(chamber) == ("chambers" if plot.completed > 0 else "pipe"),
			"Chamber progress is tied to marked access points on the route")
		game.state.stage = 4
		game.state.work = game.stage_data()[3]-0.01
		var result: Dictionary = Game.contract.progress(game,1,0)
		check(result.house and game.signed_off_houses(2) == house+1 and is_equal_approx(result.pay,
			float(property.signoff)+700.0*Game.catalog.balance.stage_bonus+(game.state.bonus if game.state.done else 0.0)),
			"Drainage property %d pays its sign-off reward" % (house+1))
	plot.free()
	check(game.state.done and Game.contract.progress(game,1,0).pay == 0,"Drainage sign-offs never pay twice")
	game.state = Game.save_store.fresh()
	game.state.site = 2
	game.state.house = 1
	check(is_equal_approx(game.property_output("manual"),1.24),"Side Passage gives hand work its advertised boost")
	game.state.house = 4
	check(is_equal_approx(game.production.machine_power(game,item("excavator"),game.activity()),35*1.20*1.25),
		"Heavy Clay gives excavators their advertised boost")
	game.state.stage = 2
	check(is_equal_approx(game.production.machine_power(game,item("excavator"),game.activity()),35),
		"The Heavy Clay excavation bonus ends before inspection chambers")

func test_patios() -> void:
	var game := Game.new()
	game.state.site = 3
	var properties: Array = game.site_data().properties
	check(properties.size() == 6,"Patio has six property briefs")
	var plot: Control = preload("res://scripts/plot.gd").new()
	var footprints := []
	for house in range(properties.size()):
		var property: Dictionary = properties[house]
		plot.house_index = house
		for stage in [2,3,5]:
			game.state.stage = stage
			game.state.work = game.stage_data()[3]*0.55
			plot.update_plot(game)
			check(plot.completed > 0 and plot.completed < plot.cells.size() and
				plot.surface_at(plot.cells[0]) == game.stage_data()[2] and plot.surface_at(plot.cells[-1]) == game.stage_data()[1],
				"Patio %d installs edging, aggregate and paving in sections (stage %d)" % [house+1,stage+1])
		check(plot.cells not in footprints,"Patio %d has its own footprint" % (house+1))
		footprints.append(plot.cells.duplicate())
		if property.name == "Split-Level Patio":
			check(22 in plot.patio_levels.values() and 0 in plot.patio_levels.values(),"The split-level patio has a raised terrace and a lower landing")
		game.state.stage = 6
		game.state.work = game.stage_data()[3]-0.01
		var result: Dictionary = Game.contract.progress(game,1.0,0.0)
		check(result.house and game.signed_off_houses(3) == house+1 and is_equal_approx(result.pay,
			float(property.signoff)+1120.0*Game.catalog.balance.stage_bonus+(game.state.bonus if game.state.done else 0.0)),
			"Patio %d grants its sign-off and payout" % (house+1))
	plot.free()
	check(game.state.done and Game.contract.progress(game,1,0).pay == 0,"Patio sign-offs cannot pay twice")
	game.state = Game.save_store.fresh()
	game.state.site = 3
	game.state.house = 1
	game.state.stage = 5
	check(is_equal_approx(game.production.machine_power(game,item("saw"),game.activity()),46*1.20*1.30),
		"Curved Seat gives the saw its advertised paving bonus")
	game.state.house = 2
	game.state.stage = 4
	check(is_equal_approx(game.production.machine_power(game,item("compactor"),game.activity()),18*1.20*1.35),
		"Wide Courtyard rewards the Wacker plate during compaction")

func test_extension_properties() -> void:
	var game := Game.new()
	game.state.site = 4
	var properties: Array = game.site_data().properties
	check(properties.size() == 6,"Larch Avenue has six property briefs")
	var plot: Control = preload("res://scripts/plot.gd").new()
	var footprints := []
	for house in range(properties.size()):
		plot.house_index = house
		for stage in [2,4,7]:
			game.state.stage = stage
			game.state.work = game.stage_data()[3]*0.55
			plot.update_plot(game)
			check(plot.completed > 0 and plot.completed < plot.cells.size() and
				plot.surface_at(plot.cells[0]) == game.stage_data()[2] and plot.surface_at(plot.cells[-1]) == game.stage_data()[1],
				"Extension %d builds footings, blockwork and slab in sections (stage %d)" % [house+1,stage+1])
		check(plot.cells not in footprints,"Extension %d has its own layout" % (house+1))
		footprints.append(plot.cells.duplicate())
		game.state.stage = 8
		game.state.work = game.stage_data()[3]*0.42
		plot.update_plot(game)
		check(plot.wall_cells > 0 and plot.roof_cells == 0,"Walls rise before the roof starts")
		game.state.work = game.stage_data()[3]*0.78
		plot.update_plot(game)
		check(plot.wall_cells == plot.cells.size() and plot.roof_cells > 0 and plot.roof_cells < plot.cells.size(),
			"Roof panels only follow completed walls")
		game.state.work = game.stage_data()[3]-0.01
		var result: Dictionary = Game.contract.progress(game,1.0,0.0)
		check(result.house and game.signed_off_houses(4) == house+1 and is_equal_approx(result.pay,
			float(properties[house].signoff)+2280.0*Game.catalog.balance.stage_bonus+(game.state.bonus if game.state.done else 0.0)),
			"Extension %d grants its sign-off and payout" % (house+1))
		plot.update_plot(game)
		check(plot.roof_cells == plot.cells.size(),"A signed-off extension retains its finished roof")
	plot.free()
	check(game.state.done and Game.contract.progress(game,1,0).pay == 0,"Extension sign-offs cannot pay twice")
	game.state = Game.save_store.fresh()
	game.state.site = 4
	game.state.house = 2
	game.state.stage = 3
	check(is_equal_approx(game.production.machine_power(game,item("mixer"),game.activity()),float(item("mixer").power)*1.20*1.30),
		"Kitchen Wing gives the mixer its advertised concrete bonus")

func test_shop() -> void:
	var game := Game.new()
	var shovel := item("dig")
	var sum := 0
	for level in range(10):
		sum += Game.economy.price(shovel,level,0)
	var quote := game.quote(shovel,10)
	check(quote.count == 10 and quote.cost == sum,"Bulk price equals ten individually rounded prices")
	check(game.quote(shovel,100).count == 40,"Bulk count respects the level cap")
	game.state.balance = sum-1
	check(not game.buy(shovel,10) and game.level("dig") == 0 and game.state.balance == sum-1,"Unaffordable purchases debit nothing")
	var max_order := game.quote(shovel,0)
	check(max_order.count == 9 and max_order.cost < game.state.balance,"MAX buys only levels within the balance")
	check(game.buy(shovel,0) and game.state.balance == sum-1-max_order.cost,"MAX debits the exact amount")
	check(not game.buy(item("mini"),1),"Plant cannot be bought early")
	game.state.balance = 7820.0
	check(game.expand_hq() and game.expand_hq() and game.state.hq == 2,"Shed upgrades to cabin and small office")
	check(not game.expand_hq() and game.state.balance == 70.0,"The next headquarters requires more investment")
	game.state.auto = true
	game.credit(100.0)
	var old_balance := float(game.state.balance)
	game.reinvest()
	check(game.state.allowance == 25.0 and game.state.balance == old_balance,"Accountant stays within its allowance")
	game.credit(468.0)
	game.reinvest()
	check(game.level("crew") == 1 and game.state.allowance == 7.0 and game.state.balance >= 0.0,"Accountant debits only its permitted share")
	game.state.auto = false
	game.credit(200.0)
	game.reinvest()
	check(game.level("crew") == 1,"Disabling the accountant stops purchases")

func test_company() -> void:
	var game := Game.new()
	game.state.balance = 3000000.0
	check(not game.buy(item("plant_manager"),1), "Office staff require their HQ tier")
	for tier in range(1,6):
		check(game.expand_hq() and game.state.hq == tier, "Unlock headquarters tier %d" % tier)
	check(not game.expand_hq(), "Six headquarters levels cap correctly")
	for id in ["recruiter","contracts_manager","plant_manager","operations_manager","auto_recruit","auto_plant","auto_site","account_efficiency"]:
		check(game.buy(item(id),1), "Purchase company investment " + id)
	game.state.auto = true
	game.state.reserve = game.state.balance + 1000
	game.state.allowance = game.state.balance
	var before := float(game.state.balance)
	game.reinvest()
	check(game.state.balance == before, "Automation respects cash reserve")
	game.state.reserve = 10.0
	game.state.auto_scopes = {"company":false,"crew":false,"machine":false,"site":true}
	game.state.allowance = 1000
	game.reinvest()
	check(game.level("dig") > 0 and game.level("crew") == 0 and game.state.balance >= 10 and game.state.allowance >= 0, "Site automation respects category and budget")
	game.state.auto = false
	game.state.company_name = "North East Civils"
	game.state.company_colour = 2
	game.state.site = 2
	game.state.stage = 0
	game.state.work = 0.0
	var required := float(game.stage_data()[3])
	game.advance(required*0.5,false,1.0)
	check(is_equal_approx(game.state.excavated,float(game.stage_data()[6])*0.5) and game.state.total_work > 0, "Track actual construction quantities")
	game.state.stage = 1
	game.state.work = 0.0
	game.advance(float(game.stage_data()[3])*0.25,false,1.0)
	check(game.state.drainage > 0 and game.state.lifetime_cash > 0, "Track drainage and income")
	game.tick(2)
	check(game.state.play_seconds >= 2, "Track active play time")
	game.state.levels.crew = 8
	var now := 1800000000
	game.state.stamp = now
	var settlement := game.offline.settle(game,now+60)
	check(not settlement.is_empty() and is_equal_approx(game.state.offline_cash,settlement.cash), "Offline cash is tracked once")
	check(game.save_store.write(game.state,now+60,TEST_SAVE) == OK, "Save six-tier company")
	var loaded := game.save_store.load_state(game.catalog,TEST_SAVE)
	check(loaded.hq == 5 and loaded.company_name == "North East Civils" and loaded.company_colour == 2 and loaded.reserve == 10 and loaded.levels.plant_manager == 1 and is_equal_approx(loaded.total_work,game.state.total_work), "New company fields and statistics survive loading")
	check(loaded.auto_scopes.site and not loaded.auto_scopes.crew, "Automation choices persist")

func test_offline() -> void:
	var game := Game.new()
	var now := 1700000000
	game.state.levels.crew = 16
	game.state.levels.offline = 4
	game.state.stamp = now
	game.state.sfx = 0.4
	game.state.reduced_motion = true
	check(game.offline.settle(game,now-500).is_empty(),"Backward timestamps give no reward")
	check(game.save_store.write(game.state,now,TEST_SAVE) == OK,"Write versioned save")
	game.state = game.save_store.load_state(game.catalog,TEST_SAVE)
	check(game.level("crew") == 16 and game.level("offline") == 4 and game.state.reduced_motion and is_equal_approx(game.state.sfx,0.4),"Read saved worker, permanent upgrade and settings")
	var summary := game.offline.settle(game,now+28800)
	check(summary.get("done",false) and summary.stages == 4*Game.contract.HOUSES and summary.houses == Game.contract.HOUSES and summary.cash > 0 and game.state.site == 0,"Offline settles all current stages without starting a new site")
	var earned := float(game.state.balance)
	check(game.save_store.write(game.state,now+28800,TEST_SAVE) == OK,"Checkpoint before displaying the offline payout")
	game.state = game.save_store.load_state(game.catalog,TEST_SAVE)
	check(game.state.employed == 16 and game.state.bonus == 64 and is_equal_approx(game.state.earned,summary.cash),"Offline report preserves returning workers and gross pay")
	check(game.offline.settle(game,now+28800).is_empty() and is_equal_approx(earned,game.state.balance),"Relaunch cannot repeat the payout")
	check(game.start_next() and game.state.employed == 0 and game.state.earned == 0 and game.state.house == 0 and game.level("crew") == 16,"New report starts empty while staff carry over")
	var newer := Game.new()
	newer.state.levels.crew = 1
	newer.state.stamp = now
	check(not newer.offline.settle(newer,now+15).is_empty() and not newer.state.done,"Short offline session writes partial work")
	newer.save_store.write(newer.state,now+15,TEST_SAVE)
	newer.state = newer.save_store.load_state(newer.catalog,TEST_SAVE)
	check(newer.offline.settle(newer,now+15).is_empty(),"Partial offline payout is also idempotent")
	var legacy := FileAccess.open(TEST_SAVE,FileAccess.WRITE)
	legacy.store_string(JSON.stringify({"version":1,"balance":89,"stage":1,"work":21,"levels":{"crew":2}}))
	legacy.close()
	game.state = game.save_store.load_state(game.catalog,TEST_SAVE)
	check(is_equal_approx(game.state.work, game.stage_data()[3] * 0.5) and game.state.balance==89 and game.level("crew")==2,"Legacy progress scales by stage fraction")
	var previous := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	previous.store_string(JSON.stringify({"version":2,"balance":750,"site":1,"stage":2,"work":625,"earned":500,"hq":2,"levels":{"mini":1,"crew":3}}))
	previous.close()
	game.state = game.save_store.load_state(game.catalog, TEST_SAVE)
	check(is_equal_approx(game.state.work, game.stage_data()[3] * 0.5) and game.state.balance == 750 and game.state.earned == 500 and game.state.hq == 2 and game.level("mini") == 1 and game.level("crew") == 3, "Version 2 keeps its stage fraction, company funds, equipment and report")
	var old_signoff := FileAccess.open(TEST_SAVE,FileAccess.WRITE)
	old_signoff.store_string(JSON.stringify({"version":3,"balance":900,"stage":3,"done":true,"bonus":64}))
	old_signoff.close()
	game.state = game.save_store.load_state(game.catalog,TEST_SAVE)
	check(game.state.done and game.state.house == 5 and game.state.bonus == 64 and game.state.balance == 900,
		"Version 3 keeps previously signed-off contracts complete without a new payout")
	var resume := Game.new()
	resume.state.house = 3
	resume.state.stage = 3
	resume.state.work = resume.stage_data()[3]-0.25
	resume.state.levels.crew = 1
	resume.state.stamp = now
	check(resume.save_store.write(resume.state,now,TEST_SAVE) == OK,"Checkpoint mid-estate")
	resume.state = resume.save_store.load_state(resume.catalog,TEST_SAVE)
	check(resume.state.house == 3 and resume.state.stage == 3,"Save resumes the active house and stage")
	var crossed := resume.offline.settle(resume,now+60)
	check(crossed.houses == 1 and crossed.stages == 1 and resume.state.house == 4 and resume.state.stage == 0 and resume.state.work > 0.0,
		"Offline work signs off one house and continues work on the next")
	var night := Game.new()
	night.state.site = 1
	night.state.levels.crew = 1
	night.state.stamp = now
	var shift := night.offline.settle(night, now + 72 * 3600)
	var hours: float = Game.catalog.balance.offline.base_hours
	var efficiency: float = Game.catalog.balance.offline.efficiency
	check(not shift.done and is_equal_approx(shift.work, hours * 3600 * efficiency * Game.production.automatic(night, true)), "Three days away uses only the eight-hour default cap")
	check(is_equal_approx(shift.cash, hours * 3600 * efficiency * Game.production.automatic_income(night, true)), "Offline wages match the configured output, pay and efficiency")
	DirAccess.remove_absolute(TEST_SAVE + ".bak")
	var corrupt := FileAccess.open(TEST_SAVE,FileAccess.WRITE)
	corrupt.store_string("{")
	corrupt.close()
	game.state = game.save_store.load_state(game.catalog,TEST_SAVE)
	check(game.state.balance == 0 and game.state.site == 0,"Malformed saves fall back safely")
	DirAccess.remove_absolute(TEST_SAVE)
	DirAccess.remove_absolute(TEST_SAVE + ".bak")

func test_events() -> void:
	var game := Game.new()
	game.state.site = 1
	game.state.levels.mini = 1
	var normal := Game.production.automatic(game)
	game.event_state.start(Game.catalog.events[0])
	check(game.event_state.tap(game) and game.state.balance == 12.8 and game.event_state.id.is_empty(),"Find apprentice for a cash reward")
	game.event_state.start(Game.catalog.events[1])
	check(Game.production.automatic(game) == 0,"Broken digger temporarily reduces effective machine output")
	for n in range(6):
		game.event_state.tap(game)
	check(game.event_state.id.is_empty() and Game.production.automatic(game) > normal,"Six repair taps grant a productivity boost")
	game.event_state.boost = 0.0
	game.event_state.start(Game.catalog.events[2])
	check(Game.production.automatic(game) < normal,"Tea break briefly reduces output")
	game.event_state.tick(30,game)
	check(Game.production.automatic(game) == normal,"Ignoring the event has no lasting penalty")
	game.event_state.start(Game.catalog.events[2])
	game.event_state.tap(game)
	check(Game.production.automatic(game) > normal,"Tapping the tea event activates the boost")

func test_scene_input() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1080,1920)
	root.add_child(viewport)
	var scene: Control = load("res://main.tscn").instantiate()
	viewport.add_child(scene)
	scene.game.state = Game.save_store.fresh()
	scene.game.checkpoint.disconnect(scene.save)
	scene.rebuild()
	await process_frame
	await process_frame
	check(scene.view.size.x >= 1000 and scene.view.size.y >= scene.size.y * 0.60 and scene.prices.is_empty(),"Main scene includes portrait site area")
	var p: Vector2 = scene.view.get_global_rect().get_center()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = p
	click.pressed = true
	viewport.push_input(click)
	check(is_equal_approx(scene.game.state.work,0.11) and scene.game.state.balance == 1.0,"A mouse tap earns exactly £1")
	click.pressed = false
	viewport.push_input(click)
	click.pressed = true
	viewport.push_input(click)
	check(is_equal_approx(scene.game.state.work,0.22) and scene.game.state.balance == 2.0,"Distinct rapid taps each earn exactly £1")
	scene.view._process(0.60)
	check(scene.game.state.work > 0.22 and is_equal_approx(scene.game.state.balance,2.0853875),"Holding still repeats work at the existing rate")
	click.pressed = false
	viewport.push_input(click)
	var progress: float = scene.game.state.work
	var balance: float = scene.game.state.balance
	scene.view._process(0.60)
	check(scene.game.state.work == progress,"Releasing stops work")
	var touch := InputEventScreenTouch.new()
	touch.index = 0
	touch.pressed = true
	touch.position = p
	scene.view._process(0.37)
	viewport.push_input(touch)
	check(is_equal_approx(scene.game.state.work,progress + 0.11) and is_equal_approx(scene.game.state.balance,balance+1.0),"A touch tap earns exactly £1")
	touch.pressed = false
	viewport.push_input(touch)
	click.device = InputEvent.DEVICE_ID_EMULATION
	click.pressed = true
	viewport.push_input(click)
	click.pressed = false
	viewport.push_input(click)
	click.device = 0
	check(is_equal_approx(scene.game.state.balance,balance+1.0),"A synthetic mouse event does not pay for a touch twice")
	scene.switch_tab(scene.Tab.UPGRADES)
	await process_frame
	await process_frame
	check(scene.view == null and scene.prices.size() > 0,"Upgrades have their own screen")
	var shop_button: Button = scene.prices[0].button
	click.position = shop_button.get_global_rect().get_center()
	click.pressed = true
	viewport.push_input(click)
	check(is_equal_approx(scene.game.state.work,progress + 0.11),"Shop input cannot perform construction work")
	scene.game.state.house = 1
	scene.switch_tab(scene.Tab.CONTRACTS)
	await process_frame
	check(scene.property_statuses[0].size() == 6 and scene.property_statuses[0][0].text == "SIGNED OFF" and
		scene.property_statuses[0][1].text.begins_with("ON SITE"),"The Contracts screen tracks the live property milestones")
	scene.game.state.site = 1
	scene.update_display()
	check(scene.property_statuses[1].size() == 6 and scene.property_statuses[0][5].text == "SIGNED OFF" and
		scene.property_statuses[1][0].text == "SIGNED OFF" and scene.property_statuses[1][1].text.begins_with("ON SITE"),
		"Contracts show the correct statuses across both estates")
	scene.game.state.site = 3
	scene.update_display()
	check(scene.property_statuses[3].size() == 6 and scene.property_statuses[3][0].text == "SIGNED OFF" and
		scene.property_statuses[3][1].text.begins_with("ON SITE"),"Patio briefs keep the signed-off and active properties visible")
	scene.switch_tab(scene.Tab.COMPANY)
	await process_frame
	check(scene.hq_buy != null and scene.view.headquarters,"Company HQ is visible")
	for tier in range(6):
		scene.game.state.hq = tier
		scene.rebuild()
		await process_frame
		check(scene.view.headquarters and scene.hq_buy.text != "", "HQ tier %d has a working screen" % tier)
	for page in range(1,5):
		scene.company_page = page
		scene.rebuild()
		await process_frame
		check(scene.view.headquarters,"Company subpage %d works" % page)
	check(scene.milestone_labels.size() == scene.game.milestones.GOALS.size(),"All milestone cards rendered")
	viewport.free()

func test_pacing() -> void:
	var game := Game.new()
	var plans := [
		["dig","crew","dig","crew","barrow","tempo","dig","crew","barrow","staff","barrow","manual"],
		["grounder","mini","dig","crew","dumper","staff","tempo","compactor","grounder","mini","barrow","dumper","compactor","staff"],
		["ganger","excavator","dig","handler","manager","staff","tempo","excavator","handler","manager","compactor","grounder","machine","plant"],
		["excavator_3t","dumper_3t","paver","saw","hauler","labourer","machine","compactor","staff","excavator_3t","tempo","plant"],
		["mixer","bricklayer","staff","machine","mixer","bricklayer","excavator_3t","dumper_3t","saw","tempo","plant"],
		["dumper_3t","staff","machine","roller","tempo","roller","plant","compactor","dumper_3t"]
	]
	var limits := [43200,108000,216000,570000,960000,1440000]
	var step: float = Game.catalog.balance.hold_interval
	# Disable optional events for repeatable timings. The first stage is played actively.
	# Thereafter hold for three minutes per ten in the garden and two per ten on later jobs.
	for site in range(plans.size()):
		var plan: Array = plans[site].duplicate()
		var elapsed := 0.0
		var tick_size := step if site == 0 else 4.0
		var first_stage := 0.0
		var first_house := 0.0
		var first_purchase := {}
		while not game.state.done and elapsed < limits[site]:
			game.event_state.cooldown = INF
			game.tick(tick_size)
			if (site == 0 and game.state.house == 0 and game.state.stage == 0) or fposmod(elapsed, 600.0) < (180.0 if site == 0 else 120.0):
				if site == 0:
					game.manual(true)
				else:
					game.advance(Game.production.manual(game) * tick_size / step, true, game.contract.base_pay(game) * game.catalog.balance.manual_pay)
			elapsed += tick_size
			if game.state.house == 1 and first_house == 0.0:
				first_house = elapsed
			if not plan.is_empty() and game.buy(item(plan[0]),1):
				var purchased: String = plan.pop_front()
				if not first_purchase.has(purchased):
					first_purchase[purchased] = elapsed
			if game.state.stage > 0 and first_stage == 0.0:
				first_stage = elapsed
		if site == 0:
			var shovel: float = first_purchase.get("dig", 0)
			var worker: float = first_purchase.get("crew", 0)
			var machine: float = first_purchase.get("barrow", 0)
			print("Garden milestones in seconds: ", [shovel, worker, first_stage, machine])
			check(shovel >= 60 and shovel <= 120, "First upgrade takes 1–2 minutes")
			check(worker >= 300 and worker <= 600, "First employee takes 5–10 minutes")
			check(first_stage >= 780 and first_stage <= 1500, "First stage takes 13–25 minutes")
			check(elapsed >= 5*3600 and elapsed <= 6.5*3600, "Garden Clearance is modestly faster than the old 6h 43m run")
			check(machine >= 1800 and machine <= 3600, "First equipment takes 30–60 minutes")
		if site == 1:
			print("First Driveway sign-off in minutes: ",first_house/60.0)
			check(first_house > 0 and first_house < 120*60,"Short Drive signs off at least 29 minutes earlier than the old run")
		if site == 2:
			print("First Drainage sign-off in minutes: ",first_house/60.0)
			check(first_house > 0 and first_house < 360*60,"Short Outfall signs off at least an hour sooner")
		if site == 3:
			print("First Patio sign-off in minutes: ",first_house/60.0)
			check(first_house > 0 and first_house < 660*60,"Pocket Terrace signs off at least three hours sooner")
		if site == 4:
			print("First Extension sign-off in minutes: ",first_house/60.0)
			check(first_house > 0 and first_house < 1320*60,"Utility Annex signs off at least six hours sooner")
		if site == 5:
			print("First Car Park sign-off in minutes: ",first_house/60.0)
			check(first_house > 0 and first_house <= 120*60,"The trial bay is a short first job on Mill Lane")
			check(game.level("roller") > 0,"The road roller is affordable during a normal campaign run")
		print("Contract ", site + 1, " sign-off in minutes: ", elapsed / 60)
		check(game.state.done and elapsed <= limits[site], "Six-part contract %d remains achievable" % (site+1))
		if site < plans.size()-1:
			check(game.start_next(), "New contract starts only after confirmation")


func test_expansion() -> void:
	var game := Game.new()
	var plot: Control = preload("res://scripts/plot.gd").new()
	game.state.site = 3
	game.state.balance = 80000
	check(game.buy(item("excavator_3t"),1) and game.buy(item("excavator_3t"),1), "Buy and upgrade the 3-tonne excavator")
	check(not game.buy(item("mixer"),1), "Cement mixer unlocks with House Extension")
	check(game.operator_for(item("excavator_3t")) == "Company owner", "Unstaffed machinery has a fallback operator")
	check(game.buy(item("driver"),1) and game.operator_for(item("excavator_3t")) == "Plant operators", "Specialists receive automatic assignments")
	check(game.production.machine_power(game,item("excavator_3t"),"excavate") > game.production.machine_power(game,item("excavator_3t"),"pave"), "Machine specialty boosts the relevant activity")
	game.state.site = 4
	game.state.levels.bricklayer = 1
	game.state.stage = 4
	var laying := Game.production.sources(game,true)
	game.state.stage = 1
	check(laying.x > Game.production.sources(game,true).x, "Bricklayers gain output on foundation blockwork")
	for site in [3,4]:
		game.state.site = site
		for segment in range(game.site_data().stages.size()):
			game.state.stage = segment
			game.state.work = game.stage_data()[3]*0.5
			plot.update_plot(game)
			check(plot.completed > 0 and plot.completed < plot.cells.size() and game.stage_data()[6] > 0, "Visual work front and quantity exist for contract %d stage %d" % [site+1,segment+1])
	plot.free()
	game.state.site = 4
	game.state.stage = 7
	game.state.work = game.stage_data()[3] - 3.0
	game.state.stamp = 1700000000
	var overnight := game.offline.settle(game, game.state.stamp+8*3600)
	check(overnight.stages >= 1 and game.state.site == 4 and game.state.revenue > 0, "Offline work crosses into the final extension stage and earns revenue")
	check(game.save_store.write(game.state,1700028800,TEST_SAVE) == OK, "Write expansion save")
	var saved: Dictionary = game.save_store.load_state(game.catalog,TEST_SAVE)
	check(saved.site == 4 and saved.levels.excavator_3t == 2 and saved.levels.bricklayer == 1 and is_equal_approx(saved.revenue,game.state.revenue), "Expansion purchases, revenue and stage survive loading")
	DirAccess.remove_absolute(TEST_SAVE)
	DirAccess.remove_absolute(TEST_SAVE + ".bak")
