extends "res://scripts/site_art.gd"

const SIZE := Vector2(1000, 1460)
const LOT_SCALE := 0.46
const LOTS := [
	Vector2(223, 250), Vector2(759, 368),
	Vector2(218, 665), Vector2(762, 785),
	Vector2(235, 1080), Vector2(767, 1200)
]

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_behind_parent = true

func _draw() -> void:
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
