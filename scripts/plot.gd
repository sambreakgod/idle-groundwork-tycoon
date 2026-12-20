extends "res://scripts/site_art.gd"

# Keep the scenery draw list until work changes a section of the plot.
const MEADOW = preload("res://assets/meadow.webp")
const LANES = [preload("res://assets/lane0.png"), preload("res://assets/lane1.png"), preload("res://assets/lane2.png"), preload("res://assets/lane3.png"), preload("res://assets/lane4.png")]
const HOUSES = preload("res://assets/estate-houses.webp")
const SURFACE = preload("res://assets/ground.png")
const ROWS := ["rubbish","earth","pit","graded","lawn","old","gravel","compacted","paving","trench","pipe","chambers","restored","edged","kerb","flagstones"]

# Inclusive x bounds for the six rows of each Rowan Close work area.
const DRIVEWAY_ROWS := {
	"short_drive": [[3,5],[2,6],[2,6],[2,6],[2,6],[3,5]],
	"long_drive": [[0,7],[0,8],[0,8],[0,8],[6,8],[6,8]],
	"steep_drive": [[3,7],[3,7],[2,7],[2,7],[2,7],[2,7]],
	"curved_drive": [[0,3],[0,4],[1,5],[2,6],[4,7],[5,8]],
	"double_drive": [[0,7],[0,8],[0,8],[0,8],[1,8],[1,8]],
	"turning_court": [[2,7],[1,8],[0,8],[0,8],[0,8],[0,7]],
}

var house_index := -1
var property_look := ""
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
	var house: int = game.state.house if house_index < 0 else house_index
	var look: String = game.catalog.property_at(game.state.site,house).get("look","")
	var stages: Array = game.catalog.stages_at(game.state.site,house)
	var current: bool = house_index < 0 or house_index == game.state.house
	var complete: bool = game.state.done or (house_index >= 0 and house_index < game.state.house)
	var stage: Array = game.stage_data() if current else stages[-1 if complete else 0]
	var fill := 1.0 if complete else (float(game.state.work) / float(stage[3]) if current else 0.0)
	extension_finished = stage[2] == "extension_done" and complete
	if after != stage[2] or site != game.state.site or before != stage[1] or property_look != look:
		property_look = look
		site = game.state.site
		before = stage[1]
		after = stage[2]
		completed = -1
		cells.clear()
		sections.clear()
		# Snake across adjacent rows so the worker follows the leading edge.
		var rows: Array = DRIVEWAY_ROWS.get(property_look,[])
		for y in range(3,9):
			for col in range(9):
				var x := col if y%2 else 8-col
				if not rows.is_empty() and (x < rows[y-3][0] or x > rows[y-3][1]):
					continue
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
			if site == 1 and rank == cells.size():
				continue
			var on_plot := x in range(1,8) and y in range(4,8)
			var adjacent := not on_plot or (x not in [1,7] and y not in [4,7])
			var perimeter_stage := after in ["set_out","footings","concrete_footings","blocks"]
			var surface := after if rank < completed or (site >= 3 and (not on_plot or (perimeter_stage and adjacent))) else before
			terrain(x,y,surface)
	if house_index >= 0:
		if site == 1:
			draw_driveway_details()
		else:
			draw_property_details()
	if house_index >= 0 and extension_finished and not closeup:
		draw_finished_extension()

func draw_driveway_details() -> void:
	# The work area has a recognisable boundary before and after paving.
	var rows: Array = DRIVEWAY_ROWS[property_look]
	for row in range(rows.size()):
		for side in [0,1]:
			var p := iso(rows[row][side],row+3)+Vector2(0,23)
			p += Vector2(-28 if side == 0 else 28,-15 if side == 0 else 14)
			var colour := Color("#e1c9aa") if after == "edged" and completed == cells.size() else Color("#b88b5c")
			line(p-Vector2(10,4),p+Vector2(11,7),Color("#554c42"),8)
			line(p-Vector2(10,5),p+Vector2(11,6),colour,4)
	match property_look:
		"short_drive":
			draw_flower_pot(Vector2(678,456),Color("#f2d788"))
			draw_flower_pot(Vector2(708,473),Color("#f2d788"))
		"long_drive":
			for n in range(4):
				drive_stake(Vector2(648+n*29,421+n*16),Color("#efbc53"))
		"steep_drive":
			for n in range(5):
				var p := Vector2(711+n*22,414+n*12)
				poly([[p.x-15,p.y],[p.x+10,p.y-12],[p.x+24,p.y-4],[p.x,p.y+8]],Color("#a6a19b"),INK,2)
				line(p+Vector2(1,7),p+Vector2(1,19),Color("#665e56"),3)
		"curved_drive":
			for n in range(4):
				draw_flower_pot(Vector2(653+n*34,446+n*13),Color("#f492a0"))
		"double_drive":
			for n in range(4):
				drive_stake(Vector2(625+n*54,388+n*29),Color("#d7ae70"))
		"turning_court":
			for n in range(5):
				draw_flower_pot(Vector2(704+n*27,414+n*15),Color("#e7cf7a"))

func drive_stake(p: Vector2, colour: Color) -> void:
	oval(p+Vector2(6,4),12,5,Color("#24393276"))
	line(p,p-Vector2(0,33),Color("#67503c"),8)
	line(p-Vector2(1,24),p-Vector2(1,32),colour,7)

func draw_property_details() -> void:
	match property_look:
		"starter":
			for i in range(3):
				draw_flower_pot(Vector2(679+i*28,405+i*15),Color("#f2d788"))
		"gate":
			var gate := Vector2(254,472)
			poly([[gate.x,gate.y],[gate.x+48,gate.y+25],[gate.x+48,gate.y-27],[gate.x,gate.y-52]],Color("#387b73"),INK,4)
			for i in range(6):
				var p := gate+Vector2(i*9,i*4.7)
				line(p,p-Vector2(0,49),Color("#78b29b"),2)
			line(gate-Vector2(2,5),gate+Vector2(50,-20),Color("#286357"),5)
			oval(gate+Vector2(36,-9),4,4,GOLD)
		"rubble":
			if before == "rubbish":
				var left := ceili(7.0*(1.0-float(completed)/cells.size()))
				for i in range(left):
					var p := Vector2(791+i%3*30,412+i/3*18+i%3*13)
					oval(p,20,9,Color("#33403755"))
					poly([[p.x-15,p.y-5],[p.x+3,p.y-18],[p.x+20,p.y-9],[p.x+18,p.y+5],[p.x-6,p.y+9]],Color("#a87a61"),INK,2)
					line(p-Vector2(14,6),p+Vector2(3,-16),Color("#e6ba9e"),3)
		"wet":
			if before in ["rubbish","earth"]:
				for i in range(3):
					var p := Vector2(675+i*47,480+i*16)
					oval(p,29-i*4,12,Color("#465b5c"))
					oval(p-Vector2(3,4),24-i*4,8,Color("#739c9e"))
					line(p-Vector2(10,5),p+Vector2(8,-3),Color("#bbd9d0"),2)
		"wide":
			for i in range(5):
				var p := Vector2(693+i*25,430+i*13)
				line(p,p-Vector2(0,39),Color("#7e6146"),5)
				poly([[p.x,p.y-37],[p.x+19,p.y-32],[p.x,p.y-24]],Color("#eab553"),INK,2)
		"show":
			for i in range(6):
				draw_flower_pot(Vector2(665+i*24,418+i*13),Color("#ee93ad") if i%2 == 0 else Color("#f9d066"))

func draw_flower_pot(p: Vector2, flower: Color) -> void:
	oval(p+Vector2(6,3),15,7,Color("#293e3b70"))
	poly([[p.x-11,p.y-12],[p.x+11,p.y-12],[p.x+7,p.y+3],[p.x-7,p.y+3]],Color("#a96046"),INK,2)
	oval(p-Vector2(0,14),10,5,Color("#527f4b"))
	oval(p-Vector2(3,21),6,5,flower)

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
	for bay in range(7):
		draw_set_transform(iso(bay+1,5.8))
		extension_bay(bay)
	draw_set_transform(Vector2.ZERO)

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
		if site == 1:
			# Keep the new block paving warm and use separate kerbs for the finished border.
			kind = "paving"
		else:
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
