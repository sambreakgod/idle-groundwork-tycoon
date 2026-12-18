extends "res://scripts/site_art.gd"

# Keep the scenery draw list until work changes a section of the plot.
const MEADOW = preload("res://assets/meadow.webp")
const LANES = [preload("res://assets/lane0.png"), preload("res://assets/lane1.png"), preload("res://assets/lane2.png"), preload("res://assets/lane3.png"), preload("res://assets/lane4.png")]
const SURFACE = preload("res://assets/ground.png")
const ROWS := ["rubbish","earth","pit","graded","lawn","old","gravel","compacted","paving","trench","pipe","chambers","restored","edged","kerb","flagstones"]

var target := Vector2.ZERO
var site := -1
var before := ""
var after := ""
var completed := -1
var cells: Array[Vector2i] = []
var sections := {}

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_behind_parent = true

func update_plot(game) -> void:
	var stage: Array = game.stage_data()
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
	var count := floori(float(game.state.work) / float(stage[3]) * cells.size())
	if count == completed:
		return
	completed = count
	var current := cells[mini(count,cells.size()-1)]
	target = iso(current.x,current.y)+Vector2(0,23)
	queue_redraw()

func _draw() -> void:
	if site < 0:
		return
	draw_texture(MEADOW,Vector2(0,-95))
	draw_texture(LANES[site],Vector2(0,-95))
	for y in range(3,9):
		for x in range(9):
			var rank: int = sections.get(Vector2i(x,y),cells.size())
			var on_plot := x in range(1,8) and y in range(4,8)
			var adjacent := not on_plot or (x not in [1,7] and y not in [4,7])
			var perimeter_stage := after in ["set_out","footings","concrete_footings","blocks"]
			var surface := after if rank < completed or (site >= 3 and (not on_plot or (perimeter_stage and adjacent))) else before
			terrain(x,y,surface)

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
