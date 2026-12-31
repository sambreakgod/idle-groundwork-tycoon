extends "res://scripts/site_art.gd"

const SIZE := Vector2(1000, 1460)
const LOT_SCALE := 0.46
const LOTS := [
	Vector2(223, 250), Vector2(759, 368),
	Vector2(218, 665), Vector2(762, 785),
	Vector2(235, 1080), Vector2(767, 1200)
]

const PARK_LOTS := [
	Vector2(255,325),Vector2(750,402),
	Vector2(244,699),Vector2(746,776),
	Vector2(243,1078),Vector2(738,1155)
]
var commercial := false
var parking_zones: Array = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_behind_parent = true

func _draw() -> void:
	if commercial:
		draw_car_park()
		return
	var route := PackedVector2Array()
	for n in range(79):
		var y := n * 24.0 - 200.0
		route.append(Vector2(497 + 26*sin(y*0.0037), y))
	draw_polyline(route, Color("#263d354f"), 161, true)
	draw_polyline(route, Color("#c4b59b"), 144, true)
	draw_polyline(route, Color("#e6d9be"), 133, true)
	for n in range(1, route.size()-1):
		var p := route[n]
		for side in [-1,1]:
			line(p+Vector2(side*54,0),p+Vector2(side*69,-3),Color("#9e927d"),1.7)
	draw_polyline(route, Color("#a29c90"), 105, true)
	draw_polyline(route, Color("#46535b"), 95, true)
	for n in range(1, route.size()-1):
		var p := route[n]
		if n%3 == 0:
			line(p,p+Vector2(0,24),Color("#eae4c9"),2.5)
		for side in [-1,1]:
			var grit := p + Vector2(side * (13+n*37%30),7)
			line(grit,grit+Vector2(2,6),Color("#7a8186"),1.5)
	for index in range(LOTS.size()):
		var p: Vector2 = LOTS[index]
		var side := -1 if index%2 == 0 else 1
		var lane := Vector2(497 + 26*sin((p.y+91)*0.0037) + side*56,p.y+91)
		var end := p+Vector2(-side*90,58)
		line(lane,end,Color("#52624870"),39)
		line(lane,end,Color("#c1ad94"),30)
		line(lane+Vector2(0,-8),end+Vector2(0,-8),Color("#e5d8bc"),3)
		for n in range(4):
			var joint := lane.lerp(end,(n+1)/5.0)
			line(joint+Vector2(0,-10),joint+Vector2(0,11),Color("#8d7a64"),1.5)
		var lamp := lane+Vector2(side*7,-40)
		oval(lamp+Vector2(14,2),22,7,Color("#1b3d3052"))
		line(lamp,lamp+Vector2(0,-57),Color("#233c44"),6)
		line(lamp+Vector2(1,-6),lamp+Vector2(1,-56),Color("#a3aba0"),1.6)
		line(lamp+Vector2(0,-57),lamp+Vector2(-side*13,-64),Color("#233c44"),6)
		oval(lamp+Vector2(-side*14,-63),7,4,Color("#ffdb83"))
		if index%2 == 0:
			var drain := lane + Vector2(18,-34)
			draw_rect(Rect2(drain,Vector2(10,19)),Color("#263940"))
			for n in range(4):
				line(drain+Vector2(2,3+n*4),drain+Vector2(8,3+n*4),Color("#6e7b7b"),1.1)
	parked_car(Vector2(538,480), Color("#b3573f"))
	parked_car(Vector2(461,1097),Color("#286985"))

func draw_car_park() -> void:
	# Six work zones branch off a shared haul road inside a secured compound.
	poly([[21,171],[973,126],[989,1353],[45,1409]],Color("#8c8a704d"),Color("#5a6656"),4)
	poly([[60,174],[948,142],[952,1336],[63,1387]],Color("#a19c7867"))
	var route := PackedVector2Array([Vector2(502,174),Vector2(508,480),
		Vector2(488,829),Vector2(503,1193),Vector2(529,1670)])
	draw_polyline(route,Color("#706a56"),137,true)
	draw_polyline(route,Color("#b9ac8e"),125,true)
	draw_polyline(route,Color("#555c59"),100,true)
	for index in range(30):
		var p := Vector2(489+sin(index*0.65)*12,198+index*48)
		line(p,p+Vector2(7,15),Color("#c4bb914e"),3)
	for index in range(PARK_LOTS.size()):
		var centre: Vector2 = PARK_LOTS[index]
		var side := -1 if index%2 == 0 else 1
		var apron := parking_apron(index,side)
		var junction := Vector2(501+side*36,apron.y+22)
		line(junction,apron,Color("#b9ac8e"),51)
		line(junction,apron,Color("#555c59"),40)
		line(junction+Vector2(0,-15),apron+Vector2(0,-15),Color("#bcbcb0"),2)
		var light := Vector2(500+side*77,centre.y-28)
		oval(light+Vector2(14,5),23,8,Color("#172b325c"))
		line(light,light-Vector2(0,68),Color("#243b43"),6)
		line(light-Vector2(0,68),light-Vector2(side*14,71),Color("#243b43"),6)
		oval(light-Vector2(side*15,72),7,4,Color("#ffdf8b"))
	for side in [39,966]:
		for index in range(22):
			var p := Vector2(side,198+index*53)
			line(p,p-Vector2(0,42),Color("#6e7163"),7)
			if index < 21:
				for bar in [12,31]:
					line(p-Vector2(0,bar),p+Vector2(0,53-bar),Color("#a4aaa0"),2.5)
	# A low industrial unit anchors the site. Keep its apron clear of the bays.
	poly([[94,114],[245,157],[245,69],[94,26]],Color("#778b87"),INK,4)
	poly([[245,157],[395,103],[395,17],[245,69]],Color("#526a73"),INK,4)
	poly([[94,26],[237,-23],[395,17],[245,69]],Color("#a4b6ad"),INK,4)
	for row in range(1,6):
		line(Vector2(98,30+row*12),Vector2(241,71+row*12),Color("#9baa9d"),3)
	poly([[261,144],[333,119],[333,65],[261,90]],Color("#364b51"),INK,3)
	for row in range(1,5):
		line(Vector2(266,89+row*9),Vector2(327,68+row*9),Color("#849a9b"),2)
	caption(Vector2(586,136),"MILL LANE",39,Color("#f4ebcf"))
	for x in [393,430,575,612]:
		var p := Vector2(x,1340)
		line(p,p-Vector2(0,35),Color("#4c5250"),13)
		line(p-Vector2(0,22),p-Vector2(0,33),GOLD,12)

func parking_apron(index: int, side: int) -> Vector2:
	var layout: Array = parking_zones[index].layout
	var approach := Vector2(500,510)
	var furthest := -INF
	for row in range(layout.size()):
		var pattern: String = layout[row]
		for x in range(pattern.length()):
			if pattern[x] == ".":
				continue
			var p := iso(x,row+3)+Vector2(0,23)
			if -side*p.x > furthest:
				furthest = -side*p.x
				approach = p
	return PARK_LOTS[index] + (approach-Vector2(500,410))*LOT_SCALE

func parked_car(p: Vector2, body: Color) -> void:
	oval(p+Vector2(9,4),19,45,Color("#23303872"))
	var outline := PackedVector2Array([
		p+Vector2(-11,-37),p+Vector2(9,-37),p+Vector2(17,-24),
		p+Vector2(17,29),p+Vector2(11,38),p+Vector2(-13,38),p+Vector2(-18,25),p+Vector2(-18,-27)
	])
	draw_colored_polygon(outline,body)
	outline.append(outline[0])
	draw_polyline(outline,Color("#293642"),3,true)
	line(p+Vector2(-12,-28),p+Vector2(-12,29),body.lightened(0.3),2)
	poly([[p.x-13,p.y-15],[p.x-9,p.y-24],[p.x+11,p.y-23],[p.x+14,p.y-12]],Color("#aad6d9"),INK,1.6)
	poly([[p.x-12,p.y+13],[p.x+13,p.y+14],[p.x+11,p.y+25],[p.x-9,p.y+24]],Color("#334f63"),INK,1.6)
	line(p+Vector2(-10,-14),p+Vector2(6,-18),Color("#e3f7ef"),2)
	for side in [-1,1]:
		oval(p+Vector2(side*10,-33),4,3,Color("#f6e6ab"))
		oval(p+Vector2(side*11,32),3,3,Color("#e9aaa0"))
	line(p+Vector2(-5,35),p+Vector2(5,35),Color("#eec34a"),3)
