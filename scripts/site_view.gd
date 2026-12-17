extends Control

signal worked(held: bool)

const INK := Color("#243638")
const GOLD := Color("#ffca55")
const STEEL := Color("#41585c")
const GRASS := Color("#86ad68")
const CYAN := Color("#9ec8c5")
const MARKS := [Vector2(311, 525), Vector2(732, 450), Vector2(242, 412)]
const WORK_CELLS := 54

var game
var headquarters := false
var time := 0.0
var redraw := 0.0
var repeat := 0.0
var pointer := -2
var effects: Array[Dictionary] = []
var last_point := Vector2(514, 560)

func _ready() -> void:
	mouse_exited.connect(cancel_hold)
	visibility_changed.connect(cancel_hold)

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
			repeat = 0.36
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
	if pointer != -2:
		if game.state.done or headquarters:
			cancel_hold()
		else:
			repeat -= delta
			if repeat <= 0:
				repeat += 0.16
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
	if effects.size() >= 12:
		effects.pop_front()
	var position := last_point if kind == "work" else Vector2(500, 505)
	effects.append({"kind": kind, "amount": amount, "p": position, "age": 0.0})

func art_scale() -> float:
	return minf(size.x / 1000.0, size.y / 740.0)

func art_offset() -> Vector2:
	return (size - Vector2(1000, 740) * art_scale()) * 0.5

func iso(x: float, y: float) -> Vector2:
	return Vector2(487 + (x - y) * 42, 242 + (x + y) * 23)

func poly(points: Array, fill: Color, edge: Color = Color.TRANSPARENT, width: float = 2.0) -> void:
	var packed := PackedVector2Array()
	for pt: Array in points:
		packed.append(Vector2(float(pt[0]), float(pt[1])))
	draw_colored_polygon(packed, fill)
	if edge.a > 0:
		packed.append(packed[0])
		draw_polyline(packed, edge, width, true)

func line(a: Vector2, b: Vector2, colour: Color, width: float = 2.0) -> void:
	draw_line(a, b, colour, width, true)

func oval(p: Vector2, rx: float, ry: float, colour: Color) -> void:
	var points := PackedVector2Array()
	for n in range(18):
		var angle := TAU * n / 18.0
		points.append(p + Vector2(cos(angle) * rx, sin(angle) * ry))
	draw_colored_polygon(points, colour)

func caption(p: Vector2, message: String, font_size: int, colour: Color) -> void:
	draw_string(ThemeDB.fallback_font, p, message, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, colour)

func _draw() -> void:
	if game == null or art_scale() <= 0:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color("#dce9da"))
	draw_set_transform(art_offset(), 0, Vector2.ONE * art_scale())
	draw_backdrop()
	draw_island()
	if headquarters:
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

func tile(x: int, y: int, kind: String) -> void:
	var p := iso(x, y)
	var noise := posmod(x * 17 + y * 13 + x * y * 3, 23) / 100.0
	var colours := {"rubbish":"6f8e58", "earth":"a77850", "pit":"68483b", "graded":"ba8a60",
		"lawn":"78aa5e", "old":"9a8c78", "gravel":"c1ac88", "compacted":"a69681", "paving":"b87f69",
		"edged":"b78374", "trench":"644436", "pipe":"644436", "chambers":"644436", "restored":"83ae62"}
	var colour := Color(colours[kind]).lightened(noise * 0.78)
	if kind in ["trench", "pipe", "chambers"] and y not in [4, 6] and x != 6:
		colour = Color("#a37c53").lightened(noise)
	poly([[p.x,p.y],[p.x+42,p.y+23],[p.x,p.y+46],[p.x-42,p.y+23]], colour, colour.darkened(0.15), 1)
	var mid := p + Vector2(0, 23)
	match kind:
		"rubbish":
			if (x + y * 3) % 4 == 0:
				oval(mid, 16, 6, Color("#53734e"))
				poly([[mid.x-17,mid.y],[mid.x-11,mid.y-13],[mid.x+2,mid.y-17],[mid.x+13,mid.y-10],[mid.x+16,mid.y],[mid.x+1,mid.y+5]], Color("#50635b"), INK, 1.6)
				line(mid + Vector2(-10,-10), mid + Vector2(1,-13), Color("#8b9c85"), 2)
			elif (x + y) % 3 == 0:
				line(mid, mid + Vector2(7,-15), Color("#d5c377"), 3)
				line(mid, mid + Vector2(-7,-12), Color("#779960"), 3)
		"pit", "trench", "pipe", "chambers":
			if kind == "pit" or y in [4, 6] or x == 6:
				line(mid + Vector2(-30,-1), mid + Vector2(0,-18), Color("#b58762"), 3)
				line(mid + Vector2(0,-18), mid + Vector2(28,-2), Color("#94684e"), 3)
				line(mid + Vector2(-11,4), mid + Vector2(4,10), Color("#906454"), 2)
				if kind in ["pipe", "chambers"]:
					var axis := Vector2(36, 20) if y in [4, 6] else Vector2(-36, 20)
					line(mid - axis * 0.57, mid + axis * 0.57, Color("#693e30"), 14)
					line(mid - axis * 0.57 - Vector2(0,3), mid + axis * 0.57 - Vector2(0,3), Color("#e38147"), 11)
					line(mid - axis * 0.40 - Vector2(0,6), mid + axis * 0.4 - Vector2(0,6), Color("#ffae62"), 2)
					if kind == "chambers" and x == 6 and y in [4, 6]:
						oval(mid - Vector2(0,3), 23, 15, INK)
						oval(mid - Vector2(0,8), 21, 12, Color("#aaa691"))
						oval(mid - Vector2(0,8), 14, 7, STEEL)
		"paving", "edged", "old", "compacted":
			for i in range(1, 4):
				var start := p + Vector2(i * 10.5, i * 5.75)
				line(start, start + Vector2(-42,23), colour.darkened(0.22), 1.4)
				var cross := p + Vector2(-i * 10.5, i * 5.75)
				line(cross, cross + Vector2(42,23), colour.lightened(0.19), 1)
			if kind == "edged" and (x == 0 or x == 8 or y == 8):
				line(mid + Vector2(-24,0), mid + Vector2(0,14), Color("#eee0bb"), 4)
		"restored", "lawn":
			line(mid + Vector2(-13,3), mid + Vector2(-8,-3), Color("#a7c77c"), 2)
			line(mid + Vector2(5,9), mid + Vector2(10,1), Color("#628d5d"), 2)
			if (x * 3 + y) % 13 == 0:
				draw_circle(mid - Vector2(5,4), 3, Color("#ffdf88"), true, -1, true)
		_:
			for i in range(5):
				var o := Vector2((x * 7 + i * 13) % 35 - 17, (y * 11 + i * 7) % 19 - 9)
				oval(mid + o, 3 + i % 2, 1.5, colour.darkened(0.20 + i * 0.03))

func draw_scene() -> void:
	var stage: Array = game.stage_data()
	var fraction := float(game.state.work) / float(stage[3])
	var remaining := int(ceil((1.0 - fraction) * WORK_CELLS))
	var objects: Array = []
	for y in range(3, 9):
		for x in range(9):
			var sequence := (x + (y - 3) * 9) * 17 % WORK_CELLS
			tile(x, y, stage[1] if sequence < remaining else stage[2])
	for corner: Vector2 in [Vector2(0, 1), Vector2(1, 1), Vector2(2, 1), Vector2(3, 1), Vector2(0, 2), Vector2(0, 3), Vector2(0, 4)]:
		objects.append([iso(corner.x, corner.y), "fence", 0])
	objects.append([iso(4.8, 0.0), "house", 0])
	objects.append([iso(8.5, 1.5), "cabin", 1])
	objects.append([iso(1.1, 3.4), "tree", 0])
	objects.append([iso(9.3, 8.2), "pallet", 0])
	objects.append([iso(8.8, 3.0), "soil", 0])
	objects.append([iso(1.1, 7.9), "cone", 0])
	objects.append([iso(2.1, 8.5), "cone", 0])
	objects.append([iso(8.9, 6.4), "cone", 0])
	objects.append([iso(7.0, 8.8), "cone", 0])
	var motion := time if not game.state.reduced_motion else 0.0
	var workers := 0
	for role: String in game.production.CREW_POWER:
		var owned: int = game.level(role)
		for n in range(mini(owned, 8 - workers)):
			var p := crew_position(workers, motion)
			if role == "manager":
				p = iso(7.9, 2.4) + Vector2(sin(motion * 0.7) * 14, 0)
			if game.event_state.id == "tea":
				p = iso(7.1 + workers * 0.23, 2.8 + (workers % 2) * 0.6)
			objects.append([p, "crew", {"i":workers, "role":role}])
			workers += 1
	for n in range(mini(game.level("temp"), 8 - workers)):
		objects.append([crew_position(n + workers, motion), "crew", {"i":n + workers, "role":"crew"}])
	var work_p := iso(4.6 + 0.8 * sin(motion * 0.8), 6.2)
	objects.append([work_p, "crew", {"i":0, "role":"player"}])
	if game.level("barrow") > 0:
		objects.append([iso(1.1 + fposmod(motion * 0.45, 3.2), 7.4), "barrow", 0])
	if game.level("mini") > 0 or game.level("excavator") > 0:
		objects.append([iso(6.7, 4.4), "digger", game.level("excavator") > 0])
	if game.level("dumper") > 0:
		objects.append([iso(1.8 + 5.0 * (sin(motion * 0.8) + 1.0) / 2.0, 7.4), "dumper", 1])
	if game.level("compactor") > 0:
		objects.append([iso(6.0 + sin(motion * 1.5), 5.7), "compactor", 0])
	if game.level("handler") > 0:
		objects.append([iso(3.3, 3.4) + Vector2(cos(motion) * 24, 0), "dumper", 2])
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

func crew_position(index: int, motion: float) -> Vector2:
	var lane := int(index / 3.0)
	var slide := sin(motion * (0.57 + index * 0.06) + index * 2.1)
	return iso(1.8 + (index % 3) * 2.4 + slide, 4.4 + lane * 1.5 + 0.28 * cos(motion + index))

func draw_object(p: Vector2, kind: String, detail: Variant, motion: float) -> void:
	draw_set_transform(art_offset() + p * art_scale(), 0, Vector2.ONE * art_scale())
	match kind:
		"house": building(true, 0)
		"cabin": building(false, int(detail))
		"tree": tree(motion)
		"fence": fence()
		"cone": cone()
		"pallet": pallet()
		"soil": soil()
		"crew": worker(motion, detail)
		"barrow": barrow()
		"digger": digger(motion if game.event_state.id != "digger" else 0.0, bool(detail))
		"dumper": dumper(motion, int(detail))
		"compactor": compactor(motion)
	draw_set_transform(art_offset(), 0, Vector2.ONE * art_scale())

func building(house: bool, tier: int) -> void:
	var width := 115.0 if house else 55.0 + tier * 15.0
	var height := 100.0 if house else 42.0 + tier * 13.0
	var dusk: Color = Color("#9d5847") if house else [Color("#80644b"), Color("#526b69"), Color("#647978")][tier]
	var light := Color("#bc7258") if house else dusk.lightened(0.2)
	oval(Vector2(0, 5), width * 1.15, width * 0.50, Color("#5c786455"))
	poly([[-width, -width*0.47],[0,0],[0,-height],[-width,-height-width*0.47]], dusk, INK)
	poly([[0,0],[width,-width*0.47],[width,-height-width*0.47],[0,-height]], light, INK)
	for row in range(1, int(height / 11.0)):
		var h := float(row*11)
		line(Vector2(-width,-width*0.47-h), Vector2(0,-h), dusk.darkened(0.18), 1)
		line(Vector2(0,-h), Vector2(width,-width*0.47-h), light.lightened(0.2), 1)
		if house:
			for j in range(1, 6):
				var x := j * width / 6.0 + (row % 2) * 6.0
				line(Vector2(x, -x*0.47-h), Vector2(x,-x*0.47-h-9), light.lightened(0.17), 1)
	var roof := Color("#495a65") if house else Color("#3d5555")
	var peak := 42.0 if house else 11.0
	poly([[-width-5,-height-width*0.47], [0,-height-width*0.94-peak], [width+5,-height-width*0.47], [0,-height+3]], roof, INK, 3)
	if house:
		poly([[-width-5,-height-width*0.47],[0,-height+3],[width*0.53,-height-width*0.30-peak],[0,-height-width*0.94-peak]], roof.lightened(0.15), INK, 2)
		for j in range(1, 6):
			line(Vector2(-width + j*20,-height-width*0.47+j*9.4), Vector2(j*10,-height-width*0.94-peak+j*13.5), Color("#72808a"), 1.5)
		poly([[-38,-height-126],[-19,-height-119],[-19,-height-74],[-38,-height-81]], dusk, INK)
		poly([[-19,-height-119],[-8,-height-125],[-8,-height-80],[-19,-height-74]], light, INK)
		line(Vector2(-40,-height-127), Vector2(-18,-height-119), Color("#dac29f"), 5)
	window(Vector2(-width*0.68,-height*0.45-width*0.32), 29, 27, 1)
	window(Vector2(width*0.55,-height*0.45-width*0.26), 34, 29, -1)
	if house:
		window(Vector2(-width*0.66,-height*0.82-width*0.32), 30, 24, 1)
		window(Vector2(width*0.54,-height*0.83-width*0.26), 32, 24, -1)
	var door := Color("#394e50") if house else Color("#deb477")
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

func fence() -> void:
	for i in range(2):
		var x := i*41
		line(Vector2(x,i*22),Vector2(x,i*22-45),INK,5)
	poly([[0,-43],[41,-21],[41,19],[0,-3]],Color("#e3bd7488"),Color("#616b50"),2)
	for i in range(1,5):
		line(Vector2(i*8,i*4.4-40),Vector2(i*8,i*4.4-1),Color("#788272"),1)
	line(Vector2(0,-23), Vector2(41,-1), Color("#b7a473"), 3)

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
	var phase := motion * (8.0 if role == "player" else 6.0) + int(info.i) * 2.34
	var bob := sin(phase * 2.0) * 2.4
	var stride := sin(phase) * 7
	var vest := Color("#f5b84f") if role in ["player","manager"] else Color("#df8652") if role in ["driver","ganger"] else Color("#cfdb63")
	var skin := Color("#bf855f") if role in ["grounder","ganger"] else Color("#edb981")
	oval(Vector2(0,1),23,9,Color("#40493766"))
	line(Vector2(-7,-19),Vector2(-9+stride,-2),INK,8)
	line(Vector2(7,-19),Vector2(9-stride,0),INK,8)
	poly([[-13,-21+bob],[12,-21+bob],[11,-43+bob],[0,-48+bob],[-13,-41+bob]],vest,INK,2)
	line(Vector2(-9,-29+bob),Vector2(9,-29+bob),Color("#f8edce"),3)
	line(Vector2(-5,-42+bob),Vector2(-5,-24+bob),Color("#f8edce"),2)
	draw_circle(Vector2(0,-54+bob),14,INK,true,-1,true)
	draw_circle(Vector2(0,-55+bob),11,skin,true,-1,true)
	draw_circle(Vector2(4,-55+bob),1.8,INK,true,-1,true)
	draw_circle(Vector2(-3,-55+bob),1.6,INK,true,-1,true)
	if role == "crew":
		draw_arc(Vector2(1,-49+bob),2.3,0,TAU,12,INK,1.3,true)
	elif role in ["grounder","ganger"]:
		line(Vector2(-6,-59+bob),Vector2(-1,-57+bob),INK,1.7)
		line(Vector2(2,-57+bob),Vector2(8,-60+bob),INK,1.7)
		line(Vector2(-1,-49+bob),Vector2(5,-50+bob),INK,1.4)
	else:
		line(Vector2(-1,-49+bob),Vector2(5,-50+bob),INK,1.4)
	poly([[-15,-59+bob],[-11,-68+bob],[-1,-72+bob],[9,-68+bob],[13,-59+bob],[18,-57+bob],[-15,-57+bob]],Color("#fff1c4") if role == "manager" else GOLD,INK,2)
	if role in ["manager", "driver"] or game.event_state.id == "tea":
		line(Vector2(8,-36+bob),Vector2(15,-30+bob),skin,6)
		poly([[13,-35],[24,-35],[21,-25],[15,-25]],Color("#fff0d1"),INK,1.5)
	else:
		var angle := phase if role != "grounder" else phase * 0.8
		var hand := Vector2(13,-35+bob)
		var end := Vector2(30 + cos(angle)*12,-4 + sin(angle)*14)
		line(Vector2(8,-38+bob),hand,skin,6)
		line(hand - Vector2(5,10),end,Color("#71533e"),4)
		var tip := end + Vector2(8,8)
		poly([[end.x-4,end.y+2],[end.x+4,end.y-4],[tip.x+4,tip.y],[tip.x,tip.y+5],[tip.x-6,tip.y+2]],Color("#8daca8"),INK,1.5)

func barrow() -> void:
	oval(Vector2(0,3),30,10,Color("#39464366"))
	draw_circle(Vector2(17,-2),9,INK,true,-1,true)
	draw_circle(Vector2(17,-2),4,Color("#bdab82"),true,-1,true)
	line(Vector2(-37,-16),Vector2(18,-4),INK,4)
	poly([[-25,-22],[26,-18],[17,-7],[-14,-8]],Color("#739995"),INK,2)
	poly([[-25,-22],[-9,-32],[26,-18],[10,-12]],Color("#395e58"),INK,2)

func digger(motion: float, large: bool) -> void:
	var scale_up := 1.22 if large else 1.0
	oval(Vector2(12,4),62*scale_up,18,Color("#3c4a3e77"))
	poly([[-44,-13],[27,-11],[52,-2],[39,11],[-23,9],[-45,2]],INK)
	for i in range(7):
		line(Vector2(i*10-37,2),Vector2(i*10-28,6),Color("#698080"),3)
	poly([[-43,-20],[-23,-36],[27,-33],[43,-14],[23,-9],[-32,-10]],Color("#ce9140"),INK,2.5)
	poly([[-27,-34],[-27,-68],[-8,-81],[19,-69],[19,-34]],GOLD,INK,3)
	poly([[-20,-63],[-7,-73],[13,-65],[13,-42],[-20,-45]],Color("#80a9aa"),INK,2)
	line(Vector2(-16,-56),Vector2(-2,-66),Color("#bdd6cb"),3)
	line(Vector2(-40,-23),Vector2(-32,-24),Color("#f7e3a2"),4)
	var joint := Vector2(21,-38)
	var elbow := Vector2(55*scale_up + cos(motion*2.1)*15,-82 + sin(motion*2.1)*18)
	var bucket := Vector2(85*scale_up + cos(motion*2.1+0.5)*19,-21 + sin(motion*2.1+0.7)*19)
	for thickness in [13.0,8.0]:
		var colour := INK if thickness > 10 else GOLD
		line(joint,elbow,colour,thickness)
		line(elbow,bucket,colour,thickness)
	line(joint+Vector2(2,6),elbow+Vector2(5,13),STEEL,4)
	draw_circle(elbow,4,INK,true,-1,true)
	poly([[bucket.x-12,bucket.y-3],[bucket.x+12,bucket.y-1],[bucket.x+16,bucket.y+13],[bucket.x+3,bucket.y+17],[bucket.x-8,bucket.y+13]],STEEL,INK,2)
	for i in range(3):
		line(bucket+Vector2(-3+i*6,13),bucket+Vector2(i*6,18),INK,3)
	if motion > 0.0 and cos(motion*2.1+0.7) < -0.35:
		for i in range(4):
			var drift := fposmod(motion*3.0 + i*0.2,1.0)
			oval(bucket + Vector2(10 + i*4, 15 + drift*26),3.2,2,Color("#8a654d"))

func dumper(motion: float, model: int) -> void:
	oval(Vector2(0,4),45,15,Color("#3c4a3e66"))
	for x in [-26,26]:
		draw_circle(Vector2(x,-4),13,INK,true,-1,true)
		draw_circle(Vector2(x,-4),6,Color("#9a975e"),true,-1,true)
		line(Vector2(x,-4)+Vector2.from_angle(motion*6)*4,Vector2(x,-4)-Vector2.from_angle(motion*6)*4,INK,2)
	poly([[-35,-11],[35,-11],[42,-24],[16,-29],[-32,-26]],GOLD,INK,2)
	poly([[-28,-22],[-28,-51],[-8,-57],[9,-49],[9,-23]],Color("#eebb57"),INK,2)
	poly([[-23,-47],[-7,-52],[4,-47],[4,-29],[-23,-29]],CYAN,INK,1.5)
	if model == 1:
		poly([[12,-27],[35,-23],[46,-43],[11,-50]],Color("#d89443"),INK,2)
		poly([[12,-46],[21,-55],[35,-51],[46,-43],[26,-40]],Color("#916647"),INK,1.5)
	else:
		line(Vector2(-13,-28),Vector2(47,-53+sin(motion)*8),INK,12)
		line(Vector2(-13,-28),Vector2(47,-53+sin(motion)*8),GOLD,8)
		line(Vector2(47,-53+sin(motion)*8),Vector2(56,-24),STEEL,5)
		line(Vector2(56,-24),Vector2(73,-20),STEEL,5)

func compactor(motion: float) -> void:
	oval(Vector2(0,2),27,10,Color("#40544777"))
	poly([[-22,-1],[5,5],[23,-2],[0,-8]],STEEL,INK,2)
	var shake := sin(motion*40)*1.7
	poly([[-13,-5+shake],[14,-5+shake],[14,-21+shake],[-13,-21+shake]],GOLD,INK,2)
	line(Vector2(7,-15),Vector2(28,-46),INK,4)
	line(Vector2(24,-48),Vector2(36,-43),STEEL,4)

func draw_hq() -> void:
	for y in range(2,9):
		for x in range(1,8):
			tile(x,y,"graded" if x in [4,5] else "lawn")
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
			for i in range(8 if fx.kind == "work" else 16):
				var direction := Vector2.from_angle(i * 2.4)
				var drift := direction * (18 + i * 3) * age * 3
				drift.y += age * age * 36 - age * 45
				var colour: Color = Color("#b78c62") if fx.kind == "work" else [GOLD,CYAN,Color("#ef9469")][i % 3]
				colour.a = alpha
				oval(p + drift, 4 + (i % 3), 2.5, colour)
		if fx.amount > 0 or fx.kind != "work":
			var msg: String = "+" + game.economy.pounds(fx.amount,1) if fx.amount > 0 else ("CREW BOOST" if fx.kind == "event" else "UPGRADED")
			var q := p + Vector2(-35,-30-age*70)
			caption(q + Vector2(2,2),msg,26,Color(0.09,0.17,0.16,alpha))
			caption(q,msg,26,Color(1.0,0.92,0.63,alpha))
