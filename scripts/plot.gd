extends "res://scripts/site_art.gd"

# Keep the scenery draw list until work changes a section of the plot.
const MEADOW = preload("res://assets/meadow.webp")
const LANES = [preload("res://assets/lane0.png"), preload("res://assets/lane1.png"), preload("res://assets/lane2.png"), preload("res://assets/lane3.png"), preload("res://assets/lane4.png")]
const HOUSES = preload("res://assets/estate-houses.webp")
const SURFACE = preload("res://assets/ground.png")
const ROWS := ["rubbish","earth","pit","graded","lawn","old","gravel","compacted","paving","trench","pipe","chambers","restored","edged","kerb","flagstones"]

var house_index := -1
var closeup := false
var target := Vector2.ZERO
var site := -1
var before := ""
var after := ""
var completed := -1
var cells: Array[Vector2i] = []
var sections := {}
var extension_finished := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_behind_parent = true

func update_plot(game) -> void:
	var stages: Array = game.site_data().stages
	var current: bool = house_index < 0 or house_index == game.state.house
	var complete: bool = game.state.done or (house_index >= 0 and house_index < game.state.house)
	var stage: Array = game.stage_data() if current else stages[-1 if complete else 0]
	var fill := 1.0 if complete else (float(game.state.work) / float(stage[3]) if current else 0.0)
	extension_finished = stage[2] == "extension_done" and complete
	if after != stage[2] or site != game.state.site or before != stage[1]:
		site = game.state.site
		before = stage[1]
		after = stage[2]
		completed = -1
		cells.clear()
		sections.clear()
		# Snake across adjacent rows so the worker follows the leading edge.
		for y in range(3,9):
			for col in range(9):
				var x := col if y%2 else 8-col
				if after in ["trench","pipe","chambers"] and y not in [4,7]:
					continue
				if after == "chambers" and x not in [1,4,7]:
					continue
				if site >= 3 and after not in ["earth"] and (x not in range(1,8) or y not in range(4,8)):
					continue
				if after in ["set_out","footings","concrete_footings","blocks"] and x not in [1,7] and y not in [4,7]:
					continue
				var cell := Vector2i(x,y)
				sections[cell] = cells.size()
				cells.append(cell)
	var count := floori(fill * cells.size())
	if count == completed:
		return
	completed = count
	var work_cell := cells[mini(count,cells.size()-1)]
	target = iso(work_cell.x,work_cell.y)+Vector2(0,23)
	queue_redraw()

func _draw() -> void:
	if site < 0:
		return
	if house_index < 0:
		draw_texture(MEADOW,Vector2(0,-95))
		draw_texture(LANES[site],Vector2(0,-95))
	else:
		if closeup:
			draw_closeup_access()
		draw_house()
	for y in range(3,9):
		for x in range(9):
			var rank: int = sections.get(Vector2i(x,y),cells.size())
			var on_plot := x in range(1,8) and y in range(4,8)
			var adjacent := not on_plot or (x not in [1,7] and y not in [4,7])
			var perimeter_stage := after in ["set_out","footings","concrete_footings","blocks"]
			var surface := after if rank < completed or (site >= 3 and (not on_plot or (perimeter_stage and adjacent))) else before
			terrain(x,y,surface)
	if house_index >= 0 and extension_finished and not closeup:
		draw_finished_extension()

func draw_closeup_access() -> void:
	# A paved access track continues out through the bottom of the portrait view.
	var edge := Color("#675d50")
	var paving := Color("#d5c7ad")
	var start := Vector2(521,613)
	var gate := Vector2(678,705)
	var exit := Vector2(1020,895)
	line(start,gate,edge,60)
	line(gate,exit,edge,60)
	line(start,gate,paving,51)
	line(gate,exit,paving,51)
	for n in range(14):
		var p := start.lerp(exit,n/14.0)
		line(p+Vector2(-10,17),p+Vector2(11,-17),Color("#b4a68e"),2.5)

func draw_house() -> void:
	# Lead paths and garden boundaries are aligned with the terrain diamonds.
	var door := Vector2(500,388)
	oval(door+Vector2(25,0),233,51,Color("#233e275b"))
	for n in range(5):
		var p := door+Vector2(-22*n,12*n)
		diamond(p,31,17,Color("#ded3b9") if n%2 == 0 else Color("#c3ad8e"))
	# The planted side boundary also gives each garden a readable silhouette.
	for n in range(12):
		var p := Vector2(225+31*n,213-17*n)
		oval(p+Vector2(8,6),25,13,Color("#1c402f69"))
		oval(p,21,16,Color("#49763d"))
		oval(p+Vector2(-4,-5),15,8,Color("#84a95a"))
		if n%3 == house_index%3:
			oval(p+Vector2(-4,-9),6,5,Color("#f6af85"))
	# Garden gates, posts and planters pick up the same sun as the trees.
	var entry := Vector2(711,481) if house_index%2 == 0 else Vector2(284,473)
	for n in range(6):
		var p := entry + Vector2(17*n,(-1 if house_index%2 == 0 else 1)*n*9)
		oval(p+Vector2(5,6),9,4,Color("#263a2c60"))
		line(p,p+Vector2(0,-27),Color("#66442c"),7)
		line(p+Vector2(-1,-3),p+Vector2(-1,-24),Color("#cd9b5e"),3)
		if n < 5:
			var q := p+Vector2(17,-9 if house_index%2 == 0 else 9)
			for height in [8,20]:
				line(p-Vector2(0,height),q-Vector2(0,height),Color("#bd8c59"),4)
	for n in range(4):
		var p := door+Vector2(108+n*23,15+n*13)
		oval(p+Vector2(6,0),17,8,Color("#27422953"))
		oval(p,14,9,Color("#a65b39"))
		oval(p-Vector2(0,5),12,8,Color("#436e43"))
		oval(p-Vector2(4,10),7,6,Color("#f2ac9f") if house_index%2 == 0 else Color("#dedba3"))
	var variant := (house_index + site) % 6
	draw_texture_rect_region(HOUSES,Rect2(260,-44,480,461),Rect2(variant%3*500,variant/3*480,500,480))
func draw_finished_extension() -> void:
	# Previously signed-off extension lots keep their completed roof.
	var p := iso(4,5.3)
	poly([[p.x-145,p.y],[p.x+2,p.y+70],[p.x+2,p.y-4],[p.x-145,p.y-74]],Color("#ad6547"),INK,4)
	poly([[p.x+2,p.y+70],[p.x+140,p.y-2],[p.x+140,p.y-76],[p.x+2,p.y-4]],Color("#d7996f"),INK,4)
	poly([[p.x-158,p.y-72],[p.x-24,p.y-150],[p.x+155,p.y-77],[p.x+9,p.y+1]],Color("#515565"),INK,5)
	for n in range(1,8):
		var a := Vector2(p.x-158,p.y-72).lerp(Vector2(p.x-24,p.y-150),n/8.0)
		line(a,a+Vector2(167,73),Color("#83818a"),3)

func terrain(x: int, y: int, kind: String) -> void:
	if kind in PATIO or kind in EXTENSION:
		draw_extension_tile(x, y, kind)
		return
	var p := iso(x,y) + Vector2(0,23)
	var index := x + y * 9
	var variation := (x * 19 + y * 47 + x*y*11) % 31
	var drain := y == 4 or y == 7
	var channel := kind in ["trench","pipe","chambers"] and drain
	if kind in ["trench","pipe","chambers"] and not drain:
		kind = "lawn"
	if kind == "edged":
		kind = "kerb" if x in [0,8] or y in [3,8] else "edged"
	var uv := Rect2((index * 7 + y) % 9 * 88, ROWS.find(kind) * 50, 88,50)
	draw_texture_rect_region(SURFACE,Rect2(p-Vector2(44,25),Vector2(88,50)),uv)
	if channel or (kind == "pit" and (x == 0 or y == 3)):
		for side in [-1,1]:
			if not channel and ((side == 1 and y != 3) or (side == -1 and x != 0)):
				continue
			poly([[p.x,p.y-23],[p.x+42*side,p.y],[p.x+35*side,p.y+7],[p.x,p.y-13]],Color("#492d2c"))
			line(p-Vector2(0,22),p+Vector2(42*side,1),Color("#c98648"),3)
	if channel and kind != "trench":
		var a := p - Vector2(22,11)
		var b := p + Vector2(22,13)
		line(a,b,Color("#713426"),20)
		line(a,b,Color("#ff7025"),16)
		line(a-Vector2(0,4),b-Vector2(0,4),Color("#ffc25b"),4)
		line(p+Vector2(-4,8),p+Vector2(5,-8),Color("#ac4720"),5)
		if kind == "chambers" and x in [1,4,7]:
			for h in [1,5,9,13]:
				oval(p-Vector2(0,h),24,13,INK if h==1 else Color("#8e9296"))
			oval(p-Vector2(0,14),24,13,Color("#dfd9c7"))
			oval(p-Vector2(0,14),16,8,Color("#393841"))
	if kind == "restored" and drain and x in [1,4,7]:
		oval(p,18,10,INK)
		oval(p-Vector2(0,2),16,8,STEEL)
		for n in range(-1,2):
			line(p+Vector2(-8,n*3-2),p+Vector2(8,n*3-2),Color("#93a0a4"),1.5)
	if kind == "rubbish":
		if variation % 5 == 0:
			oval(p,23,9,Color("#46543e"))
			for i in [0,1]:
				var q := p + Vector2(i*15-7,i*5)
				oval(q-Vector2(0,12),13,15,INK)
				oval(q-Vector2(2,15),10,11,Color("#485567"))
				line(q-Vector2(6,13),q-Vector2(3,21),Color("#929599"),3)
				line(q-Vector2(0,25),q-Vector2(3,31),INK,7)
		elif variation in [1,7,9,14,26]:
			oval(p,21,11,INK)
			oval(p-Vector2(0,6),21,11,STEEL)
			oval(p-Vector2(0,6),12,6,INK)
			line(p+Vector2(-20,-11),p+Vector2(16,6),Color("#e7bc78"),5)
		else:
			for i in range(2 + variation%4):
				var q := p + Vector2(i*4-variation%13,variation%7-3)
				var tip := q+Vector2(i*10-15,-15-(index*i)%14)
				line(q,tip,Color("#386436"),6)
				line(q,tip+Vector2(2,1),Color("#b6d94b"),3)
				if i==2 and index%2:
					oval(tip,4,4,GOLD)


const PATIO := {
	"turf_cut":"earth", "formation":"pit", "patio_edge":"pit",
	"patio_type1":"gravel", "patio_rolled":"compacted", "slabs":"flagstones", "patio_done":"flagstones",
}
const EXTENSION := {
	"set_out":"earth", "footings":"earth", "concrete_footings":"earth", "blocks":"earth",
	"extension_pipe":"earth", "extension_fill":"graded", "floor_slab":"compacted", "extension_done":"compacted",
}

func draw_extension_tile(x: int, y: int, kind: String) -> void:
	var patio := kind in PATIO
	var inside := x in range(1,8) and y in range(4,8)
	var edge := inside and (x in [1,7] or y in [4,7])
	var p := iso(x,y) + Vector2(0,23)
	if patio:
		terrain(x,y,PATIO[kind] if inside else "lawn")
		if edge and kind in ["patio_edge","patio_type1","patio_rolled","slabs","patio_done"]:
			var along := Vector2(38,21) if y in [4,7] else Vector2(-38,21)
			line(p-along*0.5,p+along*0.5,INK,10)
			line(p-along*0.5,p+along*0.5,Color("#d8c5a9"),6)
		if inside and kind == "patio_done":
			line(p-Vector2(21,11),p+Vector2(21,11),Color("#faf1ca"),2)
			if x in [2,6] and y == 6:
				oval(p,15,6,Color("#a05038"))
				oval(p-Vector2(0,9),14,8,GRASS)
				for offset in [-8,0,8]:
					oval(p+Vector2(offset,-15),5,5,Color("#f9a06d"))
		return
	terrain(x,y,EXTENSION[kind] if inside else "lawn")
	if kind == "set_out" and edge:
		var along := Vector2(42,23) if y in [4,7] else Vector2(-42,23)
		line(p-along*0.5,p+along*0.5,Color("#fff2b0"),3)
		line(p,p-Vector2(0,17),Color("#df9655"),4)
	elif edge and kind in ["footings","concrete_footings","blocks","extension_pipe"]:
		terrain(x,y,"pit")
		if kind == "concrete_footings":
			diamond(p,36,18,Color("#a8aaa3"))
		elif kind in ["blocks","extension_pipe"]:
			var along := Vector2(42,23) if y in [4,7] else Vector2(-42,23)
			line(p-along*0.48,p+along*0.48,INK,17)
			line(p-along*0.48-Vector2(0,5),p+along*0.48-Vector2(0,5),Color("#b4b1a7"),10)
			line(p-Vector2(0,8),p+Vector2(0,2),Color("#666d70"),2)
	if kind == "extension_pipe" and y == 6 and inside:
		line(p-Vector2(22,12),p+Vector2(22,12),Color("#713426"),16)
		line(p-Vector2(22,14),p+Vector2(22,10),Color("#ff8736"),10)
	if inside and kind in ["floor_slab","extension_done"]:
		diamond(p,42,23,Color("#c9c6b5") if (x+y)%2==0 else Color("#bfbdad"))

func diamond(p: Vector2, w: float, h: float, colour: Color) -> void:
	poly([[p.x-w,p.y],[p.x,p.y-h],[p.x+w,p.y],[p.x,p.y+h]],colour)
