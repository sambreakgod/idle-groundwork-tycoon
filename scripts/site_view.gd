extends "res://scripts/site_art.gd"

signal worked(held: bool)

const MARKS := [Vector2(311, 525), Vector2(732, 450), Vector2(242, 412)]
const Plot = preload("res://scripts/plot.gd")
const CREW = preload("res://assets/crew.png")
const EXCAVATOR = preload("res://assets/excavator.png")
const TRADES := ["player","crew","grounder","driver","ganger","manager"]
var plot := Plot.new()

var game
var headquarters := false
var time := 0.0
var redraw := 0.0
var repeat := 0.0
var pointer := -2
var effects: Array[Dictionary] = []
var next_tap := 0.0
var last_point := Vector2(514, 560)

func _ready() -> void:
	add_child(plot)
	if not headquarters:
		plot.update_plot(game)
		player = plot.target
		resized.connect(position_plot)
		position_plot()
	mouse_exited.connect(cancel_hold)
	visibility_changed.connect(cancel_hold)

func position_plot() -> void:
	plot.position = art_offset()
	plot.scale = Vector2.ONE * art_scale()

func cancel_hold() -> void:
	pointer = -2

func _gui_input(event: InputEvent) -> void:
	if headquarters or game.state.done:
		return
	var down := false
	var id := -1
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		down = event.pressed
	elif event is InputEventScreenTouch:
		down = event.pressed
		id = event.index
	else:
		return
	if down and pointer == -2:
		last_point = (event.position - art_offset()) / art_scale()
		if not game.event_state.id.is_empty() and last_point.distance_to(event_position()) < 45:
			game.event_state.tap(game)
		else:
			pointer = id
			if time >= next_tap:
				repeat = game.catalog.balance.hold_interval
				next_tap = time + repeat
				worked.emit(false)
			else:
				repeat = next_tap - time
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
		plot.update_plot(game)
		player = plot.target if game.state.reduced_motion else player.move_toward(plot.target,delta*140)
		position_plot()
	impact = maxf(0,impact-delta*4)
	if pointer != -2:
		if game.state.done or headquarters:
			cancel_hold()
		else:
			repeat -= delta
			if repeat <= 0:
				var interval: float = game.catalog.balance.hold_interval
				repeat = maxf(0.0, repeat + interval)
				next_tap = time + repeat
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
	if kind=="work" and not game.state.reduced_motion:
		impact = 1.0
	if effects.size() >= 12:
		effects.pop_front()
	var position := player if kind == "work" else Vector2(500, 505)
	effects.append({"kind": kind, "amount": amount, "p": position, "age": 0.0})

func art_scale() -> float:
	return minf(size.x / 1000.0, size.y / (740.0 if headquarters else 850.0))

func art_offset() -> Vector2:
	if headquarters:
		return (size - Vector2(1000,740)*art_scale())*0.5
	return Vector2((size.x-1000*art_scale())*0.5,95*art_scale()+impact*4*sin(time*70))

func _draw() -> void:
	if game == null or art_scale() <= 0:
		return
	if headquarters:
		draw_rect(Rect2(Vector2.ZERO,size),Color("#dce9da"))
	draw_set_transform(art_offset(), 0, Vector2.ONE * art_scale())
	if headquarters:
		draw_backdrop()
		draw_island()
		draw_hq()
	else:
		draw_scene()
	draw_set_transform(Vector2.ZERO)

func draw_backdrop() -> void:
	draw_circle(Vector2(833, 185), 64, Color("#f9edc4"), true, -1, true)
	for i in range(3):
		var x := 120.0 + 344.0 * i
		var y := 135.0 + sin(i * 3.0) * 40.0
		oval(Vector2(x, y), 65, 15, Color("#edf2e4"))
		oval(Vector2(x + 20, y - 9), 28, 15, Color("#edf2e4"))
	poly([[0, 340], [235, 221], [430, 324], [693, 197], [1000, 343], [1000, 740], [0, 740]], Color("#d2e1cf"))
	var muted := Color("#bdcfbe")
	for i in range(24):
		var x := float(i * 46 - 12)
		var y := 557.0 + 0.00034 * (x - 500) * (x - 500)
		line(Vector2(x, y), Vector2(x + 18, y - 10), muted)
	caption(Vector2(35, 48), "BREAKGOD STUDIOS", 19, STEEL)
	caption(Vector2(35, 88), "HEADQUARTERS" if headquarters else String(game.site_data().address).to_upper(), 32, INK)
	var tag := "BASE" if headquarters else "JOB / %02d" % (game.state.site + 1)
	caption(Vector2(854, 55), tag, 21, STEEL)

func draw_island() -> void:
	oval(Vector2(536, 517), 431, 172, Color("#bdcdbb"))
	oval(Vector2(530, 520), 411, 151, Color("#b0c3ad"))
	var a := iso(-1, -1)
	var b := iso(10, -1)
	var c := iso(10, 9)
	var d := iso(-1, 9)
	poly([[d.x,d.y], [c.x,c.y], [c.x,c.y+48], [d.x,d.y+48]], Color("#97694d"), INK)
	poly([[b.x,b.y], [c.x,c.y], [c.x,c.y+48], [b.x,b.y+48]], Color("#704f3f"), INK)
	poly([[a.x,a.y], [b.x,b.y], [c.x,c.y], [d.x,d.y]], GRASS, INK)
	for i in range(18):
		var t := float(i) / 18
		var p := d.lerp(c,t) + Vector2(0, 21 + (i * 7 % 18))
		line(p, p + Vector2(13, 6), Color("#b78864"), 3)
		p = c.lerp(b,t) + Vector2(0, 15 + (i * 11 % 23))
		line(p, p + Vector2(12, -5), Color("#90674f"), 2)
	for y in range(-1, 9):
		for x in range(-1, 10):
			var noise := posmod(x * 83 + y * 27 + x * y * 9, 31)
			var p := iso(x + 0.35, y + 0.3)
			line(p, p + Vector2(4, -4 - noise % 5), Color("#a5c080"), 2.0)
			line(p, p + Vector2(-4, -3), Color("#5d885c"), 2.0)

var impact := 0.0
var player := Vector2.ZERO

func draw_scene() -> void:
	var stage: Array = game.stage_data()
	var fraction := float(game.state.work) / float(stage[3])
	var objects: Array = []
	var piles := 0
	match stage[2]:
		"pit","trench": piles = ceili(fraction*4)
		"pipe","chambers": piles = 4
		"graded","gravel": piles = ceili((1.0-fraction)*4)
	for i in range(piles):
		objects.append([Vector2(755+i*42,423+i*22),"soil",0])
	objects.append([Vector2(886,345),"cabin",1])
	for point: Vector2 in [Vector2(67,451),Vector2(123,485),Vector2(706,584),Vector2(782,538)]:
		objects.append([point,"cone",0])
	var motion := time if not game.state.reduced_motion and not game.state.done else 0.0
	var roles: Array = []
	for role: String in game.production.CREW_POWER:
		if game.level(role)>0:
			roles.append(role)
	for role: String in game.production.CREW_POWER:
		for n in range(mini(8-roles.size(),game.level(role)-1)):
			roles.append(role)
	for n in range(mini(8-roles.size(),game.level("temp"))):
		roles.append("crew")
	for i in range(roles.size()):
		var t := fposmod(motion*0.155+i*0.37,1.0)
		var dest := iso(1+(i*3)%7,4+i%4)
		if stage[2] in ["trench","pipe","chambers"]:
			dest = iso(1+(i*3)%7,4 if i%2==0 else 7)+Vector2(-30,22)
		var pos := dest.lerp(iso(7.7,2.8), smoothstep(0.35,0.66,t)-smoothstep(0.7,1.0,t))
		if roles[i]=="manager" or game.event_state.id=="tea":
			pos = Vector2(746+i%4*40,338+i/4*50)
		objects.append([pos,"crew",{"i":i,"role":roles[i],"walk":t>0.35,"carry":t>0.65}])
	objects.append([player+Vector2(-31,6),"crew",{"i":0,"role":"player","walk":player.distance_to(plot.target)>6}])
	if game.level("barrow")>0:
		var bar := iso(3.5+sin(motion*0.85)*2.6,8.1)
		objects.append([bar,"crew",{"i":1,"role":"barrow","walk":true}])
	var cycle := fposmod(motion,7.0)
	if game.level("mini")+game.level("excavator")>0:
		objects.append([iso(6.7,4.4),"digger",game.level("excavator")>0])
	if game.level("dumper")>0:
		var travel := smoothstep(2.4,4.3,cycle)-smoothstep(5.4,7.0,cycle)
		objects.append([(iso(6.7,4.4)+Vector2(81,11)).lerp(iso(2,6),travel),"dumper",1])
	if game.level("compactor")>0:
		var compact_pos := Vector2(750,312)
		if stage[2] in ["gravel","compacted","graded"]:
			var lane := 5.5 - 2.0*cos(motion*PI/25.0)
			if stage[2]=="gravel":
				lane = minf(lane,3.5+floorf(fraction*5))
			compact_pos = iso(4.0-3.2*cos(motion*PI/5.0),lane)
		objects.append([compact_pos,"compactor",0])
	if game.level("handler")>0:
		objects.append([iso(3.3,3.4)+Vector2(cos(motion)*24,0),"dumper",2])
	objects.sort_custom(func(a: Array, b: Array) -> bool: return a[0].y < b[0].y)
	for item: Array in objects:
		draw_object(item[0], item[1], item[2], motion)
	if not game.event_state.id.is_empty():
		draw_event(motion)
	draw_effects()
	var control := "CONTRACT COMPLETE" if game.state.done else "TAP OR HOLD TO WORK"
	var tag_width := 314
	draw_style_box(pill(Color("#263b38")), Rect2(500-tag_width/2, 678, tag_width, 43))
	var font := ThemeDB.fallback_font
	caption(Vector2(500 - font.get_string_size(control, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x / 2, 706), control, 21, Color("#f5ead0"))

func pill(colour: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = colour
	box.set_corner_radius_all(20)
	return box

func draw_object(p: Vector2, kind: String, detail: Variant, motion: float) -> void:
	draw_set_transform(art_offset() + p * art_scale(), 0, Vector2.ONE * art_scale())
	if kind == "crew":
		var build := Vector2(1.32,1.27) if detail.role=="player" else Vector2(1.03+0.14*(detail.i%3),1.02+0.1*(detail.i%2))
		draw_set_transform(art_offset()+p*art_scale(),0,build*art_scale())
	match kind:
		"cabin": building(int(detail))
		"tree": tree(motion)
		"cone": cone()
		"pallet": pallet()
		"soil": soil()
		"crew": worker(motion, detail)
		"digger": digger(motion if game.event_state.id != "digger" else 0.0, bool(detail))
		"dumper": dumper(motion, int(detail))
		"compactor": compactor(motion)
	draw_set_transform(art_offset(), 0, Vector2.ONE * art_scale())

func building(tier: int) -> void:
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
	var resting: bool = role=="manager" or (game.event_state.id=="tea" and role!="player") or game.state.done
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
	oval(Vector2(0,1),23,9,Color("#40493766"))
	line(Vector2(-7,-19),Vector2(-9+stride,-2),INK,8)
	line(Vector2(7,-19),Vector2(9-stride,0),INK,8)
	var portrait := 1 if role=="barrow" else TRADES.find(role)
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
	elif not headquarters and game.stage_data()[2]=="pipe":
		var lift := 18.0 if walking else 11.0+sin(phase)*10
		line(Vector2(-9,-36),Vector2(11,-12-lift),skin,7)
		line(Vector2(7,-18-lift),Vector2(48,3-lift),INK,17)
		line(Vector2(7,-18-lift),Vector2(48,3-lift),Color("#ff7528"),13)
		oval(Vector2(48,3-lift),5,7,Color("#76352a"))
	elif info.get("carry",false) or (not headquarters and game.stage_data()[2] in ["paving","lawn","restored","chambers","edged"]):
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

func digger(motion: float, large: bool) -> void:
	var scale_up := 1.22 if large else 1.0
	oval(Vector2(12,4),62*scale_up,18,Color("#3c4a3e77"))
	draw_texture_rect(EXCAVATOR,Rect2(-63,-87,128,109),false)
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

func dumper(motion: float, model: int) -> void:
	oval(Vector2(0,4),45,15,Color("#3c4a3e66"))
	for x in [-26,26]:
		draw_circle(Vector2(x,-4),13,INK,true,-1,true)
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
		poly([[6,-27-tip*25],[40,-23],[58,-46+tip*22],[6,-52-tip*16]],Color("#f5ac28"),INK,3)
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

func compactor(motion: float) -> void:
	oval(Vector2(0,2),27,10,Color("#40544777"))
	poly([[-22,-1],[5,5],[23,-2],[0,-8]],STEEL,INK,2)
	var running: bool = game.stage_data()[2] in ["compacted","gravel","graded"]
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

func draw_hq() -> void:
	for y in range(2,9):
		for x in range(1,8):
			var tile := iso(x,y)+Vector2(0,23)
			var row := 3 if x in [4,5] else 4
			draw_texture_rect_region(Plot.SURFACE,Rect2(tile-Vector2(44,25),Vector2(88,50)),Rect2(x*88,row*50,88,50))
	draw_object(iso(4.7,3.3),"cabin",game.state.hq,time)
	draw_object(iso(1.3,3.4),"tree",0,time)
	draw_object(iso(8.8,6.4),"pallet",0,time)
	draw_object(iso(2.1,6.4),"crew",{"i":0,"role":"manager"},time)
	draw_object(iso(8.4,4.2),"tree",0,time)
	draw_object(iso(4.8,8.2),"cone",0,time)
	draw_effects()

func event_position() -> Vector2:
	match game.event_state.id:
		"digger": return iso(6.7,4.4) + Vector2(5,-68)
		"tea": return iso(8.3,2.9) + Vector2(-10,-40)
		_: return MARKS[game.event_state.target]

func draw_event(motion: float) -> void:
	var p := event_position()
	var pulse := 29.0 + sin(motion*6)*4
	if game.event_state.id == "apprentice":
		draw_object(p + Vector2(0,45),"crew",{"i":2,"role":"crew"},0)
		caption(p + Vector2(7,-20),"?",22,Color("#f7e1a0"))
		return
	draw_arc(p, pulse + 5,0,TAU,32,Color("#fff0bb"),4,true)
	if game.event_state.id == "tea":
		draw_circle(p,27,INK,true,-1,true)
		draw_arc(p + Vector2(8,0),9,0,TAU,16,GOLD,3,true)
		poly([[p.x-14,p.y-8],[p.x+7,p.y-8],[p.x+5,p.y+9],[p.x-10,p.y+9]],GOLD)
	else:
		draw_circle(p,24,INK,true,-1,true)
		caption(p+Vector2(-7,9),str(game.event_state.hits),25,GOLD)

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
			var msg: String = "+" + game.economy.pounds(fx.amount,2 if fx.amount < 1 else 1) if fx.amount > 0 else ("CREW BOOST" if fx.kind == "event" else "UPGRADED")
			var q := p + Vector2(-35,-30-age*70)
			caption(q + Vector2(2,2),msg,26,Color(0.09,0.17,0.16,alpha))
			caption(q,msg,26,Color(1.0,0.92,0.63,alpha))
