extends "res://scripts/site_art.gd"

signal worked(held: bool)
signal camera_changed

const MARKS := [Vector2(311, 525), Vector2(732, 450), Vector2(242, 412)]
const EVENT_RADIUS := 80.0
const Estate = preload("res://scripts/estate.gd")
const MAP_MARGIN := Vector2(32, 200)
const ESTATE_MEADOW = preload("res://assets/estate-meadow.webp")
const Plot = preload("res://scripts/plot.gd")
const YARD = preload("res://assets/yard.png")
const CREW = preload("res://assets/crew.png")
const EXCAVATOR = preload("res://assets/excavator.png")
const PORTRAITS := {"player":0,"crew":1,"grounder":2,"driver":3,"ganger":4,"manager":5,
	"labourer":1,"hauler":3,"paver":2,"bricklayer":4}
var fleet_preview := ""
var scene_frame := StyleBoxFlat.new()
var plot: Control
var closeup := false
# A negative selection follows the working crew. Inspection never changes the save.
var selected_house := -1
var zoom_progress := 1.0
const ZOOM_DURATION := 0.24
const MARKER_OFFSET := Vector2(-8,137)
var estate_cache: SubViewport
var estate_layer: TextureRect
var active_lot: Control
var lots: Array[Control] = []
var detail: Control
var active_house := -1
var commercial := false

var game
var headquarters := false
var time := 0.0
var redraw := 0.0
var repeat := 0.0
var pointer := -2
var effects: Array[Dictionary] = []
var last_point := Vector2(514, 560)

func _ready() -> void:
	if not fleet_preview.is_empty():
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_process(false)
		return
	scene_frame.bg_color = Color.TRANSPARENT
	scene_frame.border_color = Color("#213b37")
	scene_frame.set_border_width_all(5)
	scene_frame.draw_center = false
	if not headquarters:
		commercial = game.catalog.work_unit(game.state.site) == "zone"
		var grass := TextureRect.new()
		grass.texture = ESTATE_MEADOW
		grass.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		grass.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		grass.mouse_filter = Control.MOUSE_FILTER_IGNORE
		grass.show_behind_parent = true
		add_child(grass)
		grass.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		# Render streets and inactive lots once per sign-off. Only the active
		# garden and crew need to be drawn every frame on a mobile browser.
		estate_cache = SubViewport.new()
		estate_cache.size = Vector2i(Estate.SIZE + MAP_MARGIN * 2.0)
		estate_cache.transparent_bg = true
		estate_cache.disable_3d = true
		estate_cache.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(estate_cache)
		var street := Estate.new()
		street.position = MAP_MARGIN
		street.commercial = commercial
		if commercial:
			street.parking_zones = game.site_data().properties
		estate_cache.add_child(street)
		estate_layer = TextureRect.new()
		estate_layer.texture = estate_cache.get_texture()
		estate_layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		estate_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		estate_layer.show_behind_parent = true
		add_child(estate_layer)
		for index in range(game.contract.HOUSES):
			var lot := Plot.new()
			lot.house_index = index
			lot.position = MAP_MARGIN + lot_layout(index)
			lot.scale = Vector2.ONE * Estate.LOT_SCALE
			estate_cache.add_child(lot)
			lots.append(lot)
		active_lot = Plot.new()
		add_child(active_lot)
		detail = Plot.new()
		detail.closeup = true
		add_child(detail)
		resized.connect(position_plot)
		refresh_lots()
		position_plot()
	mouse_exited.connect(cancel_hold)
	visibility_changed.connect(cancel_hold)

func viewed_house() -> int:
	return selected_house if closeup and selected_house >= 0 else int(game.state.house)

func inspecting() -> bool:
	return closeup and (game.state.done or viewed_house() != game.state.house)

func set_closeup(enabled: bool, index: int = -1, animate: bool = false) -> void:
	if headquarters or index >= game.contract.HOUSES:
		return
	zoom_progress = 0.0 if enabled and not closeup and animate and not game.state.reduced_motion else 1.0
	closeup = enabled
	selected_house = index if enabled else -1
	impact = 0.0
	cancel_hold()
	effects.clear()
	refresh_lots(true)
	player = plot.target
	queue_redraw()
	camera_changed.emit()

func refresh_lots(force: bool = false) -> void:
	var changed: bool = active_house != game.state.house
	plot = detail if closeup else active_lot
	if changed or force:
		estate_layer.visible = not closeup or zoom_progress < 1.0
		active_lot.visible = not closeup and not game.state.done
		detail.visible = closeup
		if not closeup:
			for lot in lots:
				lot.visible = game.state.done or lot.house_index != game.state.house
				if lot.visible:
					lot.update_plot(game)
			estate_cache.render_target_update_mode = SubViewport.UPDATE_ONCE
		plot.house_index = viewed_house()
		plot.queue_redraw()
		position_plot()
	plot.update_plot(game)
	if changed:
		active_house = game.state.house
		player = plot.target


func estate_scale() -> float:
	return minf(size.x / Estate.SIZE.x, size.y / Estate.SIZE.y)

func estate_origin() -> Vector2:
	return (size - Estate.SIZE * estate_scale()) * 0.5

func lot_layout(index: int) -> Vector2:
	var centre: Vector2 = (Estate.PARK_LOTS if commercial else Estate.LOTS)[index]
	return centre - Vector2(500,410) * Estate.LOT_SCALE

func lot_origin(index: int) -> Vector2:
	return estate_origin() + lot_layout(index) * estate_scale()

func lot_at(point: Vector2) -> int:
	if closeup or estate_scale() <= 0.0:
		return -1
	var local := (point - estate_origin()) / estate_scale()
	var centres := Estate.PARK_LOTS if commercial else Estate.LOTS
	for index in range(centres.size()):
		var relative: Vector2 = local - centres[index]
		# Cover the whole roof, walls and front door, with extra room for a finger.
		# The road between the two rows remains free for tap and hold work.
		if not commercial and Rect2(-133,-216,266,252).has_point(relative):
			return index
		if commercial and Rect2(-145,-90,290,185).has_point(relative):
			return index
		if Rect2(-107,-51,214,102).has_point(relative - MARKER_OFFSET):
			return index
	return -1

func position_plot() -> void:
	if plot == null:
		return
	if estate_layer.visible:
		# Keep the street aligned with the chosen roof throughout the camera move.
		var street_scale := art_scale() / Estate.LOT_SCALE
		estate_layer.position = art_offset() - (lot_layout(viewed_house()) + MAP_MARGIN) * street_scale
		estate_layer.size = (Estate.SIZE + MAP_MARGIN * 2.0) * street_scale
	plot.position = art_offset()
	plot.scale = Vector2.ONE * art_scale()

func cancel_hold() -> void:
	pointer = -2

func _gui_input(event: InputEvent) -> void:
	if headquarters:
		return
	if event is InputEventMouseMotion:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if lot_at(event.position) >= 0 else Control.CURSOR_ARROW
		return
	var down := false
	var id := -1
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			return
		down = event.pressed
	elif event is InputEventScreenTouch:
		down = event.pressed
		id = event.index
	else:
		return
	if down and pointer == -2:
		if art_scale() <= 0.0:
			return
		var index := lot_at(event.position)
		if not inspecting() and not game.event_state.id.is_empty() and event.position.distance_to(event_centre()) <= EVENT_RADIUS:
			game.event_state.tap(game)
		elif index >= 0:
			mouse_default_cursor_shape = Control.CURSOR_ARROW
			set_closeup(true,index,true)
		elif not game.state.done and not inspecting():
			last_point = (event.position - art_offset()) / art_scale()
			pointer = id
			repeat = game.catalog.balance.hold_interval
			worked.emit(false)
	elif not down and id == pointer:
		cancel_hold()
	accept_event()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		cancel_hold()

func _process(delta: float) -> void:
	if not is_visible_in_tree() or game == null:
		return
	time += delta
	if not headquarters:
		if zoom_progress < 1.0:
			zoom_progress = minf(1.0,zoom_progress + delta / ZOOM_DURATION)
			estate_layer.visible = zoom_progress < 1.0
			position_plot()
			queue_redraw()
		refresh_lots()
		player = plot.target if game.state.reduced_motion else player.move_toward(plot.target,delta*140)
	var was_shaking := impact > 0.0
	impact = maxf(0,impact-delta*4)
	if not headquarters and closeup and was_shaking:
		position_plot()
	if pointer != -2:
		if game.state.done or headquarters or inspecting():
			cancel_hold()
		else:
			repeat -= delta
			if repeat <= 0:
				var interval: float = game.catalog.balance.hold_interval
				repeat = maxf(0.0, repeat + interval)
				worked.emit(true)
	for i in range(effects.size() - 1, -1, -1):
		effects[i].age += delta
		if effects[i].age > 1.05:
			effects.remove_at(i)
	redraw += delta
	if redraw >= 1.0 / 30.0:
		redraw = 0.0
		queue_redraw()

func feedback(kind: String, amount: float) -> void:
	if inspecting():
		return
	if kind=="work" and not game.state.reduced_motion:
		impact = 1.0
	if effects.size() >= 12:
		effects.pop_front()
	var position := player if kind == "work" else Vector2(500, 505)
	effects.append({"kind": kind, "amount": amount, "p": position, "age": 0.0})

func art_scale() -> float:
	if not headquarters and not closeup:
		return estate_scale() * Estate.LOT_SCALE
	var final_scale := minf(size.x / 1000.0, size.y / (740.0 if headquarters else 850.0))
	return lerpf(estate_scale() * Estate.LOT_SCALE,final_scale,zoom_weight()) if closeup else final_scale

func zoom_weight() -> float:
	return 1.0 - pow(1.0 - zoom_progress,3.0)

func art_offset() -> Vector2:
	if headquarters:
		return (size - Vector2(1000,740)*art_scale())*0.5
	if not closeup:
		return lot_origin(game.state.house)
	var final_scale := minf(size.x / 1000.0,size.y / 850.0)
	var target := (size - Vector2(1000,850)*final_scale)*0.5 + Vector2(0,95*final_scale+impact*4*sin(time*70))
	return lot_origin(viewed_house()).lerp(target,zoom_weight())

func _draw() -> void:
	if not fleet_preview.is_empty():
		draw_set_transform(Vector2(size.x*0.43,size.y*0.79),0,Vector2.ONE * minf(size.x/193.0,size.y/113.0))
		draw_vehicle(fleet_preview,0.0,true)
		return
	if game == null or art_scale() <= 0:
		return
	if headquarters:
		draw_texture_rect(Plot.MEADOW,Rect2(Vector2.ZERO,size),false)
	draw_set_transform(art_offset(), 0, Vector2.ONE * art_scale())
	if headquarters:
		draw_hq()
	else:
		if not game.state.done and not inspecting():
			draw_scene()
		elif not closeup:
			draw_effects()
		if not closeup:
			draw_lot_markers()
	if headquarters or closeup:
		butterflies()
	if not headquarters and not inspecting() and not game.event_state.id.is_empty():
		draw_event(0.0 if game.state.reduced_motion else time)
	draw_set_transform(Vector2.ZERO)
	draw_style_box(scene_frame,Rect2(Vector2.ZERO,size))

func butterflies() -> void:
	if game.state.reduced_motion:
		return
	for i in range(3):
		var t := time * 0.85 + i * 2.2
		var p := Vector2(195 + 118*sin(t), 168 + 52*sin(t*1.8)+9*cos(t*5))
		var spread := 5.5 + 4.0*cos(t*18)
		var tint := Color("#fff8cb") if i != 1 else Color("#ffae26")
		for side in [-1,1]:
			var tip := p + Vector2(side*spread,-6)
			line(p,tip,Color("#593524"),7)
			line(p,tip,tint,5)
		line(p,p+Vector2(0,4),INK,3)

var impact := 0.0
var player := Vector2.ZERO

func draw_scene() -> void:
	var stage: Array = game.stage_data()
	var fraction := float(game.state.work) / float(stage[3])
	var objects: Array = []
	var piles := 0
	match stage[2]:
		"pit","trench","formation","footings","park_dug": piles = ceili(fraction*4)
		"pipe","chambers": piles = 4
		"graded","gravel","patio_type1","extension_fill","park_aggregate": piles = ceili((1.0-fraction)*4)
	for i in range(piles):
		objects.append([Vector2(755+i*42,423+i*22),"soil",0])
	objects.append([Vector2(886,345),"cabin",1])
	for point: Vector2 in [Vector2(67,451),Vector2(123,485),Vector2(706,584),Vector2(782,538)]:
		objects.append([point,"cone",0])
	var motion := time if not game.state.reduced_motion and not game.state.done else 0.0
	var roles: Array = []
	var activity: String = game.activity()
	var loading: bool = activity in ["","excavate","clear","aggregate"]
	var pouring: bool = activity == "concrete"
	var cycle := fposmod(motion,7.0)
	for role: String in game.production.CREW_POWER:
		if game.level(role)>0 and roles.size()<8:
			roles.append(role)
	for role: String in game.production.CREW_POWER:
		for n in range(mini(8-roles.size(),game.level(role)-1)):
			roles.append(role)
	for n in range(mini(8-roles.size(),game.level("temp"))):
		roles.append("crew")
	for i in range(roles.size()):
		var t := fposmod(motion*0.155+i*0.37,1.0)
		var dest := iso(1+(i*3)%7,4+i%4)
		if game.state.site == 2 or commercial:
			var work_index := mini(plot.completed+i,plot.cells.size()-1)
			var cell: Vector2i = plot.cells[work_index]
			dest = iso(cell.x,cell.y)+Vector2(38,29)
		var materials := iso(7.7,2.8)
		if game.state.site != 2 and not commercial and activity in ["brick","drain","pave","concrete","setout","finish"]:
			dest = plot.target + Vector2(46+i%3*38,-21-i/3*35)
		if activity == "brick" and roles[i] == "labourer":
			materials = iso(8.1,3.4)
		var pos := dest.lerp(materials, smoothstep(0.35,0.66,t)-smoothstep(0.7,1.0,t))
		if roles[i]=="manager" or game.event_state.id=="tea":
			pos = Vector2(746+i%4*40,338+i/4*50)
		objects.append([pos,"crew",{"i":i,"role":roles[i],"walk":t>0.35,"carry":t>0.65}])
	objects.append([player+Vector2(-31,6),"crew",{"i":0,"role":"player","walk":player.distance_to(plot.target)>6}])
	if game.level("barrow")>0:
		var bar := iso(3.5+sin(motion*0.85)*2.6,8.1)
		objects.append([bar,"crew",{"i":1,"role":"barrow","walk":true}])
	if game.has_excavator():
		var excavator := "heavy_digger" if game.level("excavator_3t") > 0 else ("excavator" if game.level("excavator") > 0 else "micro")
		var digging: bool = loading or game.event_state.id == "digger"
		var position := iso(6.7,4.4) if digging else Vector2(826,384)
		objects.append([position,"vehicle",[excavator, loading and game.event_state.id != "digger"]])
	if game.level("dumper")+game.level("dumper_3t")>0:
		var travel := smoothstep(2.4,4.3,cycle)-smoothstep(5.4,7.0,cycle) if loading else 0.0
		var dumper_type := "heavy_dumper" if game.level("dumper_3t") > 0 else "dumper"
		var position := (iso(6.7,4.4)+Vector2(98,11)).lerp(iso(2,6),travel) if loading else Vector2(855,457)
		objects.append([position,"vehicle",[dumper_type,loading]])
	if game.level("compactor")>0:
		var compact_pos := Vector2(750,312)
		var compacting: bool = stage[2] in ["gravel","compacted","graded"] or activity in ["aggregate","compact"]
		if compacting:
			var lane := 5.5 - 2.0*cos(motion*PI/25.0)
			if stage[2] in ["gravel","patio_type1"]:
				lane = minf(lane,3.5+floorf(fraction*5))
			compact_pos = iso(4.0-3.2*cos(motion*PI/5.0),lane)
		objects.append([compact_pos,"vehicle",["compactor",compacting]])
	if game.level("roller") > 0:
		var rolling := activity in ["compact","surfacing"]
		var pos: Vector2 = plot.target+Vector2(58+sin(motion*1.7)*36,24) if rolling else Vector2(826,444)
		objects.append([pos,"vehicle",["roller",rolling]])
	if game.level("handler")>0:
		objects.append([iso(3.3,3.4)+Vector2(cos(motion)*24,0),"vehicle",["handler",true]])
	if game.level("mixer") > 0:
		var mixing := activity in ["concrete","brick"]
		var mixer_pos: Vector2 = plot.target + Vector2(-55,-10) if mixing else iso(2.3,3.0)
		objects.append([mixer_pos,"vehicle",["mixer",mixing]])
	if game.level("saw") > 0:
		var cutting := activity == "pave"
		var saw_pos: Vector2 = plot.target+Vector2(-61,15) if cutting else iso(2.1,3.7)
		objects.append([saw_pos,"vehicle",["saw",cutting]])
	if pouring:
		# A supplier handles the pour even if the player has no owned mixer.
		var truck_arrival := smoothstep(0.0,1.5,cycle)-smoothstep(5.0,7.0,cycle)
		var tip: Vector2 = plot.target + Vector2(-85,-19)
		objects.append([tip+Vector2(-160*(1.0-truck_arrival),0),"pour",cycle])
	objects.sort_custom(func(a: Array, b: Array) -> bool: return a[0].y < b[0].y)
	for item: Array in objects:
		draw_object(item[0], item[1], item[2], motion)
	draw_effects()

func draw_lot_markers() -> void:
	draw_set_transform(estate_origin(),0,Vector2.ONE*estate_scale())
	for index in range(Estate.LOTS.size()):
		var centre: Vector2 = (Estate.PARK_LOTS if commercial else Estate.LOTS)[index]
		var p := centre + MARKER_OFFSET
		var complete: bool = game.state.done or index < game.state.house
		var active: bool = not game.state.done and index == game.state.house
		var fill := Color("#18382cf0")
		if complete:
			fill = Color("#217053")
		elif active:
			fill = GOLD
		var text := "%s %d" % ["ZONE" if commercial else "HOUSE",index+1]
		var font := ThemeDB.fallback_font
		var width := font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,27).x
		var tick_space := 28.0 if complete else 0.0
		var left := p.x-(width+tick_space)*0.5
		draw_style_box(pill(fill),Rect2(left-19,p.y-24,width+tick_space+38,47))
		if complete:
			var checkmark := PackedVector2Array([Vector2(left,p.y),Vector2(left+6,p.y+7),Vector2(left+19,p.y-7)])
			draw_polyline(checkmark,Color("#bbf6a5"),4,true)
		caption(Vector2(left+tick_space,p.y+9),text,27,INK if active else Color.WHITE)

func pill(colour: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = colour
	box.set_corner_radius_all(20)
	box.border_color = Color("#f4d39e64")
	box.set_border_width_all(2)
	return box

func draw_object(p: Vector2, kind: String, detail: Variant, motion: float, zoom := 1.0) -> void:
	draw_set_transform(art_offset() + p * art_scale(), 0, Vector2.ONE * art_scale()*zoom)
	if kind == "crew":
		var build := Vector2(1.32,1.27) if detail.role=="player" else Vector2(1.03+0.14*(detail.i%3),1.02+0.1*(detail.i%2))
		draw_set_transform(art_offset()+p*art_scale(),0,build*art_scale()*zoom)
	match kind:
		"cabin":
			building(int(detail))
			brand(Vector2(0,-32),112,12)
		"tree": tree(motion)
		"cone": cone()
		"pallet": pallet()
		"soil": soil()
		"crew": worker(motion, detail)
		"vehicle":
			draw_vehicle(detail[0],motion if detail[1] else 0.0,detail[1])
			if detail[0] != "barrow":
				brand(Vector2(0,-18),64,9)
		"pour": concrete_delivery(detail)
	draw_set_transform(art_offset(), 0, Vector2.ONE * art_scale())

func building(tier: int) -> void:
	if tier == 0:
		oval(Vector2(0,-12),75,30,Color("#21382050"))
		draw_texture_rect(preload("res://assets/shed.svg"),Rect2(-78,-133,156,139),false)
		return
	if tier == 1:
		oval(Vector2(0,-14),80,32,Color("#21382050"))
		draw_texture_rect_region(YARD,Rect2(-82,-143,164,164),Rect2(192,0,192,192))
		return
	var width := 55.0 + tier * 15.0
	var height := 42.0 + tier * 13.0
	var dusk: Color = [Color("#80644b"), Color("#526b69"), Color("#647978")][tier]
	var light := dusk.lightened(0.2)
	oval(Vector2(0, 5), width * 1.15, width * 0.50, Color("#5c786455"))
	poly([[-width, -width*0.47],[0,0],[0,-height],[-width,-height-width*0.47]], dusk, INK)
	poly([[0,0],[width,-width*0.47],[width,-height-width*0.47],[0,-height]], light, INK)
	for row in range(1, int(height / 11.0)):
		var h := float(row*11)
		line(Vector2(-width,-width*0.47-h), Vector2(0,-h), dusk.darkened(0.18), 1)
		line(Vector2(0,-h), Vector2(width,-width*0.47-h), light.lightened(0.2), 1)
	var roof := Color("#3d5555")
	var peak := 11.0
	poly([[-width-5,-height-width*0.47], [0,-height-width*0.94-peak], [width+5,-height-width*0.47], [0,-height+3]], roof, INK, 3)
	window(Vector2(-width*0.68,-height*0.45-width*0.32), 29, 27, 1)
	window(Vector2(width*0.55,-height*0.45-width*0.26), 34, 29, -1)
	var door := Color("#deb477")
	var dx := 13.0
	poly([[dx,-7],[dx+25,-19],[dx+25,-63],[dx,-51]], door, INK)
	line(Vector2(dx+8,-30),Vector2(dx+13,-32),GOLD,3)

func window(p: Vector2, w: float, h: float, lean: float) -> void:
	var t := w * 0.47 * lean
	poly([[p.x,p.y],[p.x+w,p.y+t],[p.x+w,p.y+t-h],[p.x,p.y-h]], Color("#8fbcbd"), Color("#f2ddbc"), 4)
	line(p + Vector2(w*0.5, t*0.5), p + Vector2(w*0.5,t*0.5-h), Color("#f2ddbc"), 2)
	line(p - Vector2(0,h*0.54), p + Vector2(w,t-h*0.54), Color("#f2ddbc"), 2)

func tree(motion: float) -> void:
	oval(Vector2(7,2),38,15,Color("#46695466"))
	line(Vector2.ZERO,Vector2(0,-57),Color("#684e3f"),10)
	line(Vector2(0,-32),Vector2(20,-58),Color("#89674a"),5)
	for i in range(6):
		var p := Vector2(sin(i * 3.2 + 1.0) * 31 + sin(motion * 1.1) * 1.5,-57 + cos(i * 2.2) * 25)
		draw_circle(p, 24.0 - i % 2 * 3.0, Color("#4d795c").lightened(i * 0.065), true, -1, true)
		oval(p + Vector2(-5,-9), 12, 5, Color("#a5ba795e"))

func cone() -> void:
	oval(Vector2(0,2),14,6,Color("#39464377"))
	poly([[-12,0],[0,6],[12,0],[0,-6]],INK)
	poly([[-8,0],[0,3],[8,0],[2,-24],[-2,-24]],Color("#e67c4e"),INK,1.5)
	poly([[-5,-10],[0,-7],[5,-10],[4,-15],[0,-13],[-4,-15]],Color("#fff0cf"))

func pallet() -> void:
	oval(Vector2(1,4),38,16,Color("#39464355"))
	for i in range(3):
		var y := i * -8
		poly([[-31,y-3],[0,y+11],[33,y-3],[1,y-18]],Color("#aa8156"),INK,1.6)
	for i in range(3):
		var x := i * 14 - 13
		line(Vector2(x, -8), Vector2(x, -28), Color("#8d5945"), 11)
		line(Vector2(x-2, -12), Vector2(x-2, -29), Color("#e99a64"), 7)

func soil() -> void:
	oval(Vector2(0,3),47,20,Color("#4e473c66"))
	poly([[-45,0],[-28,-15],[-11,-19],[5,-36],[25,-23],[45,-3],[18,12],[-16,12]],Color("#99694f"),INK)
	poly([[-45,0],[-28,-15],[-11,-19],[5,-36],[18,-17],[6,-2],[-16,12]],Color("#b88762"))
	for i in range(7):
		oval(Vector2(i*10-28,-6-i%3*5),3,2,Color("#704d40"))

func worker(motion: float, info: Dictionary) -> void:
	var role: String = info.role
	var phase := motion * 6.0 + int(info.i) * 2.34
	var bob := sin(phase) * 1.5
	var resting: bool = role=="manager" or (not headquarters and ((game.event_state.id=="tea" and role!="player") or game.state.done))
	var walking: bool = info.get("walk",false) and not resting
	var stride := sin(phase) * 8 if walking else 0.0
	if role=="player":
		bob += impact*7
		phase = motion*2.2+impact*3.7
	for foot in [-1,1]:
		var boot := Vector2(foot*(9-stride),-2)
		line(boot-Vector2(4,0),boot+Vector2(10,0),INK,9)
		line(boot-Vector2(3,1),boot+Vector2(8,1),Color("#b47436"),4)
	var skin := Color("#bf855f") if role in ["grounder","ganger"] else Color("#edb981")
	oval(Vector2(18,9),29,10,Color("#243f3a48"))
	oval(Vector2(1,3),22,7,Color("#243f3a72"))
	line(Vector2(-7,-19),Vector2(-9+stride,-2),INK,8)
	line(Vector2(7,-19),Vector2(9-stride,0),INK,8)
	var portrait := 1 if role=="barrow" else int(PORTRAITS.get(role,1))
	draw_texture_rect_region(CREW,Rect2(-32,-88+bob,64,96),Rect2(portrait*128,0,128,192))
	if role=="barrow" and not resting:
		line(Vector2(9,-36),Vector2(26,-23),skin,7)
		line(Vector2(24,-22),Vector2(82,-9),INK,5)
		draw_circle(Vector2(73,-7),11,INK)
		draw_circle(Vector2(73,-7),5,GOLD)
		poly([[34,-29],[90,-27],[75,-12],[48,-14]],Color("#399aa0"),INK,3)
		poly([[36,-29],[52,-38],[70,-36],[85,-27]],Color("#9f6242"),INK)
	elif resting:
		var lift := 11.0*(sin(motion*2)+1.0)*0.5
		line(Vector2(9,-35),Vector2(17,-34-lift),skin,7)
		draw_arc(Vector2(25,-37-lift),6,0,TAU,14,Color.WHITE,3)
		draw_rect(Rect2(12,-45-lift,14,16),Color("#ffedc6"))
	elif not headquarters and game.activity()=="chamber":
		var lift := 13.0 if walking else 9.0+sin(phase)*7.0
		var p := Vector2(25,-15-lift)
		oval(p+Vector2(0,5),16,9,INK)
		oval(p,16,9,Color("#a9b3ac"))
		oval(p-Vector2(0,2),15,8,Color("#d3c4a5"))
		oval(p-Vector2(0,3),9,4,Color("#2e4242"))
		line(Vector2(-8,-37),p+Vector2(-9,1),skin,6)
	elif not headquarters and (game.stage_data()[2]=="pipe" or game.activity()=="drain"):
		var lift := 18.0 if walking else 11.0+sin(phase)*10
		line(Vector2(-9,-36),Vector2(11,-12-lift),skin,7)
		line(Vector2(7,-18-lift),Vector2(48,3-lift),INK,17)
		line(Vector2(7,-18-lift),Vector2(48,3-lift),Color("#ff7528"),13)
		oval(Vector2(48,3-lift),5,7,Color("#76352a"))
	elif not headquarters and game.activity() in ["brick","pave","concrete","setout","finish"] and not walking and not info.get("carry",false):
		work_tool(game.activity(), phase, skin, bob)
	elif info.get("carry",false) or (not headquarters and (game.stage_data()[2] in ["paving","lawn","restored","chambers","edged"] or game.activity() in ["brick","pave"])):
		var lift := 0.0 if walking else 12.0*sin(phase)
		var load_colour := Color("#82ae40") if game.stage_data()[2] in ["lawn","restored"] else Color("#c5875e")
		poly([[5,-38+lift],[31,-42+lift],[41,-31+lift],[40,-18+lift],[9,-21+lift]],load_colour,INK,2)
		line(Vector2(9,-37),Vector2(29,-21+lift),skin,6)
	elif walking:
		line(Vector2(8,-36+bob),Vector2(15,-30+bob),skin,6)
		line(Vector2(-8,-36),Vector2(-12+stride,-23),skin,6)
	else:
		var angle := phase if role != "grounder" else phase * 0.8
		var hand := Vector2(13,-35+bob)
		var end := Vector2(30 + cos(angle)*12,-4 + sin(angle)*14)
		line(Vector2(8,-38+bob),hand,skin,6)
		line(hand - Vector2(5,10),end,Color("#71533e"),4)
		var tip := end + Vector2(8,8)
		poly([[end.x-4,end.y+2],[end.x+4,end.y-4],[tip.x+4,tip.y],[tip.x,tip.y+5],[tip.x-6,tip.y+2]],Color("#8daca8"),INK,1.5)

func operator_head(p: Vector2) -> void:
	draw_circle(p,11,INK)
	draw_circle(p,9,Color("#efb37d"))
	draw_circle(p+Vector2(4,0),2,INK)
	draw_arc(p-Vector2(0,4),8,PI,TAU,16,GOLD,7)
	line(p+Vector2(-11,-4),p+Vector2(14,-4),GOLD,4)

func digger(motion: float, scale_up: float) -> void:
	oval(Vector2(12,4),62*scale_up,18,Color("#3c4a3e77"))
	draw_texture_rect(EXCAVATOR,Rect2(-63*scale_up,-87*scale_up,128*scale_up,109*scale_up),false)
	operator_head(Vector2(-15,-55))
	var joint := Vector2(21,-38)
	var cycle := fposmod(motion,7.0)
	var lift := smoothstep(0.65,1.9,cycle)-smoothstep(2.6,5.8,cycle)
	var reach := smoothstep(0.85,2.0,cycle)-smoothstep(2.6,5.5,cycle)
	var elbow := Vector2((38+reach*21)*scale_up,-63-lift*46)
	var bucket := Vector2((51+reach*49)*scale_up,-5-lift*77)
	var tilt := smoothstep(1.9,2.3,cycle)-smoothstep(2.4,2.9,cycle)
	for thickness in [13.0,8.0]:
		var colour := INK if thickness > 10 else GOLD
		line(joint,elbow,colour,thickness)
		line(elbow,bucket,colour,thickness)
	line(joint+Vector2(2,6),elbow+Vector2(5,13),STEEL,4)
	draw_circle(elbow,4,INK,true,-1,true)
	draw_circle(bucket,6,INK)
	var curl := 1.4*tilt-0.45
	var tooth := Vector2(-15,12).rotated(curl)
	var lip := Vector2(8,14).rotated(curl)
	var back := Vector2(12,-4).rotated(curl)
	draw_colored_polygon(PackedVector2Array([bucket,bucket+back,bucket+lip,bucket+tooth]),Color("#536177"))
	draw_polyline(PackedVector2Array([bucket,bucket+back,bucket+lip,bucket+tooth,bucket]),INK,3,true)
	for i in range(3):
		var edge := bucket+tooth.lerp(lip,0.3*i)
		line(edge,edge+Vector2(-3,5).rotated(curl),INK,3)
	if cycle>0.6 and cycle<2.15:
		oval(bucket+Vector2(1,15),15,9,Color("#975032"))
	if cycle>2.0 and cycle<2.5:
		for i in range(4):
			var drift := fposmod(motion*3.0 + i*0.2,1.0)
			oval(bucket + Vector2(10 + i*4, 15 + drift*63),3.2,2,Color("#8a654d"))

func dumper(motion: float, model: int, heavy := false) -> void:
	oval(Vector2(0,4),45,15,Color("#3c4a3e66"))
	for x in ([-32,10,37] if heavy else [-26,26]):
		draw_circle(Vector2(x,-4),16 if heavy else 13,INK,true,-1,true)
		draw_circle(Vector2(x,-4),6,Color("#9a975e"),true,-1,true)
		line(Vector2(x,-4)+Vector2.from_angle(motion*6)*4,Vector2(x,-4)-Vector2.from_angle(motion*6)*4,INK,2)
	poly([[-35,-11],[35,-11],[42,-24],[16,-29],[-32,-26]],GOLD,INK,2)
	poly([[-28,-22],[-28,-51],[-8,-57],[9,-49],[9,-23]],Color("#eebb57"),INK,2)
	poly([[-23,-47],[-7,-52],[4,-47],[4,-29],[-23,-29]],CYAN,INK,1.5)
	operator_head(Vector2(-10,-41))
	if model == 1:
		var cycle := fposmod(motion,7.0)
		var tip := smoothstep(4.3,4.8,cycle)-smoothstep(5,5.4,cycle)
		if cycle>2.12 and cycle<4.75:
			oval(Vector2(32,-47),24,11,Color("#ba7943"))
		poly([[6,-27-tip*25],[49 if heavy else 40,-23],[72 if heavy else 58,-46+tip*22],[6,-52-tip*16]],Color("#f5ac28"),INK,3)
		for i in range(3):
			var rib := Vector2(15+i*11,-42+tip*(i*6-6))
			line(rib,rib+Vector2(-3,10-tip*5),Color("#af6627"),3)
		line(Vector2(8,-49-tip*16),Vector2(55,-44+tip*22),GOLD,5)
		if tip>0.65:
			for i in range(7):
				oval(Vector2(55+i*3,-21+fposmod(motion*100+i*7,30)),5,3,Color("#9e6144"))
	else:
		line(Vector2(-13,-28),Vector2(47,-53+sin(motion)*8),INK,12)
		line(Vector2(-13,-28),Vector2(47,-53+sin(motion)*8),GOLD,8)
		line(Vector2(47,-53+sin(motion)*8),Vector2(56,-24),STEEL,5)
		line(Vector2(56,-24),Vector2(73,-20),STEEL,5)

func compactor(motion: float, running: bool) -> void:
	oval(Vector2(0,2),27,10,Color("#40544777"))
	poly([[-22,-1],[5,5],[23,-2],[0,-8]],STEEL,INK,2)
	var shake := sin(motion*40)*1.7 if running else 0.0
	if running:
		var stride := sin(motion*9)*6
		for side in [-1,1]:
			line(Vector2(44,-20),Vector2(44+side*(8+stride),0),INK,8)
		draw_texture_rect_region(CREW,Rect2(15,-78,58,87),Rect2(384,0,128,192))
		line(Vector2(44,-36),Vector2(29,-44),Color("#efb37d"),6)
	poly([[-13,-5+shake],[14,-5+shake],[14,-21+shake],[-13,-21+shake]],GOLD,INK,2)
	draw_rect(Rect2(-9,-28+shake,20,10),STEEL)
	for x in range(-8,9,5):
		line(Vector2(x,-26+shake),Vector2(x,-22+shake),INK,2)
	line(Vector2(7,-15),Vector2(28,-46),INK,4)
	line(Vector2(24,-48),Vector2(36,-43),STEEL,4)

func company_tint() -> Color:
	return Color(game.company.COLOURS[clampi(game.state.company_colour,0,game.company.COLOURS.size()-1)])

func brand(p: Vector2, width: float, font_size: int) -> void:
	if game == null:
		return
	var tint := company_tint()
	var name: String = game.state.company_name
	var font := ThemeDB.fallback_font
	var text_width := font.get_string_size(name,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
	var fit := mini(font_size, maxi(5, floori(font_size * (width-8) / maxf(1,text_width))))
	draw_style_box(pill(tint.darkened(0.40)),Rect2(p-Vector2(width*0.5,font_size),Vector2(width,font_size+6)))
	draw_string(font,p+Vector2(-width*0.5+4,1),name,HORIZONTAL_ALIGNMENT_CENTER,width-8,fit,Color.WHITE)

func hq_structure(p: Vector2, w: float, h: float, floors: int, warehouse: bool) -> void:
	var dark := company_tint().darkened(0.28)
	var light := company_tint().lightened(0.28)
	draw_set_transform(art_offset()+p*art_scale(),0,Vector2.ONE*art_scale())
	oval(Vector2(8,4),w*1.15,w*0.51,Color("#273d354f"))
	poly([[-w,-w*0.45],[0,0],[0,-h],[-w,-h-w*0.45]],dark,INK,3)
	poly([[0,0],[w,-w*0.45],[w,-h-w*0.45],[0,-h]],light,INK,3)
	poly([[-w,-h-w*0.45],[0,-h-w*0.90],[w,-h-w*0.45],[0,-h]],Color("#596f76"),INK,3)
	for n in range(1,8):
		var x := w*n/8.0
		line(Vector2(-w+x,-h-w*0.45-x*0.45),Vector2(x,-h-x*0.45),Color("#84989a"),2)
	if warehouse:
		for n in range(3):
			var x := -w + 12 + n*w/3.0
			var y := x*0.45
			poly([[x,y],[x+w/3.0-12,y+(w/3.0-12)*0.45],[x+w/3.0-12,y+(w/3.0-12)*0.45-62],[x,y-62]],Color("#344858"),INK,2)
			for k in range(6):
				line(Vector2(x+2,y-8-k*9),Vector2(x+w/3.0-14,y+(w/3.0-14)*0.45-8-k*9),Color("#72888e"),2)
	else:
		for floor_index in range(floors):
			for n in range(3):
				var x := -w + 12 + n*w/3.0
				window(Vector2(x,x*0.45-22-floor_index*h/floors),w/3.0-17,29,1)
				var right := 10+n*w/3.0
				window(Vector2(right,-right*0.45-22-floor_index*h/floors),w/3.0-17,29,-1)
				if headquarters and n == 1:
					var person := Vector2(right+11,-right*0.45-37-floor_index*h/floors)
					draw_circle(person+Vector2(sin(time*2.3+floor_index)*2 if not game.state.reduced_motion else 0,0),4,Color("#364c57"))
					line(person+Vector2(0,5),person+Vector2(0,11),Color("#364c57"),6)
		poly([[12,-5],[42,-19],[42,-58],[12,-44]],Color("#223c4a"),INK,2)
	brand(Vector2(0,-h+12),minf(240,w*1.3),18)
	draw_set_transform(art_offset(),0,Vector2.ONE*art_scale())

func company_van(p: Vector2) -> void:
	draw_set_transform(art_offset()+p*art_scale(),0,Vector2.ONE*art_scale())
	oval(Vector2(6,4),64,18,Color("#21382d66"))
	for x in [-35,39]:
		draw_circle(Vector2(x,-1),15,INK)
		draw_circle(Vector2(x,-1),6,Color("#9ba7ac"))
	poly([[-63,-15],[45,-15],[65,-28],[55,-51],[30,-68],[-63,-68]],Color("#e7e5d4"),INK,3)
	poly([[-63,-68],[-43,-81],[37,-81],[55,-68]],Color("#f8f5e7"),INK,2)
	poly([[32,-63],[51,-50],[53,-38],[32,-38]],Color("#426879"),INK,2)
	draw_rect(Rect2(-60,-40,88,7),company_tint())
	brand(Vector2(-15,-47),90,12)
	draw_set_transform(art_offset(),0,Vector2.ONE*art_scale())

func draw_hq() -> void:
	var motion := 0.0 if game.state.reduced_motion else time
	var tier: int = game.state.hq
	var tint := company_tint()
	# A bigger compound opens at each headquarters tier.
	var breadth := 3 + tier
	for i in range(breadth):
		for j in range(4+tier):
			var tile := Vector2(500-58*i+58*j,335+32*i+32*j)
			draw_texture_rect_region(Plot.SURFACE,Rect2(tile-Vector2(58,33),Vector2(116,66)),Rect2((i+j)%8*88,150,88,50))
	for i in range(6):
		draw_object(Vector2(100+i*145,232+absf(2.5-i)*20),"tree",0,motion,1.45)
	if tier <= 1:
		draw_object(Vector2(530,420),"cabin",tier,motion,2.7)
	elif tier == 2:
		hq_structure(Vector2(520,410),135,90,1,false)
	elif tier == 3:
		hq_structure(Vector2(382,385),111,80,1,false)
		hq_structure(Vector2(685,425),130,95,1,true)
	elif tier == 4:
		hq_structure(Vector2(340,385),172,116,1,true)
		hq_structure(Vector2(700,420),145,143,2,false)
	else:
		hq_structure(Vector2(310,395),125,110,2,true)
		hq_structure(Vector2(620,450),179,246,4,false)
		hq_structure(Vector2(840,380),85,105,1,false)
	for i in range(2+tier):
		draw_object(Vector2(145+i*110,489+i*13),"pallet",0,motion,1.65)
	var parked := 0
	for machine: Dictionary in game.catalog.fleet:
		if game.level(machine.id) == 0:
			continue
		draw_object(Vector2(120+parked%4*210,568+floori(parked/4.0)*68),"vehicle",[machine.art,false],0,1.5)
		parked += 1
		if parked >= mini(2+tier,8):
			break
	if parked == 0:
		draw_object(Vector2(150,555),"vehicle",["barrow",false],0,1.8)
	for i in range(1+tier):
		var phase := motion*0.4+i*1.7
		draw_object(Vector2(240+i*105+sin(phase)*22,450+i*22),"crew",{"i":i,"role":"manager" if i==0 else "crew","walk":true},motion,1.55)
	# Delivery van travels through the front apron, stopping at the compound.
	if tier >= 1:
		company_van(Vector2(655+sin(motion*0.30)*125,631))
	if tier >= 2:
		draw_style_box(pill(tint.darkened(0.35)),Rect2(232,688,536,39))
		draw_string(ThemeDB.fallback_font,Vector2(240,716),game.state.company_name,HORIZONTAL_ALIGNMENT_CENTER,520,25,Color.WHITE)
	draw_effects()

func event_position() -> Vector2:
	match game.event_state.id:
		"digger": return iso(6.7,4.4) + Vector2(5,-68)
		"tea": return iso(8.3,2.9) + Vector2(-10,-40)
		_: return MARKS[game.event_state.target]

# Keep the same touch target in either camera and above the bottom hint.
func event_centre() -> Vector2:
	var centre := art_offset() + event_position() * art_scale()
	var margin := Vector2.ONE * EVENT_RADIUS
	return centre.clamp(margin, size - margin - Vector2(0, 97))

func draw_event(motion: float) -> void:
	draw_set_transform(event_centre(), 0, Vector2.ONE * 1.9)
	draw_circle(Vector2(0,3), 32, Color("#10212599"), true, -1, true)
	draw_circle(Vector2.ZERO, 31, INK, true, -1, true)
	draw_arc(Vector2.ZERO, 33 + sin(motion*6)*2, 0, TAU, 48, Color("#fff0bb"), 4, true)
	match game.event_state.id:
		"apprentice":
			draw_texture_rect_region(CREW,Rect2(-20,-24,32,48),Rect2(128,0,128,192))
			caption(Vector2(9,-1),"?",20,GOLD)
		"tea":
			draw_arc(Vector2(8,0),9,0,TAU,16,GOLD,4,true)
			poly([[-15,-10],[8,-10],[6,11],[-11,11]],GOLD)
		"digger":
			caption(Vector2(-9,11),str(game.event_state.hits),30,GOLD)
		"biscuit":
			draw_circle(Vector2(0,2),21,Color("#bd6728"),true,-1,true)
			draw_circle(Vector2(0,-1),20,Color("#ffcc78"),true,-1,true)
			for chip in [Vector2(-10,-8),Vector2(5,-12),Vector2(-2,1),Vector2(11,4),Vector2(-8,11)]:
				draw_circle(chip,3.7,Color("#643722"),true,-1,true)
		"cone":
			poly([[-18,14],[-5,-20],[1,-20],[13,14]],Color("#ff722e"))
			poly([[-13,1],[-10,-7],[6,-7],[9,1]],Color.WHITE)
			line(Vector2(-21,15),Vector2(16,15),GOLD,5)
			draw_circle(Vector2(19,14),13,INK,true,-1,true)
			draw_circle(Vector2(19,14),11,GOLD,true,-1,true)
			caption(Vector2(13,21),str(game.event_state.hits),19,INK)
		"key":
			draw_arc(Vector2(-10,-10),10,0,TAU,24,GOLD,6,true)
			line(Vector2(-4,-4),Vector2(17,17),GOLD,7)
			line(Vector2(8,8),Vector2(3,13),GOLD,5)
			line(Vector2(15,15),Vector2(9,21),GOLD,5)

func draw_effects() -> void:
	for fx: Dictionary in effects:
		var age: float = fx.age
		var p: Vector2 = fx.p
		var alpha := 1.0 - age / 1.05
		if not game.state.reduced_motion:
			if fx.kind == "contract":
				for i in range(64):
					var side := 1 if i%2 == 0 else -1
					var x := side * (470 - age * (140 + i*47%600))
					var y := 140 + age * (860*age - 960 - i*31%480)
					var tint: Color = [GOLD,CYAN,Color("#ff7560"),Color("#92fa9c")][i%4]
					tint.a = minf(1.0,alpha*3)
					var point := p + Vector2(x,y)
					draw_line(point,point+Vector2.from_angle(i+age*12)*18,tint,8)
			if fx.kind=="work":
				for puff in range(3):
					oval(p+Vector2((puff-1)*age*55,-age*30),8+age*18,6+age*13,Color(0.95,0.84,0.62,alpha*0.42))
			for i in range(8 if fx.kind == "work" else 16):
				var direction := Vector2.from_angle(i * 2.4)
				var drift := direction * (18 + i * 3) * age * 3
				drift.y += age * age * 36 - age * 45
				var colour: Color = Color("#b78c62") if fx.kind == "work" else [GOLD,CYAN,Color("#ef9469")][i % 3]
				colour.a = alpha
				oval(p + drift, 4 + (i % 3), 2.5, colour)
		if fx.amount > 0 or fx.kind != "work":
			var msg: String = "+" + game.economy.pounds(fx.amount,2 if not is_equal_approx(fx.amount,roundf(fx.amount)) else 0) if fx.amount > 0 else ("CREW BOOST" if fx.kind == "event" else "UPGRADED")
			var q := p + Vector2(-35,-30-age*70)
			caption(q + Vector2(2,2),msg,26,Color(0.09,0.17,0.16,alpha))
			caption(q,msg,26,Color(1.0,0.92,0.63,alpha))

func draw_vehicle(kind: String, motion: float, running: bool) -> void:
	match kind:
		"barrow":
			oval(Vector2(10,0),58,15,Color("#43595166"))
			line(Vector2(-57,-38),Vector2(52,-10),INK,6)
			line(Vector2(-44,-28),Vector2(-32,2),STEEL,5)
			draw_circle(Vector2(46,-9),15,INK,true,-1,true)
			draw_circle(Vector2(46,-9),7,GOLD,true,-1,true)
			poly([[-38,-39],[48,-32],[31,-12],[-16,-17]],Color("#459f9e"),INK,3)
			line(Vector2(-38,-39),Vector2(48,-32),Color("#95d0be"),5)
		"micro": digger(motion,0.88)
		"excavator": digger(motion,1.18)
		"heavy_digger": digger(motion,1.46)
		"dumper": dumper(motion,1)
		"heavy_dumper": dumper(motion,1,true)
		"handler": dumper(motion,2)
		"compactor": compactor(motion,running)
		"roller": road_roller(motion,running)
		"mixer": mixer(motion)
		"saw": concrete_saw(motion)

func road_roller(motion: float,running: bool) -> void:
	oval(Vector2(8,3),67,15,Color("#25373c66"))
	for centre: Vector2 in [Vector2(-40,-10),Vector2(37,4)]:
		poly([[centre.x-20,centre.y-6],[centre.x+8,centre.y-21],[centre.x+41,centre.y-9],
			[centre.x+41,centre.y+8],[centre.x+10,centre.y+24],[centre.x-20,centre.y+13]],Color("#6c828a"),INK,3)
		oval(centre+Vector2(-6,5),15,18,Color("#3e505a"))
		oval(centre+Vector2(-6,5),9,12,Color("#a4b7ba"))
		var mark := Vector2.from_angle(motion*6.0)*7.0
		if running:
			oval(centre+Vector2(-6,5)+mark,2,2,INK)
	poly([[-49,-27],[32,-8],[72,-30],[-8,-52]],Color("#ffca58"),INK,3)
	poly([[-49,-27],[32,-8],[32,-26],[-49,-45]],Color("#dba047"),INK,3)
	poly([[32,-8],[72,-30],[72,-47],[32,-26]],Color("#b87b40"),INK,3)
	poly([[-17,-40],[18,-23],[18,-76],[-17,-93]],Color("#31434e"),INK,3)
	poly([[18,-23],[43,-39],[43,-91],[18,-76]],Color("#536c76"),INK,3)
	poly([[-12,-50],[13,-37],[13,-71],[-12,-84]],Color("#8dbdca"),INK,2)
	poly([[23,-35],[38,-44],[38,-81],[23,-72]],Color("#a2cdd3"),INK,2)
	line(Vector2(-9,-75),Vector2(9,-61),Color("#deefe5"),2)
	poly([[-23,-92],[3,-109],[48,-91],[20,-73]],Color("#ffd371"),INK,3)
	oval(Vector2(21,-101),6,4,Color("#ef9a44"))

func mixer(motion: float) -> void:
	oval(Vector2(5,1),50,13,Color("#43595166"))
	line(Vector2(-23,-32),Vector2(35,0),INK,7)
	line(Vector2(17,-32),Vector2(-26,-3),STEEL,6)
	draw_circle(Vector2(-29,-6),12,INK,true,-1,true)
	draw_circle(Vector2(-29,-6),5,GOLD,true,-1,true)
	poly([[-40,-44],[-22,-77],[17,-74],[34,-52],[23,-28],[-10,-22]],Color("#dd943d"),INK,3)
	oval(Vector2(25,-57),16,19,INK)
	oval(Vector2(26,-57),11,13,Color("#774928"))
	for i in range(3):
		var rib := Vector2(i*13-22, -61+sin(motion*5.0+i)*5.0)
		line(rib,rib+Vector2(13,28),GOLD,4)
	line(Vector2(38,-54),Vector2(47,-49),STEEL,6)

func concrete_saw(motion: float) -> void:
	oval(Vector2(2,0),43,11,Color("#43595166"))
	draw_circle(Vector2(28,-19),20,INK,true,-1,true)
	draw_circle(Vector2(28,-19),16,Color("#afbcb9"),true,-1,true)
	for i in range(8):
		var blade := Vector2.from_angle(i*TAU/8.0+motion*17.0)
		line(Vector2(28,-19)+blade*10,Vector2(28,-19)+blade*16,STEEL,3)
	poly([[-39,-19],[-44,-42],[-19,-53],[27,-48],[41,-34],[13,-20]],Color("#ec874a"),INK,3)
	line(Vector2(-34,-40),Vector2(-52,-48),INK,7)
	line(Vector2(-18,-49),Vector2(-9,-62),INK,5)
	line(Vector2(-9,-62),Vector2(13,-61),INK,5)
	if motion > 0.0:
		for i in range(4):
			var drift := fposmod(motion*3.0+i*0.23,1.0)
			oval(Vector2(40+drift*28,-3-drift*18),6,3,Color("#e4ceab"))

func concrete_delivery(cycle: float) -> void:
	oval(Vector2(-14,0),67,16,Color("#43595166"))
	for x in [-57,12,43]:
		draw_circle(Vector2(x,-4),14,INK,true,-1,true)
		draw_circle(Vector2(x,-4),6,Color("#c0c4ab"),true,-1,true)
	poly([[-75,-15],[-65,-56],[-38,-62],[-28,-21],[56,-15],[55,-7],[-69,-7]],Color("#a6c0aa"),INK,3)
	poly([[-65,-38],[-61,-51],[-44,-54],[-40,-37]],CYAN,INK,2)
	poly([[-33,-52],[-2,-75],[39,-63],[52,-42],[35,-22],[-12,-28]],Color("#e9d9a9"),INK,3)
	line(Vector2(-16,-58),Vector2(18,-31),Color("#ed9458"),9)
	line(Vector2(10,-69),Vector2(40,-45),Color("#ed9458"),9)
	line(Vector2(51,-42),Vector2(84,-10),STEEL,12)
	if cycle > 1.5 and cycle < 5.0:
		line(Vector2(82,-10),Vector2(94,8),Color("#d3d0ba"),8)
		for i in range(4):
			var drip := fposmod(cycle*8.0+i*0.17,1.0)
			oval(Vector2(93+drip*9,6+drip*18),4,3,Color("#b6b6a7"))

func work_tool(activity: String, phase: float, skin: Color, bob: float) -> void:
	var hand := Vector2(26,-20+sin(phase)*12)
	line(Vector2(9,-38+bob),hand,skin,7)
	match activity:
		"setout":
			line(hand,Vector2(50,-2),Color("#fff1a3"),4)
			line(Vector2(48,0),Vector2(48,-26),Color("#b97544"),5)
		"brick","pave":
			line(hand,hand+Vector2(14,10),Color("#885937"),5)
			poly([[hand.x+14,hand.y+10],[hand.x+28,hand.y+14],[hand.x+21,hand.y+4]],STEEL,INK,2)
		_:
			line(hand-Vector2(7,12),Vector2(52,2),Color("#a37146"),5)
			line(Vector2(36,3),Vector2(70,7),STEEL,5)
