extends Control

const Game = preload("res://scripts/game.gd")
const View = preload("res://scripts/site_view.gd")
const Audio = preload("res://scripts/audio.gd")
const BG := Color("#101c36")
const PANEL := Color("#1c3656")
const CARD := Color("#274869")
const INK := Color("#fff9ec")
const MUTE := Color("#c0d6ec")
const GOLD := Color("#ffc44c")
const GREEN := Color("#71e49d")
const DARK := Color("#132840")
enum Tab { SITE, UPGRADES, COMPANY, MACHINERY, CONTRACTS }

const TUTORIAL := [
	"Tap the site to work. Each tap earns £1.",
	"Hold anywhere on the site to keep working.",
	"Open Upgrades and buy Sharp shovel.",
	"Hire Alfie in Upgrades to earn while you take a breather.",
	"Watch Alfie earn your first automatic income.",
	"Finish a stage. Your crew keeps working as you tap."
]

const YARD := preload("res://assets/yard.png")
const HOUSE_CARDS := [
	preload("res://assets/lane0.png"), preload("res://assets/lane1.png"),
	preload("res://assets/lane2.png"), preload("res://assets/lane3.png"),
	preload("res://assets/lane4.png")
]

func illustration(index: int, width: int) -> TextureRect:
	var sprite := AtlasTexture.new()
	sprite.atlas = YARD
	sprite.region = Rect2(index%3*192,index/3*192,192,192)
	var art := TextureRect.new()
	art.texture = sprite
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.custom_minimum_size = Vector2(width,width)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return art

var game := Game.new()
var audio: Node
var view: Control
var root: VBoxContainer
var content: VBoxContainer
var tab := Tab.SITE
var closeup := false
var selected_house := -1
var follow_job: Button
var bulk := 1
var balance: Label
var rate: Label
var title: Label
var stage: Label
var meter: ProgressBar
var hint: Label
var contract_status: Label
var property_statuses := {}
var briefs_open := {}
var celebration := 0.0
var target_progress := 0.0
var report_pending := false
var nav: Array[Button] = []
var prices: Array[Dictionary] = []
var milestone_labels: Array[Label] = []
var bulk_buttons: Array[Button] = []
var company_page := 0
var stat_labels := {}
var hq_buy: Button
var hq_cost: Label
var overlay: ColorRect
var toast: Label
var toast_time := 0.0
var stopped := false
var refresh_timer := 0.0
var save_timer := 0.0
var reinvest_timer := 0.0
var pending_offline: Dictionary = {}
var strong := FontVariation.new()

const RELEASE := "Beta 0.1"
var save_path := Game.save_store.FILE
var save_error := false
var last_frame := 0
var live_game: Game
var practice_bar: BoxContainer
var practice_stage: Button

func _ready() -> void:
	last_frame = int(Time.get_unix_time_from_system())
	game.state = game.save_store.load_state(game.catalog, save_path)
	settle_and_save(last_frame)
	connect_game()
	strong.base_font = ThemeDB.fallback_font
	strong.variation_embolden = 0.9
	audio = Audio.new()
	add_child(audio)
	audio.settings(game.state)
	build_shell()
	rebuild()
	if save_error:
		var sheet := modal("Save unavailable",save_status() + " You can try the game in this session. Your existing files will be left alone. Check your browser storage or open a compatible version before starting again.")
		sheet.add_child(action("Continue without saving",dismiss,true))
	elif not pending_offline.is_empty():
		welcome_back()
	elif game.save_store.last_load_status == "recovered":
		notify("Progress restored from your backup",5.0)

func connect_game() -> void:
	game.checkpoint.connect(save)
	game.feedback.connect(feedback)
	game.structure_changed.connect(queue_rebuild)

func settle_and_save(now: int) -> void:
	var prior := game.state.duplicate(true)
	var report := game.offline.settle(game,now)
	save_error = game.save_store.write(game.state,now,save_path) != OK
	if save_error:
		game.state = prior
	elif not report.is_empty():
		pending_offline = report

func _notification(what: int) -> void:
	if not is_node_ready():
		return
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		pause_work()
	elif what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED]:
		resume_work()

func pause_work() -> void:
	if stopped:
		return
	stopped = true
	if is_instance_valid(view):
		view.cancel_hold()
	save()

func resume_work() -> void:
	if not stopped:
		return
	stopped = false
	last_frame = int(Time.get_unix_time_from_system())
	if live_game != null:
		return
	settle_and_save(last_frame)
	if save_error:
		notify("Couldn’t save on this device",4.0)
	elif not pending_offline.is_empty():
		rebuild()
		welcome_back()

func _process(delta: float) -> void:
	if stopped:
		return
	# Some mobile browsers freeze the tab without sending a pause notification.
	var now := int(Time.get_unix_time_from_system())
	if now - last_frame >= 15 and live_game == null:
		if is_instance_valid(view):
			view.cancel_hold()
		game.state.stamp = maxi(int(game.state.stamp),last_frame)
		stopped = true
		resume_work()
		return
	last_frame = now
	game.tick(delta)
	if is_instance_valid(meter):
		meter.value = lerpf(meter.value,target_progress,1.0-exp(-12.0*delta))
	if celebration>0:
		celebration = maxf(0,celebration-delta)
	if report_pending and celebration==0 and not is_instance_valid(overlay):
		report_pending = false
		show_report()
	refresh_timer += delta
	save_timer += delta
	reinvest_timer += delta
	if refresh_timer >= 0.12:
		refresh_timer = 0
		update_display()
	if save_timer >= 8.0:
		save_timer = 0
		save()
	if reinvest_timer >= 2.0:
		reinvest_timer = 0
		game.reinvest()
	if toast_time > 0:
		toast_time -= delta
		if toast_time <= 0.0 and is_instance_valid(toast):
			toast.hide()

func _input(event: InputEvent) -> void:
	if audio and ((event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed) or (event is InputEventKey and event.pressed)):
		audio.unlock(game.state)

func save() -> void:
	if live_game != null or game.state.get("_save_locked",false):
		return
	var now := int(Time.get_unix_time_from_system())
	var failed := game.save_store.write(game.state,now,save_path) != OK
	if failed and not save_error:
		notify("Couldn’t save on this device",4.0)
	save_error = failed

func save_status() -> String:
	if live_game != null:
		return "Practice only · Changes are discarded."
	if save_error:
		match game.save_store.last_load_status:
			"incompatible": return "Saving off · This save needs a different game version."
			"damaged": return "Saving off · Neither local copy could be read."
			_: return "Saving off · Local storage unavailable."
	if not game.save_store.last_write_mirrored:
		return "Saved locally · Backup unavailable."
	if game.save_store.last_load_status == "recovered":
		return "Restored from backup · Saved on this device."
	return "Saved on this device · Local backup enabled."

func round_box(colour: Color, radius: int = 20, border: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = colour
	style.set_corner_radius_all(radius)
	style.set_border_width_all(2)
	style.border_color = border
	if border.a > 0 and radius >= 15:
		style.border_width_bottom = 5
		style.shadow_size = 3
		style.shadow_color = Color("#08152670")
		style.shadow_offset = Vector2(0,3)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 9
	style.content_margin_bottom = 9
	return style

func label(text: String, font_size: int, colour: Color = INK, bold: bool = false) -> Label:
	var node := Label.new()
	node.text = text
	node.add_theme_font_size_override("font_size",font_size)
	node.add_theme_color_override("font_color",colour)
	if bold:
		node.add_theme_font_override("font",strong)
		node.add_theme_color_override("font_shadow_color",Color("#07142690"))
		node.add_theme_constant_override("shadow_offset_y",3)
	return node

func action(text: String, handler: Callable, accent: bool = false) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 82
	button.add_theme_font_override("font",strong)
	button.add_theme_font_size_override("font_size",29)
	button.add_theme_stylebox_override("disabled",round_box(Color("#1a304c"),17,Color("#416488")))
	button.add_theme_color_override("font_disabled_color",Color("#b6cce4"))
	button.add_theme_stylebox_override("focus",round_box(Color.TRANSPARENT,17,GOLD))
	button.pressed.connect(handler)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button_style(button,accent)
	return button

func button_style(button: Button, accent: bool) -> void:
	var base := CARD
	if accent:
		base = GOLD if button.has_meta("navigation") else GREEN
	for state in ["normal","hover","pressed"]:
		var amount := 0.1 if state == "hover" else -0.12 if state == "pressed" else 0.0
		var colour := base.lightened(amount) if amount >= 0 else base.darkened(-amount)
		var face := round_box(colour,17,colour.lightened(0.22))
		face.border_color = colour.darkened(0.29)
		face.border_width_bottom = 8 if state != "pressed" else 2
		if state != "pressed":
			face.shadow_color = Color("#081513b0")
			face.shadow_offset = Vector2(0,3)
			face.shadow_size = 2
		if button.has_meta("navigation"):
			face.content_margin_top = 94
		button.add_theme_stylebox_override(state,face)
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		button.add_theme_color_override(state,DARK if accent else INK)

func box(vertical: bool = true, separation: int = 12) -> BoxContainer:
	var node: BoxContainer = VBoxContainer.new() if vertical else HBoxContainer.new()
	node.add_theme_constant_override("separation",separation)
	return node

func panel(parent: Node, colour: Color = PANEL, radius: int = 20) -> PanelContainer:
	var node := PanelContainer.new()
	node.add_theme_stylebox_override("panel",round_box(colour,radius,colour.lightened(0.12)))
	parent.add_child(node)
	return node

func expand(node: Control, vertical: bool = false) -> void:
	if vertical:
		node.size_flags_vertical = Control.SIZE_EXPAND_FILL
	else:
		node.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func build_shell() -> void:
	var bg := ColorRect.new()
	bg.color = BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_VCENTER_WIDE)
	margin.anchor_left = 0.5
	margin.anchor_right = 0.5
	margin.anchor_top = 0.0
	margin.anchor_bottom = 1.0
	margin.offset_left = -540
	margin.offset_right = 540
	margin.offset_top = 0
	margin.offset_bottom = 0
	for side in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_"+side,22 if side in ["left","right"] else 16)
	root = box(true,14)
	margin.add_child(root)
	var top := box(false,15)
	root.add_child(top)
	top.add_child(illustration(5,103))
	var cash_box := box(true,0)
	expand(cash_box)
	top.add_child(cash_box)
	cash_box.add_child(label("BALANCE",23,MUTE,true))
	balance = label("£0",52,GOLD,true)
	cash_box.add_child(balance)
	var rate_box := box(true,0)
	expand(rate_box)
	top.add_child(rate_box)
	rate_box.add_child(label("CREW INCOME",23,MUTE,true))
	rate = label("",39,GREEN,true)
	rate_box.add_child(rate)
	var settings := action("Settings",open_settings)
	settings.custom_minimum_size = Vector2(164,88)
	top.add_child(settings)
	practice_bar = box(false,12)
	root.add_child(practice_bar)
	practice_bar.add_child(action("Practice · Exit",exit_practice,true))
	practice_stage = action("Finish stage",finish_practice_stage)
	expand(practice_stage)
	practice_bar.add_child(practice_stage)
	practice_bar.add_child(action("Change job",open_practice))
	practice_bar.hide()
	content = box(true,14)
	expand(content,true)
	root.add_child(content)
	var bottom := box(false,9)
	root.add_child(bottom)
	for i in range(5):
		var item := action(["Site","Upgrades","Company","Machinery","Contracts"][i],switch_tab.bind(i),i == Tab.SITE)
		item.custom_minimum_size.y = 156
		item.set_meta("navigation",true)
		item.add_theme_font_size_override("font_size",26)
		item.add_theme_constant_override("outline_size",0)
		var art := illustration([0,5,1,2,3][i],92)
		item.add_child(art)
		art.set_anchors_preset(Control.PRESET_CENTER_TOP)
		art.offset_left = -46
		art.offset_top = 3
		art.size = Vector2(92,92)
		expand(item)
		bottom.add_child(item)
		nav.append(item)
	toast = label("",28,INK,true)
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.add_theme_color_override("font_shadow_color",BG)
	toast.add_theme_constant_override("shadow_outline_size",9)
	toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	toast.offset_left = -490
	toast.offset_right = 490
	toast.offset_top = -162
	toast.offset_bottom = -112
	add_child(toast)
	toast.hide()

func switch_tab(index: int) -> void:
	if index == tab:
		return
	tab = index
	rebuild()

func queue_rebuild() -> void:
	var previous_effects: Array[Dictionary] = []
	if is_instance_valid(view) and tab == Tab.SITE and game.state.done:
		previous_effects = view.effects.duplicate()
	call_deferred("rebuild_with_effects",previous_effects)

func rebuild_with_effects(previous_effects: Array[Dictionary]) -> void:
	rebuild()
	if is_instance_valid(view):
		view.effects = previous_effects
		if celebration > 0 and previous_effects.is_empty():
			view.feedback("contract",0)

func rebuild() -> void:
	if not is_instance_valid(content):
		return
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()
	prices.clear()
	milestone_labels.clear()
	stat_labels.clear()
	bulk_buttons.clear()
	view = null
	title = null
	stage = null
	meter = null
	hint = null
	contract_status = null
	property_statuses.clear()
	hq_buy = null
	hq_cost = null
	for i in range(nav.size()):
		button_style(nav[i],i == tab)
	match tab:
		Tab.SITE: build_site()
		Tab.UPGRADES: build_upgrades()
		Tab.COMPANY: build_company()
		Tab.MACHINERY: build_machinery()
		Tab.CONTRACTS: build_contracts()
	update_display()
	if not game.state.reduced_motion:
		content.modulate.a = 0.55
		content.create_tween().tween_property(content,"modulate:a",1.0,0.15)

func field_view(height: float, headquarters: bool = false) -> void:
	view = View.new()
	view.game = game
	view.headquarters = headquarters
	view.custom_minimum_size.y = height
	view.clip_contents = true
	view.worked.connect(game.manual)
	content.add_child(view)

func build_site() -> void:
	var job := box(true,6)
	panel(content,Color("#203f65"),26).add_child(job)
	var heading := box(false,15)
	job.add_child(heading)
	title = label("",43,INK,true)
	title.clip_text = true
	expand(title)
	heading.add_child(title)
	var camera := action("Estate" if closeup else "Close-up", func() -> void:
		view.set_closeup(not view.closeup,-1,true))
	camera.custom_minimum_size = Vector2(185,84)
	heading.add_child(camera)
	stage = label("",29,MUTE)
	stage.clip_text = true
	job.add_child(stage)
	meter = ProgressBar.new()
	meter.show_percentage = false
	meter.max_value = 1.0
	meter.step = 0.001
	meter.custom_minimum_size.y = 18
	meter.add_theme_stylebox_override("background",round_box(BG,8,Color("#40524c")))
	meter.add_theme_stylebox_override("fill",round_box(GOLD,8,Color("#ffedac")))
	job.add_child(meter)
	field_view(650)
	expand(view,true)
	view.set_closeup(closeup,selected_house)
	view.camera_changed.connect(func() -> void:
		closeup = view.closeup
		selected_house = view.selected_house
		camera.text = "Estate" if closeup else "Close-up"
		update_display())
	var prompt := PanelContainer.new()
	prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt.add_theme_stylebox_override("panel",round_box(Color("#112740e8"),22,Color("#577b9b")))
	view.add_child(prompt)
	prompt.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	prompt.offset_left = 13
	prompt.offset_right = -13
	prompt.offset_top = -97
	prompt.offset_bottom = -11
	var guidance := box(false,9)
	guidance.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt.add_child(guidance)
	guidance.add_child(illustration(4,63))
	hint = label("",27,INK,true)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	expand(hint)
	guidance.add_child(hint)
	follow_job = action("Active job",func() -> void: view.set_closeup(true),true)
	follow_job.hide()
	guidance.add_child(follow_job)
	if game.state.done:
		next_button(content)

func build_upgrades() -> void:
	section(content,"Upgrades","Crew stays with you. Site tools reset on each contract.")
	var switches := box(false,9)
	content.add_child(switches)
	var quantity := label("BUY QUANTITY",27,GOLD,true)
	quantity.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	expand(quantity)
	switches.add_child(quantity)
	add_bulk(switches)
	var list := scroll_list(content)
	list.add_child(label("Tools and crew",32,GOLD,true))
	for item: Dictionary in game.catalog.upgrades:
		if item.id in ["dig","crew"]:
			add_upgrade(list,item)
	for group: Array in [["This contract only",["site"]],["Company investments",["company","crew"]],["Equipment",["machine"]]]:
		list.add_child(label(group[0],32,GOLD,true))
		for item: Dictionary in game.catalog.upgrades:
			if item.scope in group[1] and item.id not in ["dig","crew"] and not item.has("hq"):
				add_upgrade(list,item,true)

func add_bulk(parent: BoxContainer) -> void:
	for amount: int in [1,10,100,0]:
		var control := action("MAX" if amount == 0 else "×%d" % amount, set_bulk.bind(amount), bulk == amount)
		control.custom_minimum_size = Vector2(125,94)
		parent.add_child(control)
		bulk_buttons.append(control)

func set_bulk(amount: int) -> void:
	bulk = amount
	for i in range(bulk_buttons.size()):
		button_style(bulk_buttons[i],bulk == [1,10,100,0][i])
	update_display()

func scroll_list(parent: Node) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	expand(scroll,true)
	parent.add_child(scroll)
	var list := box(true,10)
	expand(list)
	scroll.add_child(list)
	return list

func meter_style(colour: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = colour
	style.set_corner_radius_all(4)
	return style

func add_upgrade(list: VBoxContainer,item: Dictionary, show_locked: bool = false) -> void:
	if game.upgrade_locked(item) and not show_locked:
		return
	var card := panel(list,CARD,24)
	var row := box(false,14)
	card.add_child(row)
	var icon: Control
	if item.scope == "crew":
		icon = illustration(4,112)
		var portrait := AtlasTexture.new()
		portrait.atlas = View.CREW
		portrait.region = Rect2(View.PORTRAITS.get(item.id,1)*128,0,128,128)
		icon.texture = portrait
	elif item.icon in ["crew","machine","cash"]:
		icon = illustration({"crew":4,"machine":2,"cash":5}[item.icon],112)
	else:
		var tool := preload("res://scripts/shop_icon.gd").new()
		tool.kind = item.icon
		tool.custom_minimum_size = Vector2(108,108)
		icon = tool
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var names := box(true,1)
	expand(names)
	row.add_child(names)
	var line := label(item.name,32 if tab == Tab.COMPANY else 36,INK,true)
	line.clip_text = tab != Tab.COMPANY
	if tab == Tab.COMPANY:
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	names.add_child(line)
	var details: Label
	if tab == Tab.UPGRADES:
		details = label("",23,GOLD,true)
		names.add_child(details)
	var perk := label(item.perk + (" · This job only" if item.scope == "site" else ""),28,MUTE)
	perk.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	names.add_child(perk)
	var buy := action("",buy_item.bind(item),true)
	buy.custom_minimum_size = Vector2(252,108)
	row.add_child(buy)
	var entry := {"item":item,"name":line,"button":buy}
	if tab == Tab.UPGRADES:
		var funds := ProgressBar.new()
		funds.max_value = 1.0
		funds.step = 0.001
		funds.show_percentage = false
		funds.custom_minimum_size.y = 9
		funds.mouse_filter = Control.MOUSE_FILTER_IGNORE
		funds.add_theme_stylebox_override("background",meter_style(BG))
		funds.add_theme_stylebox_override("fill",meter_style(GREEN))
		names.add_child(funds)
		entry["funds"] = funds
		entry["level"] = details
		card.custom_minimum_size.y = 161
	prices.append(entry)

func buy_item(item: Dictionary) -> void:
	if game.buy(item,bulk) and not game.state.reduced_motion:
		for entry in prices:
			if entry.item.id==item.id:
				var button: Button = entry.button
				button.pivot_offset = button.size*0.5
				button.scale = Vector2.ONE*0.86
				button.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(button,"scale",Vector2.ONE,0.26)
	update_display()

func section(parent: Node, heading: String, detail: String = "") -> void:
	var column := box(true,0)
	var banner := box(false,16)
	panel(parent,Color("#214b76"),24).add_child(banner)
	banner.add_child(illustration({"Headquarters":1,"Company fleet":2,"Contracts":3,"Company milestones":0}.get(heading,0),116))
	expand(column)
	banner.add_child(column)
	column.add_child(label(heading,43,INK,true))
	if not detail.is_empty():
		var subtitle := label(detail,28,MUTE)
		subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(subtitle)

func build_company() -> void:
	section(content,"Headquarters",game.state.company_name)
	field_view(420,true)
	var tabs := box(false,8)
	content.add_child(tabs)
	for index in range(5):
		var control := action(["HQ","Upgrades","Staff","Stats","Goals"][index], func() -> void:
			company_page = index
			if index == 2:
				bulk = 1
			rebuild(), company_page == index)
		expand(control)
		tabs.add_child(control)
	var list := scroll_list(content)
	match company_page:
		0:
			var hq_row := box(false,14)
			panel(list).add_child(hq_row)
			var details := box(true,4)
			expand(details)
			hq_row.add_child(details)
			var name_label := label(Game.HQ_NAMES[game.state.hq],36,GOLD,true)
			name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			details.add_child(name_label)
			hq_cost = label("",26,MUTE)
			hq_cost.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			details.add_child(hq_cost)
			hq_buy = action("Upgrade",game.expand_hq,true)
			hq_buy.custom_minimum_size.x = 246
			hq_row.add_child(hq_buy)
			list.add_child(action("Customise company",customise_company,true))
			for tier in range(Game.HQ_NAMES.size()):
				var description: String = ["Basic workshop", "Larger compound", "Accountant and automation", "Recruiter and business investments", "Plant manager and fleet automation", "Operations manager and site automation"][tier]
				var stage_label := label("%s  ·  %s\n%s" % [Game.HQ_NAMES[tier], "Current" if tier == game.state.hq else ("Built" if tier < game.state.hq else game.economy.pounds(Game.HQ_COSTS[tier-1])),description],27,GREEN if tier <= game.state.hq else MUTE,true)
				stage_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				panel(list,CARD).add_child(stage_label)
		1:
			var controls := box(false,8)
			list.add_child(controls)
			add_bulk(controls)
			for group: String in game.company.GROUPS:
				list.add_child(label(group,33,GOLD,true))
				for id: String in game.company.GROUPS[group]:
					for item: Dictionary in game.catalog.upgrades:
						if item.id == id:
							add_upgrade(list,item,true)
		2:
			list.add_child(action("Automatic purchasing settings",accountant,true))
			for item: Dictionary in game.catalog.upgrades:
				if item.get("office",false):
					add_upgrade(list,item,true)
		3:
			if game.state.stats_partial:
				var note := label("Older saves retain known totals; historic quantities and play time were not recorded.",25,MUTE)
				note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				list.add_child(note)
			for key: String in ["lifetime_cash","contracts","lifetime_hires","fleet","excavated","drainage","total_work","play_seconds","offline_cash"]:
				var line := box(false,12)
				panel(list,CARD).add_child(line)
				var caption := label({"lifetime_cash":"Lifetime earnings","contracts":"Contracts completed","lifetime_hires":"Employees hired (lifetime)","fleet":"Machines owned","excavated":"Soil excavated","drainage":"Drainage installed","total_work":"Construction work","play_seconds":"Active time played","offline_cash":"Offline earnings"}[key],28,MUTE,true)
				caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				expand(caption)
				line.add_child(caption)
				var value := label("",30,GREEN,true)
				line.add_child(value)
				stat_labels[key] = value
		4:
			section(list,"Company milestones","Each completed milestone adds 1% work output from Patio onward")
			for goal: Array in game.milestones.GOALS:
				var entry := label("",28,INK,true)
				entry.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				panel(list,CARD,15).add_child(entry)
				milestone_labels.append(entry)

func customise_company() -> void:
	var sheet := modal("Company identity","Your name and colour appear on company property and machinery.")
	var name_input := LineEdit.new()
	name_input.text = game.state.company_name
	name_input.max_length = 24
	name_input.custom_minimum_size.y = 85
	name_input.add_theme_font_size_override("font_size",34)
	sheet.add_child(name_input)
	var palette := box(false,10)
	sheet.add_child(palette)
	var chosen := [int(game.state.company_colour)]
	var buttons: Array[Button] = []
	for index in range(game.company.COLOURS.size()):
		var pick := action("✓" if chosen[0] == index else "",func() -> void:
			chosen[0] = index
			for i in range(buttons.size()):
				buttons[i].text = "✓" if i == index else "")
		pick.add_theme_stylebox_override("normal",round_box(Color(game.company.COLOURS[index]),16))
		pick.add_theme_stylebox_override("hover",round_box(Color(game.company.COLOURS[index]).lightened(0.12),16))
		pick.tooltip_text = game.company.COLOUR_NAMES[index]
		expand(pick)
		palette.add_child(pick)
		buttons.append(pick)
	sheet.add_child(action("Save company identity",func() -> void:
		game.state.company_name = game.company.clean_name(name_input.text)
		game.state.company_colour = chosen[0]
		save()
		dismiss()
		rebuild(),true))
	sheet.add_child(action("Cancel",dismiss))

func build_machinery() -> void:
	section(content,"Company fleet","Owned machinery and upgrades travel to every job")
	var switches := box(false,9)
	content.add_child(switches)
	var title_label := label("FLEET SHOP",27,GOLD,true)
	expand(title_label)
	switches.add_child(title_label)
	add_bulk(switches)
	var list := scroll_list(content)
	list.add_child(label("Shovel included on every job",27,MUTE))
	for item: Dictionary in game.catalog.fleet:
		add_fleet_card(list,item)

func add_fleet_card(list: VBoxContainer, item: Dictionary) -> void:
	var body := box(true,8)
	panel(list,CARD,18).add_child(body)
	var header := box(false,10)
	body.add_child(header)
	var art := View.new()
	art.fleet_preview = item.art
	art.custom_minimum_size = Vector2(236,148)
	panel(header,Color("#91c8dc"),18).add_child(art)
	var description := box(true,4)
	expand(description)
	header.add_child(description)
	var machine_name := label(item.name,35,INK,true)
	machine_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.add_child(machine_name)
	var status := label("",27,GOLD,true)
	description.add_child(status)
	var operator := label("",27,MUTE)
	operator.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.add_child(operator)
	var activity_names := {"clear":"Clearance","aggregate":"Aggregate","brick":"Blockwork","excavate":"Excavation",
		"drain":"Drainage","compact":"Compaction","finish":"Finishing","pave":"Paving","concrete":"Concrete","surfacing":"Tarmac surfacing"}
	var activities := PackedStringArray()
	for activity: String in item.activities:
		activities.append(activity_names[activity])
	var uses := label("Best for   " + " · ".join(activities),26,MUTE)
	uses.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(uses)
	var buy := action("",buy_item.bind(item),true)
	buy.custom_minimum_size.y = 90
	body.add_child(buy)
	prices.append({"item":item,"name":machine_name,"button":buy,"fleet_status":status,"operator":operator})

func build_contracts() -> void:
	section(content,"Contracts","Finish each contract to unlock the next job")
	if game.state.done:
		next_button(content)
	var list := scroll_list(content)
	var index := 0
	for chapter: Array in game.catalog.contracts.chapters:
		var chapter_label := label(chapter[0].to_upper(),27,GOLD,true)
		list.add_child(chapter_label)
		for site_name: String in chapter[1]:
			var row := box(false,15)
			var live: bool = index == game.state.site and not game.state.done
			panel(list,Color("#206557") if live else CARD,21).add_child(row)
			if index < HOUSE_CARDS.size():
				var photo := TextureRect.new()
				photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
				photo.texture = View.Plot.MEADOW
				var buildings := TextureRect.new()
				buildings.texture = HOUSE_CARDS[index]
				buildings.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				buildings.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
				buildings.mouse_filter = Control.MOUSE_FILTER_IGNORE
				photo.add_child(buildings)
				buildings.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
				photo.custom_minimum_size = Vector2(206,155)
				row.add_child(photo)
			elif index < game.catalog.contracts.playable.size():
				row.add_child(illustration(3,144))
			var number := label("%02d" % (index + 1),26,MUTE,true)
			number.custom_minimum_size.x = 54
			row.add_child(number)
			var name_label := label(site_name,32,INK,true)
			name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			expand(name_label)
			row.add_child(name_label)
			var status := "COMING SOON"
			if index < game.catalog.contracts.playable.size():
				status = "LOCKED"
				if index < game.state.site or (index == game.state.site and game.state.done):
					status = "COMPLETE"
				elif index == game.state.site:
					status = "%d / %d %sS" % [game.state.house,game.contract.HOUSES,game.catalog.work_unit(game.state.site).to_upper()]
				elif index == game.state.site + 1 and game.state.done:
					status = "AVAILABLE"
			var status_label := label(status,22,GREEN if live or status in ["COMPLETE","AVAILABLE"] else MUTE,true)
			if status == "AVAILABLE":
				status_label.free()
				row.add_child(action("Start job",confirm_next,true))
			else:
				row.add_child(status_label)
			if live:
				contract_status = status_label
			if index < game.catalog.contracts.playable.size():
				var properties: Array = game.catalog.contracts.playable[index].get("properties", [])
				if not properties.is_empty():
					add_property_briefs(list,index,properties)
			index += 1

func add_property_briefs(list: VBoxContainer, site: int, properties: Array) -> void:
	var street: String = game.catalog.contracts.playable[site].street
	var briefs := box(true,10)
	briefs.visible = briefs_open.get(site,false)
	var brief_type := "zone" if game.catalog.work_unit(site) == "zone" else "property"
	var toggle := action("%s · %d %s briefs" % [street,properties.size(),brief_type],func() -> void:
		briefs.visible = not briefs.visible
		briefs_open[site] = briefs.visible)
	toggle.toggle_mode = true
	toggle.button_pressed = briefs.visible
	list.add_child(toggle)
	list.add_child(briefs)
	var badges: Array[Label] = []
	property_statuses[site] = badges
	for property: Dictionary in properties:
		var body := box(true,7)
		panel(briefs,PANEL,20).add_child(body)
		var address := "Zone %d" % property.number if brief_type == "zone" else "%d %s" % [property.number,street]
		var heading := label("%s  ·  %s" % [address,property.name],32,INK,true)
		heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(heading)
		var challenge := label(property.challenge,27,MUTE)
		challenge.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(challenge)
		var advice := label(property.tip,26,INK)
		advice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(advice)
		var status := label("",25,GOLD,true)
		body.add_child(status)
		badges.append(status)

func next_button(parent: Node) -> void:
	parent.add_child(action("View contract report",show_report,true))

func show_report() -> void:
	if celebration>0 or not game.state.done:
		return
	var sheet := modal("Job signed off!",game.state.company_name + " · " + game.catalog.title(game.state.site))
	var stats := game.state
	var rows := [
		[game.catalog.work_unit(stats.site).capitalize()+"s signed off",str(game.contract.HOUSES)],
		["Total contract earnings",game.economy.pounds(stats.earned,1)],
		["Completion bonus included",game.economy.pounds(stats.bonus,1)],
		["Workers on site",str(stats.employed)],
		["Machinery purchased",str(stats.purchases)]
	]
	if stats.partial and stats.earned == 0:
		rows.clear()
		sheet.add_child(label("No figures recorded for this earlier job",30,MUTE))
	for line in rows:
		var row := box(false,12)
		sheet.add_child(row)
		var caption := label(line[0],32,MUTE)
		expand(caption)
		row.add_child(caption)
		row.add_child(label(line[1],37,GREEN,true))
	if stats.partial and stats.earned > 0:
		sheet.add_child(label("Figures recorded since the save update",26,MUTE))
	if stats.site+1 < game.catalog.contracts.playable.size():
		sheet.add_child(label("Up next   •   "+game.catalog.title(stats.site+1),35,GOLD,true))
		sheet.add_child(action("Review next contract",confirm_next,true))
	else:
		sheet.add_child(label("All available contracts complete",34,GOLD,true))
	sheet.add_child(action("Back to site",dismiss))

func confirm_next() -> void:
	var name_text: String = game.catalog.title(game.state.site + 1)
	var unit := "work zones" if game.catalog.work_unit(game.state.site+1) == "zone" else "properties"
	var sheet := modal(name_text,"Work through six %s. Your crew, fleet and company upgrades carry over. The shovel and other site upgrades reset." % unit)
	sheet.add_child(action("Start contract",func() -> void:
		dismiss()
		if game.start_next():
			closeup = false
			selected_house = -1
			tab = Tab.SITE
			rebuild(),true))
	sheet.add_child(action("Keep looking",dismiss))

func update_display() -> void:
	if not is_instance_valid(balance):
		return
	practice_bar.visible = live_game != null
	practice_stage.disabled = game.state.done or tab != Tab.SITE
	balance.text = game.economy.pounds(game.state.balance,1)
	rate.text = "%s / sec" % game.economy.pounds(0 if game.state.done else game.production.automatic_income(game),2)
	if is_instance_valid(contract_status):
		contract_status.text = "%d / %d %sS" % [game.state.house,game.contract.HOUSES,game.catalog.work_unit(game.state.site).to_upper()]
	for site: int in property_statuses:
		var badges: Array = property_statuses[site]
		var completed := game.signed_off_houses(site)
		for index in range(badges.size()):
			var status: Label = badges[index]
			var signed_off := index < completed
			if signed_off:
				status.text = "SIGNED OFF"
			else:
				var property := game.catalog.property_at(site,index)
				var active: bool = game.state.site == site and index == game.state.house
				var phase := "ON SITE" if active else ("UPCOMING" if site == game.state.site else "AWAITING CONTRACT")
				status.text = "%s  ·  %s sign-off" % [phase,game.economy.pounds(property.signoff)]
			status.add_theme_color_override("font_color",GREEN if signed_off else GOLD)
	if is_instance_valid(stage):
		var index: int = view.viewed_house()
		var preview: bool = view.inspecting()
		var signed_off: bool = game.state.done or index < game.state.house
		var property := game.catalog.property_at(game.state.site,index)
		var unit := game.catalog.work_unit(game.state.site)
		title.text = property.name if not property.is_empty() and (preview or not game.state.done) else game.catalog.title(game.state.site)
		var fraction := float(game.state.work) / float(game.stage_data()[3])
		follow_job.visible = preview and not game.state.done
		practice_stage.disabled = game.state.done or preview
		if preview:
			fraction = 1.0 if signed_off else 0.0
			stage.text = "%s %d/%d   •   %s" % [unit.capitalize(),index+1,game.contract.HOUSES,"Signed off" if signed_off else "Upcoming"]
		else:
			stage.text = "All six %ss signed off" % unit if game.state.done else "%s %d/%d   •   %s   %d%%" % [unit.capitalize(),game.state.house+1,game.contract.HOUSES,game.stage_data()[0],floori(fraction*100)]
		if preview or fraction < target_progress or game.state.reduced_motion:
			meter.value = fraction
		target_progress = fraction
		var event = game.event_state
		if preview:
			hint.text = "Tap Estate to see all six %ss." % unit if game.state.done else "Viewing only  •  Work continues at %s %d" % [unit,game.state.house+1]
		elif not event.id.is_empty():
			hint.text = "%s  •  %s  %ds" % [event.definition.label,event.definition.hint,ceili(event.timer)]
		elif game.state.tutorial < TUTORIAL.size() and not game.state.done:
			var instruction: String = TUTORIAL[game.state.tutorial]
			if not closeup and game.state.tutorial == 0:
				instruction = "Tap a house to zoom in. Tap the road to earn £1."
			elif not closeup and game.state.tutorial == 1:
				instruction = "Hold the road to work. Tap a house to zoom in."
			if game.state.tutorial == 2 and game.level("dig") > 0:
				game.state.tutorial = 3
			elif game.state.tutorial == 3 and game.level("crew") > 0:
				game.state.tutorial = 4
			if game.state.tutorial in [2,3]:
				var id := "dig" if game.state.tutorial == 2 else "crew"
				for item: Dictionary in game.catalog.upgrades:
					if item.id == id:
						var needed := ceili(float(game.quote(item,1).cost) - float(game.state.balance))
						if needed > 0:
							instruction = "Tap or hold • %s to go for %s" % [game.economy.pounds(needed),"the sharp shovel" if id == "dig" else "Alfie"]
						else:
							instruction = TUTORIAL[game.state.tutorial]
						break
			hint.text = instruction
		elif event.boost > 0.0:
			hint.text = "Crew boost  •  +50%% automatic work for %ds" % ceili(event.boost)
		elif game.stage_data().size() > 7 and not game.state.done:
			var current := game.stage_data()
			if current[2] == "chambers":
				hint.text = "%d / %d %s" % [floori(float(current[6])*fraction),int(current[6]),current[7]]
			else:
				hint.text = "%.1f / %.0f %s" % [float(current[6])*fraction,float(current[6]),current[7]]
		else:
			hint.text = "Job signed off" if game.state.done else "Tap or hold to work"
	for p: Dictionary in prices:
		var item: Dictionary = p.item
		var level := game.level(item.id)
		if p.has("fleet_status"):
			var effective := game.production.machine_power(game,item,game.activity())
			p.fleet_status.text = "%s  ·  %.1f power / level" % ["Owned · Lv %d" % level if level > 0 else "Unowned",effective]
			p.operator.text = "Operator   " + game.operator_for(item)
		elif p.has("level"):
			p.level.text = "LEVEL %d  /  %d" % [level,game.purchase_cap(item)]
		else:
			p.name.text = "%s  ·  Lv %d" % [item.name,level]
		var order := game.quote(item,bulk)
		var locked: bool = game.upgrade_locked(item)
		p.button.disabled = locked or order.count == 0 or order.cost > game.state.balance or (item.scope == "site" and game.state.done)
		if locked and game.state.hq < item.get("hq",0):
			p.button.text = ["Shed","Cabin","Office","Yard","Depot","Corporate HQ"][int(item.hq)]
			p.button.add_theme_font_size_override("font_size",23)
		elif locked:
			var unlock := "Contract %d" % (int(item.site)+1)
			if item.has("zone"):
				unlock = "Job %d · Zone %d" % [int(item.site)+1,int(item.zone)+1]
			p.button.text = "%s  ·  %s" % [unlock,game.economy.pounds(game.quote(item,1).cost)] if p.has("fleet_status") else unlock
		elif level >= game.purchase_cap(item):
			p.button.text = "At cap" if game.purchase_cap(item) < int(item.max) else "Max level"
		elif order.count == 0:
			p.button.text = "%s" % game.economy.pounds(game.quote(item,1).cost)
		else:
			p.button.text = "%s%s" % ["×%d  " % order.count if bulk != 1 else "",game.economy.pounds(order.cost)]
		if p.has("funds"):
			var closed: bool = item.scope == "site" and game.state.done
			var cost: float = order.cost if order.count > 0 else game.quote(item,1).cost
			p.funds.value = 0.0 if locked or closed else (1.0 if cost <= 0.0 else minf(game.state.balance/cost,1.0))
			if not locked and level < game.purchase_cap(item) and not closed:
				p.button.text = "Buy  " + p.button.text
			elif not locked and level < game.purchase_cap(item):
				p.button.text = "Job complete"
		if p.has("fleet_status") and not locked and level < game.purchase_cap(item):
			p.button.text = ("Upgrade   " if level > 0 else "Purchase   ") + p.button.text
	if not milestone_labels.is_empty():
		var progress := game.milestones.progress(game)
		for index in range(milestone_labels.size()):
			var goal: Array = game.milestones.GOALS[index]
			var complete: bool = progress[index] >= goal[1]
			milestone_labels[index].text = "%s   ·   %s" % [goal[0],"Complete" if complete else "%d / %d" % [progress[index],goal[1]]]
			milestone_labels[index].add_theme_color_override("font_color",GREEN if complete else MUTE)
	if is_instance_valid(hq_buy):
		var can_upgrade: bool = game.state.hq < Game.HQ_COSTS.size()
		hq_buy.text = game.economy.pounds(Game.HQ_COSTS[game.state.hq]) if can_upgrade else "Max level"
		hq_buy.disabled = not can_upgrade or game.state.balance < Game.HQ_COSTS[game.state.hq]
		var benefits := ["+10% output · Site cabin", "+10% output · Accountant", "+10% output · Recruiter", "+10% output · Plant manager", "+10% output · Operations manager"]
		hq_cost.text = benefits[game.state.hq] if can_upgrade else "Highest headquarters level"
	for key: String in stat_labels:
		var value := ""
		match key:
			"lifetime_cash", "offline_cash": value = game.economy.pounds(game.state[key])
			"contracts": value = str(game.state.site + int(game.state.done))
			"fleet": value = str(game.company.fleet_units(game))
			"excavated": value = "%.1f m³" % game.state.excavated
			"drainage": value = "%.1f m" % game.state.drainage
			"total_work": value = "%.0f units" % game.state.total_work
			"play_seconds": value = "%dh %02dm" % [floori(game.state.play_seconds/3600),floori(fmod(game.state.play_seconds,3600)/60)]
			_: value = str(int(game.state[key]))
		stat_labels[key].text = value

func feedback(kind: String,amount: float) -> void:
	var sound := "stage" if kind == "house" else kind
	if kind == "work":
		var terrain: String = game.stage_data()[2]
		if terrain in ["pit","trench"]:
			sound = "dig"
		elif terrain in ["pipe","gravel"]:
			sound = terrain
		elif terrain in ["paving","edged","chambers"]:
			sound = "impact"
		elif game.level("mini") > 0 and randi() % 3 == 0:
			sound = "machine"
	audio.play(sound)
	if is_instance_valid(view):
		view.feedback(kind,amount)
	if kind == "stage":
		notify("Stage complete  •  +" + game.economy.pounds(amount),2.2)
	elif kind == "house":
		var property := game.catalog.property_at(game.state.site,game.state.house-1)
		var signed_off := str(property.get("name","%s %d" % [game.catalog.work_unit(game.state.site).capitalize(),game.state.house]))
		notify("%s signed off  •  +%s" % [signed_off,game.economy.pounds(amount)],3.2)
	elif kind == "contract":
		celebration = 0.3 if game.state.reduced_motion else 1.2
		report_pending = true
		if tab != Tab.SITE:
			tab = Tab.SITE
		notify("Contract signed off  •  +" + game.economy.pounds(amount),3.0)
	elif kind == "event":
		var result: String = {"biscuit":"Biscuit saved!", "key":"Van key found!"}.get(game.event_state.previous_id,"Found Alfie!")
		notify(result + "  +" + game.economy.pounds(amount) if amount > 0 else "Crew boost active",2.7)
	update_display()

func notify(text: String, seconds: float) -> void:
	if is_instance_valid(toast):
		toast.text = text
		toast.show()
		toast_time = seconds

func modal(heading: String, description: String = "") -> VBoxContainer:
	dismiss()
	if is_instance_valid(view):
		view.cancel_hold()
	overlay = ColorRect.new()
	overlay.color = Color("#071329cc")
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	var centre := CenterContainer.new()
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(centre)
	var card := panel(centre,PANEL,24)
	card.custom_minimum_size.x = 860
	var body := box(true,17)
	card.add_child(body)
	var banner := box(false,16)
	body.add_child(banner)
	banner.add_child(illustration(4 if heading != "Welcome back" else 5,124))
	var heading_label := label(heading,48,GOLD,true)
	heading_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	expand(heading_label)
	banner.add_child(heading_label)
	if not description.is_empty():
		var detail := label(description,31,INK)
		detail.custom_minimum_size.x = 804
		detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(detail)
	return body

func dismiss() -> void:
	if is_instance_valid(overlay):
		remove_child(overlay)
		overlay.queue_free()
		overlay = null

func welcome_back() -> void:
	report_pending = game.state.done
	var sheet := modal("Welcome back", "Your crew earned %s, finished %d stages and signed off %d %ss.%s" % [
		game.economy.pounds(pending_offline.cash), pending_offline.stages, pending_offline.houses, game.catalog.work_unit(game.state.site),
		" The current contract is signed off." if pending_offline.done else ""])
	sheet.add_child(action("Back to work",func() -> void:
		pending_offline.clear()
		dismiss(),true))

func add_slider(parent: VBoxContainer, title_text: String, initial: float, minimum: float, maximum: float, step: float, handler: Callable) -> void:
	var heading := label("",29,INK,true)
	parent.add_child(heading)
	var slider := HSlider.new()
	slider.min_value = minimum
	slider.max_value = maximum
	slider.step = step
	slider.value = initial
	slider.custom_minimum_size.y = 58
	var update := func(value: float) -> void:
		heading.text = "%s  %d%%" % [title_text,roundi(value if maximum > 1 else value*100)]
	update.call(initial)
	slider.value_changed.connect(update)
	slider.value_changed.connect(handler)
	parent.add_child(slider)

func accountant() -> void:
	var sheet := modal("Automatic purchasing","Only spend your chosen share of new earnings, while protecting your cash reserve.")
	if game.state.hq < 2:
		sheet.add_child(label("Unlocks with the small company office.",30,MUTE))
		sheet.add_child(action("Done",dismiss,true))
		return
	var toggle := action("Automatic purchasing: " + ("On" if game.state.auto else "Off"),func() -> void:
		game.state.auto = not game.state.auto
		game.state.allowance = 0.0
		save()
		accountant(),game.state.auto)
	sheet.add_child(toggle)
	add_slider(sheet,"Share of new earnings",game.state.spend,5,75,5,func(value: float) -> void:
		game.state.spend = int(value)
		game.state.allowance = 0.0
		save())
	sheet.add_child(label("Minimum cash reserve (£)",29,INK,true))
	var reserve := SpinBox.new()
	reserve.max_value = 1e18
	reserve.step = 1
	reserve.value = game.state.reserve
	reserve.custom_minimum_size.y = 70
	reserve.get_line_edit().add_theme_font_size_override("font_size",32)
	reserve.value_changed.connect(func(value: float) -> void:
		game.state.reserve = value
		save())
	sheet.add_child(reserve)
	for scope: String in game.company.AUTO_KEYS:
		var allowed := game.company.automation_available(game,scope)
		var option := CheckButton.new()
		option.text = {"company":"Permanent upgrades","crew":"Recruit workers","machine":"Machinery upgrades","site":"Temporary site upgrades"}[scope] + ("" if allowed else " (locked)")
		option.add_theme_font_size_override("font_size",28)
		option.button_pressed = game.state.auto_scopes[scope]
		option.disabled = not allowed
		option.toggled.connect(func(enabled: bool) -> void:
			game.state.auto_scopes[scope] = enabled
			save())
		sheet.add_child(option)
	sheet.add_child(action("Done",dismiss,true))

func open_settings() -> void:
	var sheet := modal("Settings · " + RELEASE,save_status())
	add_slider(sheet,"Sound effects",game.state.sfx,0,1,0.05,func(value: float) -> void:
		game.state.sfx = value
		audio.settings(game.state)
		save())
	add_slider(sheet,"Music",game.state.music,0,1,0.05,func(value: float) -> void:
		game.state.music = value
		audio.settings(game.state)
		audio.unlock(game.state)
		save())
	sheet.add_child(action("Reduced motion: " + ("On" if game.state.reduced_motion else "Off"),func() -> void:
		game.state.reduced_motion = not game.state.reduced_motion
		save()
		open_settings(),game.state.reduced_motion))
	sheet.add_child(action("Restart tutorial",func() -> void:
		game.state.tutorial = 0
		save()
		dismiss()
		tab = Tab.SITE
		rebuild()))
	sheet.add_child(action("Practise a contract",open_practice))
	sheet.add_child(action("Report a bug",open_feedback))
	if live_game == null:
		sheet.add_child(action("Reset local save",confirm_reset))
	else:
		sheet.add_child(action("Exit practice",exit_practice))
	sheet.add_child(action("Close",dismiss,true))

func confirm_reset() -> void:
	var sheet := modal("Reset local save?","Your contracts, upgrades and settings on this device will be erased.")
	sheet.add_child(action("Erase progress",func() -> void:
		dismiss()
		report_pending = false
		var clean := game.save_store.fresh()
		if live_game != null or game.save_store.reset(clean,int(Time.get_unix_time_from_system()),save_path) != OK:
			notify("Couldn’t reset. Your progress is unchanged.",5.0)
			return
		save_error = false
		game.state = clean
		company_page = 0
		closeup = false
		selected_house = -1
		briefs_open.clear()
		celebration = 0.0
		game.event_state = Game.Events.new()
		pending_offline.clear()
		audio.settings(game.state)
		tab = Tab.SITE
		bulk = 1
		rebuild()))
	sheet.add_child(action("Keep my progress",dismiss,true))

func open_practice() -> void:
	var sheet := modal("Practise a contract","Try any job with a funded crew. Use Finish stage to skip ahead. Practice purchases and rewards disappear when you leave. Your real company stays separate.")
	for site in range(game.catalog.contracts.playable.size()):
		sheet.add_child(action("%02d   %s" % [site + 1, game.catalog.title(site)],start_practice.bind(site)))
	sheet.add_child(action("Back",dismiss,true))

func reset_view() -> void:
	dismiss()
	report_pending = false
	celebration = 0.0
	pending_offline.clear()
	toast.hide()
	closeup = false
	selected_house = -1
	tab = Tab.SITE
	bulk = 1
	company_page = 0
	briefs_open.clear()
	audio.settings(game.state)
	rebuild()

func start_practice(site: int) -> void:
	if site < 0 or site >= game.catalog.contracts.playable.size():
		return
	if live_game == null:
		save()
		live_game = game
	game = Game.new()
	connect_game()
	game.state.site = site
	game.state.company_name = "Practice Groundworks"
	game.state.balance = 2500000.0
	game.state.hq = 2
	game.state.tutorial = 6
	for key in ["music","sfx","reduced_motion"]:
		game.state[key] = live_game.state[key]
	for item: Dictionary in game.catalog.upgrades:
		if item.scope in ["crew","machine"] and not game.upgrade_locked(item):
			game.state.levels[item.id] = 1
	game.event_state.cooldown = 8.0
	reset_view()

func finish_practice_stage() -> void:
	if live_game == null or game.state.done or tab != Tab.SITE or view.inspecting():
		return
	game.advance(float(game.stage_data()[3]),true,0.0)

func exit_practice() -> void:
	if live_game == null:
		return
	game = live_game
	live_game = null
	reset_view()
	stopped = true
	resume_work()

func feedback_context() -> String:
	return "%s · %s · %s\n%s · %s %d · %s\nHQ %d · Save v%d" % [
		RELEASE,OS.get_name(),"Practice" if live_game != null else "Campaign",
		game.catalog.title(game.state.site),game.catalog.work_unit(game.state.site).capitalize(),
		int(game.state.house)+1,game.stage_data()[0],int(game.state.hq)+1,game.save_store.VERSION]

func open_feedback() -> void:
	var context := feedback_context()
	var sheet := modal("Report a bug",context + "\n\nTake a screenshot and tell Sam what you tapped, what you expected and what happened. Include your phone and browser. Keep personal details out of public reports.")
	var report := context + "\n\nDevice and browser\n\nSteps to repeat\n1. \n\nExpected\n\nActual result\n"
	sheet.add_child(action("Open public GitHub issue form",func() -> void:
		var link := "https://github.com/sambreakgod/idle-groundwork-tycoon/issues/new?title=" + ("[" + RELEASE + "] ").uri_encode() + "&body=" + report.uri_encode()
		if OS.shell_open(link) != OK:
			dismiss()
			notify("Couldn’t open GitHub. Send a screenshot instead.",5.0),true))
	sheet.add_child(action("Back to settings",open_settings))
	sheet.add_child(action("Close",dismiss))
