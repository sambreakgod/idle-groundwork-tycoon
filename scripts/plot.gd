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
var visual_house := -1
var patio_levels := {}
var patio_colour := Color.WHITE
const TILE_DIRECTIONS := [Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT]
const TILE_CORNERS := [Vector2(0,-23),Vector2(42,0),Vector2(0,23),Vector2(-42,0)]
var drainage_links := {}
var chamber_cells: Array[Vector2i] = []
var closeup := false
var target := Vector2.ZERO
var site := -1
var before := ""
var after := ""
var completed := -1
var cells: Array[Vector2i] = []
var sections := {}
var park_layout := {}
var parking_marking := ""
var extension_layout := {}
var extension_wall := Color.WHITE
var extension_roof := Color.WHITE
var extension_height := 90.0
var extension_style := ""
var wall_cells := 0
var roof_cells := 0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_behind_parent = true

func update_plot(game) -> void:
	var house: int = game.state.house if house_index < 0 else house_index
	var property: Dictionary = game.catalog.property_at(game.state.site,house)
	var look: String = property.get("look","")
	var stages: Array = game.catalog.stages_at(game.state.site,house)
	var current: bool = house_index < 0 or house_index == game.state.house
	var complete: bool = game.state.done or (house_index >= 0 and house_index < game.state.house)
	var stage: Array = game.stage_data() if current else stages[-1 if complete else 0]
	var fill := 1.0 if complete else (float(game.state.work) / float(stage[3]) if current else 0.0)
	if after != stage[2] or site != game.state.site or before != stage[1] or visual_house != house:
		visual_house = house
		property_look = look
		site = game.state.site
		before = stage[1]
		after = stage[2]
		completed = -1
		cells.clear()
		sections.clear()
		var layout := read_layout(property.get("layout",[]))
		patio_levels = layout if site == 3 else {}
		extension_layout = layout if site == 4 else {}
		park_layout = layout if game.catalog.work_unit(site) == "zone" else {}
		parking_marking = property.get("marking","")
		extension_wall = Color(property.get("wall","#bd794e"))
		extension_roof = Color(property.get("roof","#485c73"))
		extension_height = float(property.get("height",90))
		extension_style = property.get("style","")
		patio_colour = Color(property.get("colour","#e4b484"))
		drainage_links = property.get("links",{})
		chamber_cells.assign(property.get("chamber_cells",[]))
		if not drainage_links.is_empty():
			# Preserve the order in which the runs were laid out in the brief.
			cells.assign(chamber_cells if after == "chambers" else drainage_links.keys())
		elif not patio_levels.is_empty():
			for cell: Vector2i in patio_levels:
				if after != "patio_edge" or patio_has_edging(cell):
					cells.append(cell)
		elif not park_layout.is_empty():
			cells.assign(park_layout.keys())
		elif not extension_layout.is_empty():
			for cell: Vector2i in extension_layout:
				if after not in FOUNDATION_STAGES or not outside_edges(cell).is_empty():
					cells.append(cell)
		else:
			add_surface_cells()
		for index in range(cells.size()):
			sections[cells[index]] = index
	var count := floori(fill * cells.size())
	var next_walls := 0
	var next_roof := 0
	if after == "extension_done":
		next_walls = floori(minf(fill*2.0,1.0)*cells.size())
		next_roof = floori(maxf(fill*2.0-1.0,0.0)*cells.size())
	if count == completed and next_walls == wall_cells and next_roof == roof_cells:
		return
	completed = count
	wall_cells = next_walls
	roof_cells = next_roof
	var work_cell := cells[mini(count,cells.size()-1)]
	var elevation: int = 0 if after in ["turf_cut","formation"] else patio_levels.get(work_cell,0)
	target = iso(work_cell.x,work_cell.y)+Vector2(0,23-elevation)
	queue_redraw()

func read_layout(rows: Array) -> Dictionary:
	var layout := {}
	for row in range(rows.size()):
		var pattern: String = rows[row]
		for column in range(pattern.length()):
			var x := column if row%2 == 0 else pattern.length()-1-column
			if pattern[x] != ".":
				layout[Vector2i(x,row+3)] = 22 if pattern[x] == "U" else 0
	return layout

func patio_has_edging(cell: Vector2i) -> bool:
	for direction: Vector2i in TILE_DIRECTIONS:
		if patio_levels.get(cell+direction,-1) < patio_levels[cell]:
			return true
	return false

func draw_patio() -> void:
	var footprint := patio_levels.keys()
	footprint.sort_custom(func(a: Vector2i,b: Vector2i) -> bool: return a.x+a.y < b.x+b.y)
	for cell: Vector2i in footprint:
		var surface := surface_at(cell)
		if surface == "lawn":
			continue
		var edged := surface not in ["turf_cut","formation"]
		var elevation: float = patio_levels[cell] if edged else 0.0
		var centre := iso(cell.x,cell.y)+Vector2(0,23-elevation)
		if elevation > 0.0:
			draw_patio_riser(cell,centre,elevation)
		if surface in ["slabs","patio_done"]:
			draw_patio_slab(cell,centre,surface == "patio_done")
		else:
			draw_set_transform(Vector2(0,-elevation))
			terrain(cell.x,cell.y,PATIO_BASE[surface])
			draw_set_transform(Vector2.ZERO)
			if surface in ["patio_type1","patio_rolled"]:
				draw_patio_aggregate(cell,centre,surface == "patio_rolled")
		if edged:
			for index in range(TILE_DIRECTIONS.size()):
				var height: int = patio_levels.get(cell+TILE_DIRECTIONS[index],-1)
				if height < int(elevation):
					var a: Vector2 = centre+TILE_CORNERS[index]
					var b: Vector2 = centre+TILE_CORNERS[(index+1)%4]
					line(a,b,Color("#695345"),8)
					line(a-Vector2(0,2),b-Vector2(0,2),Color("#e6c59a"),4)
	if after == "patio_done":
		if property_look == "curved_seat" and completed == cells.size():
			draw_patio_bench()
		for index in [0,cells.size()-1]:
			var cell := cells[index]
			if surface_at(cell) == "patio_done":
				draw_flower_pot(iso(cell.x,cell.y)+Vector2(0,23-patio_levels[cell]),Color("#ef9cb3"))

func draw_patio_bench() -> void:
	# A curved timber seat follows the finished edge of the seating terrace.
	var centre := iso(3.8,4.0)+Vector2(-23,18)
	oval(centre+Vector2(7,4),45,13,Color("#49352d66"))
	var arc := PackedVector2Array()
	for index in range(7):
		var x := index*12.0-36.0
		arc.append(centre+Vector2(x,absf(x)*absf(x)/155.0-20.0))
	for index in [0,3,6]:
		line(arc[index]+Vector2(0,3),arc[index]+Vector2(1,20),Color("#634637"),7)
		line(arc[index]+Vector2(1,-17),arc[index]+Vector2(0,1),Color("#724c35"),5)
	draw_polyline(arc,Color("#583d31"),16,true)
	draw_polyline(arc,Color("#c48655"),11,true)
	for point: Vector2 in arc:
		line(point+Vector2(0,-5),point+Vector2(0,4),Color("#8f593c"),2)
	var back := PackedVector2Array()
	for point: Vector2 in arc:
		back.append(point-Vector2(1,16))
	draw_polyline(back,Color("#713d35"),9,true)
	draw_polyline(back,Color("#e2a773"),6,true)

func draw_patio_riser(cell: Vector2i, centre: Vector2, elevation: float) -> void:
	for index in [1,2]:
		var below: int = patio_levels.get(cell+TILE_DIRECTIONS[index],0)
		if below >= elevation:
			continue
		var a: Vector2 = centre+TILE_CORNERS[index]
		var b: Vector2 = centre+TILE_CORNERS[index+1]
		var drop := elevation-below
		poly([[a.x,a.y],[b.x,b.y],[b.x,b.y+drop],[a.x,a.y+drop]],Color("#9c816c"),INK,2)
		line(a+Vector2(0,drop/2.0),b+Vector2(0,drop/2.0),Color("#ccb49a"),2)

func draw_patio_aggregate(cell: Vector2i, centre: Vector2, compacted: bool) -> void:
	for index in range(4):
		var p := centre+Vector2(7*index-12,(cell.x*3+cell.y*5+index*7)%13-6)
		oval(p,2.6 if compacted else 4,1.5 if compacted else 2.5,Color("#b8afa1"))

func draw_patio_slab(cell: Vector2i, centre: Vector2, finished: bool) -> void:
	diamond(centre,42,23,Color("#69594e"))
	var tint := patio_colour.lightened(0.10) if (cell.x+cell.y)%3==0 else patio_colour
	diamond(centre,39,20,tint)
	line(centre+Vector2(-34,-1),centre+Vector2(0,-19),tint.lightened(0.22),2)
	if property_look == "brick_garden":
		var seam := Vector2(25,14) if (cell.x+cell.y)%2==0 else Vector2(-25,14)
		line(centre-seam,centre+seam,Color("#865244"),2.5)
	if finished:
		line(centre+Vector2(-33,2),centre+Vector2(0,20),tint.lightened(0.14),1.5)

func add_surface_cells() -> void:
	# Snake across adjacent rows so the worker follows the leading edge.
	var rows: Array = DRIVEWAY_ROWS.get(property_look,[])
	for y in range(3,9):
		for col in range(9):
			var x := col if y%2 else 8-col
			if not rows.is_empty() and (x < rows[y-3][0] or x > rows[y-3][1]):
				continue
			if site >= 3 and after != "earth" and (x not in range(1,8) or y not in range(4,8)):
				continue
			if after in ["set_out","footings","concrete_footings","blocks"] and x not in [1,7] and y not in [4,7]:
				continue
			cells.append(Vector2i(x,y))

func surface_at(cell: Vector2i) -> String:
	var rank: int = sections.get(cell,cells.size())
	return after if rank < completed else before

func draw_drainage() -> void:
	# Draw the trench at the work front, then pipes, then the taller chambers.
	# Separate passes keep chamber rims above connecting pipework.
	var channels: Array = drainage_links.keys()
	channels.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x+a.y < b.x+b.y)
	for cell: Vector2i in channels:
		var surface := surface_at(cell)
		if surface == "lawn":
			continue
		terrain(cell.x,cell.y,surface)
		var centre := iso(cell.x,cell.y)+Vector2(0,23)
		if surface in ["trench","pipe","chambers"]:
			for next: Vector2i in drainage_links[cell]:
				var tip := centre.lerp(iso(next.x,next.y)+Vector2(0,23),0.5)
				line(centre,tip,Color("#693e30"),32)
				line(centre,tip,Color("#3b2b34"),23)
		if surface in ["pipe","chambers"]:
			for next: Vector2i in drainage_links[cell]:
				var tip := centre.lerp(iso(next.x,next.y)+Vector2(0,23),0.5)
				var socket := centre.lerp(tip,0.7)
				var across := (tip-centre).normalized().orthogonal()*6
				line(centre,tip,Color("#9d391d"),19)
				line(centre-Vector2(0,2),tip-Vector2(0,2),Color("#ff741f"),14)
				line(centre-Vector2(0,6),tip-Vector2(0,6),Color("#ffba60"),4)
				line(socket-across,socket+across,Color("#ba461e"),5)
	for cell: Vector2i in chamber_cells:
		var centre := iso(cell.x,cell.y)+Vector2(0,23)
		match surface_at(cell):
			"chambers":
				open_chamber(centre)
			"graded","restored":
				oval(centre,18,11,INK)
				oval(centre-Vector2(0,2),16,9,Color("#82918a"))
				oval(centre-Vector2(0,3),13,7,Color("#394e4e"))
				for x in range(-1,2):
					line(centre+Vector2(x*6,-8),centre+Vector2(x*6,3),Color("#9faeaa"),1.8)

func open_chamber(p: Vector2) -> void:
	oval(p+Vector2(8,3),23,13,Color("#30292388"))
	for height in [2,8,14,20]:
		oval(p-Vector2(0,height),22,13,Color("#a9b3ac") if height%4 == 0 else Color("#859993"))
	oval(p-Vector2(0,22),22,13,Color("#e1dbc4"))
	oval(p-Vector2(0,23),15,9,Color("#2e4242"))
	line(p+Vector2(-10,-21),p+Vector2(7,-29),Color("#67817c"),2)

func draw_car_park_access() -> void:
	var access: Vector2i = park_layout.keys()[0]
	for cell: Vector2i in park_layout:
		if cell.x+cell.y > access.x+access.y:
			access = cell
	var entry := iso(access.x,access.y)+Vector2(0,22)
	var exit := Vector2(1059,805)
	line(entry,exit,Color("#6a6554"),86)
	line(entry,exit,Color("#aba39a"),76)
	line(entry+Vector2(14,-16),exit+Vector2(14,-16),Color("#d6c6a8"),3)
	var a := iso(-1,1)
	var b := iso(10,1)
	var c := iso(10,9)
	var d := iso(-1,9)
	poly([[a.x,a.y],[b.x,b.y],[c.x,c.y],[d.x,d.y]],Color("#b0a387"),Color("#8d8769"),4)
	for index in range(196):
		var p := iso(-1.0+(index*89%210)/20.0,1.0+(index*113%155)/20.0)
		oval(p,1.7+float(index%3),1.6,Color("#cec2a0") if index%4 == 0 else Color("#7b76605e"))
	for index in range(10):
		var p := a.lerp(b,index/10.0)
		line(p,p-Vector2(0,74),Color("#6a7370"),7)
		for height in [14,33,53,70]:
			line(p-Vector2(0,height),a.lerp(b,(index+1)/10.0)-Vector2(0,height),Color("#a6aba370"),2)
	var post := a.lerp(b,0.68)
	line(post,post-Vector2(0,114),Color("#49534d"),6)
	draw_rect(Rect2(post-Vector2(28,112),Vector2(56,54)),Color("#386180"))
	draw_rect(Rect2(post-Vector2(28,112),Vector2(56,54)),Color("#eee7d4"),false,3)
	caption(post+Vector2(-11,-69),"P",37,Color("#fff1cc"))

func draw_parking_zone() -> void:
	var footprint := park_layout.keys()
	footprint.sort_custom(func(a: Vector2i,b: Vector2i) -> bool: return a.x+a.y < b.x+b.y)
	for cell: Vector2i in footprint:
		var surface := surface_at(cell)
		var centre := iso(cell.x,cell.y)+Vector2(0,23)
		match surface:
			"park_old":
				terrain(cell.x,cell.y,"earth")
				line(centre-Vector2(12,3),centre+Vector2(10,7),Color("#c7ac80"),4)
			"park_dug":
				terrain(cell.x,cell.y,"pit")
			"park_aggregate","park_compacted":
				terrain(cell.x,cell.y,"gravel" if surface == "park_aggregate" else "compacted")
				for n in range(4):
					oval(centre+Vector2(n*8-11,(cell.x*7+cell.y*3+n*5)%17-8),3,2,Color("#bdb3a0"))
			"park_tarmac","park_marked":
				diamond(centre,43,24,Color("#38434b"))
				diamond(centre,41,22,Color("#484f55") if (cell.x+cell.y)%2 == 0 else Color("#454d53"))
				for n in range(4):
					oval(centre+Vector2(n*8-12,(cell.x*13+cell.y*7+n*3)%13-6),2,1,Color("#687178"))
	for cell: Vector2i in footprint:
		if surface_at(cell) != "park_marked":
			continue
		var p := iso(cell.x,cell.y)+Vector2(0,23)
		draw_parking_marking(cell,p)

func draw_parking_marking(cell: Vector2i, p: Vector2) -> void:
	var paint := Color("#fff1cc")
	if parking_marking == "traffic":
		if cell.x%2 == 0 and cell.y%2 == 0:
			line(p-Vector2(20,11),p+Vector2(15,8),paint,5)
			poly([[p.x+25,p.y+13],[p.x+7,p.y+12],[p.x+17,p.y+2]],paint)
		elif not park_layout.has(cell+Vector2i.DOWN):
			line(p+Vector2(-35,4),p+Vector2(-4,22),paint,5)
		return
	for index in range(TILE_DIRECTIONS.size()):
		var edge_cell: Vector2i = cell+TILE_DIRECTIONS[index]
		var bay_divider := visual_house > 0 and index == 1 and cell.x%2 == 0
		if not park_layout.has(edge_cell) or bay_divider:
			var a: Vector2 = p+TILE_CORNERS[index]*0.91
			var b: Vector2 = p+TILE_CORNERS[(index+1)%4]*0.91
			line(a,b,paint,5)
	if visual_house == 0 and cell == Vector2i(4,5):
		line(p+Vector2(-6,9),p+Vector2(-6,-9),paint,4)
		draw_polyline(PackedVector2Array([p+Vector2(-6,-8),p+Vector2(7,-8),p+Vector2(7,0),p+Vector2(-6,0)]),paint,4,true)
	if parking_marking in ["accessible","service"] and cell.y%2 == 0 and cell.x%3 == 2:
		var hatch := Color("#f2c761") if parking_marking == "service" else paint
		for n in range(-1,2):
			line(p+Vector2(-20+n*8,-5+n*4),p+Vector2(13+n*8,12+n*4),hatch,3.5)
	if parking_marking == "accessible" and cell.y%2 != 0 and cell.x%2 == 0:
		diamond(p,22,12,Color("#3a718a"))
		oval(p-Vector2(0,4),3,2.5,paint)
		draw_arc(p+Vector2(-3,3),5,-0.1*PI,1.2*PI,14,paint,2,true)
		draw_polyline(PackedVector2Array([p+Vector2(0,-1),p+Vector2(1,3),p+Vector2(7,3),p+Vector2(10,7)]),paint,2,true)

func _draw() -> void:
	if site < 0:
		return
	if not park_layout.is_empty():
		if closeup:
			draw_car_park_access()
		draw_parking_zone()
		return
	if house_index < 0:
		draw_texture(MEADOW,Vector2(0,-95))
		draw_texture(LANES[site],Vector2(0,-95))
	else:
		if closeup:
			draw_closeup_access()
		draw_house()
	if not drainage_links.is_empty():
		draw_drainage()
	elif not patio_levels.is_empty():
		draw_patio()
	elif not extension_layout.is_empty():
		draw_extension()
	else:
		draw_surface()
	if house_index >= 0:
		if site == 1:
			draw_driveway_details()
		else:
			draw_property_details()

func draw_surface() -> void:
	for y in range(3,9):
		for x in range(9):
			var rank: int = sections.get(Vector2i(x,y),cells.size())
			if site == 1 and rank == cells.size():
				continue
			terrain(x,y,surface_at(Vector2i(x,y)))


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
func terrain(x: int, y: int, kind: String) -> void:
	var p := iso(x,y) + Vector2(0,23)
	var index := x + y * 9
	var variation := (x * 19 + y * 47 + x*y*11) % 31
	if kind == "edged":
		if site == 1:
			# Keep the new block paving warm and use separate kerbs for the finished border.
			kind = "paving"
		else:
			kind = "kerb" if x in [0,8] or y in [3,8] else "edged"
	var uv := Rect2((index * 7 + y) % 9 * 88, ROWS.find(kind) * 50, 88,50)
	draw_texture_rect_region(SURFACE,Rect2(p-Vector2(44,25),Vector2(88,50)),uv)
	if kind == "pit":
		for side in [-1,1]:
			if (side == 1 and y == 3) or (side == -1 and x == 0):
				poly([[p.x,p.y-23],[p.x+42*side,p.y],[p.x+35*side,p.y+7],[p.x,p.y-13]],Color("#492d2c"))
				line(p-Vector2(0,22),p+Vector2(42*side,1),Color("#c98648"),3)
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


const PATIO_BASE := {
	"turf_cut":"earth", "formation":"pit", "patio_edge":"pit",
	"patio_type1":"gravel", "patio_rolled":"compacted",
}
const FOUNDATION_STAGES := ["set_out","footings","concrete_footings","blocks"]

func outside_edges(cell: Vector2i) -> Array[int]:
	var edges: Array[int] = []
	for index in range(TILE_DIRECTIONS.size()):
		if not extension_layout.has(cell+TILE_DIRECTIONS[index]):
			edges.append(index)
	return edges

func draw_extension() -> void:
	var footprint := extension_layout.keys()
	footprint.sort_custom(func(a: Vector2i,b: Vector2i) -> bool: return a.x+a.y < b.x+b.y)
	for cell: Vector2i in footprint:
		var surface := surface_at(cell)
		var centre := iso(cell.x,cell.y)+Vector2(0,23)
		var base := "earth"
		match surface:
			"rubbish": base = "rubbish"
			"footings": base = "pit"
			"extension_fill","floor_slab","extension_done": base = "compacted"
		terrain(cell.x,cell.y,base)
		if surface in ["floor_slab","extension_done"]:
			diamond(centre,41,22,Color("#c9c6b5"))
		elif surface == "extension_pipe" and cell.y == 5:
			line(centre-Vector2(22,12),centre+Vector2(22,12),Color("#713426"),16)
			line(centre-Vector2(22,15),centre+Vector2(22,9),Color("#ff8736"),9)
		for index in outside_edges(cell):
			var a: Vector2 = centre+TILE_CORNERS[index]
			var b: Vector2 = centre+TILE_CORNERS[(index+1)%4]
			draw_foundation_edge(a,b,surface)

	if after != "extension_done":
		return
	for cell: Vector2i in footprint:
		var rank: int = sections[cell]
		if rank >= wall_cells:
			continue
		var centre := iso(cell.x,cell.y)+Vector2(0,23)
		for index in outside_edges(cell):
			var a: Vector2 = centre+TILE_CORNERS[index]
			var b: Vector2 = centre+TILE_CORNERS[(index+1)%4]
			draw_extension_wall(a,b,cell,index,cell == footprint[-1] and index == 2)
	for cell: Vector2i in footprint:
		if sections[cell] < roof_cells:
			var centre := iso(cell.x,cell.y)+Vector2(0,23-extension_height)
			draw_roof_panel(centre,cell,outside_edges(cell))

func draw_foundation_edge(a: Vector2,b: Vector2,surface: String) -> void:
	match surface:
		"set_out":
			line(a,b,Color("#fff2b0"),3.5)
			line(a,a-Vector2(0,18),Color("#df9655"),5)
		"footings","concrete_footings":
			line(a,b,Color("#563729"),20)
			line(a,b,Color("#36272b") if surface == "footings" else Color("#abb7b1"),12)
		"blocks","extension_pipe":
			line(a,b,Color("#4d4544"),20)
			line(a-Vector2(0,4),b-Vector2(0,4),Color("#bcb5a5"),13)
			for index in [1,2,3]:
				var joint := a.lerp(b,index/4.0)
				line(joint-Vector2(0,9),joint+Vector2(0,1),Color("#7e786f"),1.5)

func draw_extension_wall(a: Vector2,b: Vector2,cell: Vector2i,edge: int,entry: bool) -> void:
	var lift := Vector2(0,extension_height)
	var top := a-lift
	var end := b-lift
	var bright := edge in [0,2]
	poly([[a.x,a.y],[b.x,b.y],[end.x,end.y],[top.x,top.y]],extension_wall if bright else extension_wall.darkened(0.18),INK,2)
	for course in range(1,7):
		var offset := lift*course/7.0
		line(a-offset,b-offset,extension_wall.darkened(0.28),1.5)
		for slot in [0.30,0.68]:
			var brick := a.lerp(b,slot+0.12*(course%2))-offset
			line(brick,brick-lift/7.0,extension_wall.darkened(0.25),1.2)
	if entry:
		var left := a.lerp(b,0.15)
		var right := a.lerp(b,0.85)
		var height := extension_height*0.76
		poly([[left.x,left.y],[right.x,right.y],[right.x,right.y-height],[left.x,left.y-height]],Color("#356169"),Color("#e9ddbd"),4)
		line(left-Vector2(0,height*0.80),right-Vector2(0,height*0.80),Color("#92c5d0"),5)
		oval(right-Vector2(5,height*0.44),2.8,2,Color("#f3ca77"))
	elif edge in [1,2] and (extension_style == "glazed" or (cell.x+cell.y)%3 != 0):
		var sill := lift*0.26
		var head := lift*0.76
		var left := a.lerp(b,0.18)
		var right := a.lerp(b,0.82)
		poly([[left.x,left.y-sill.y],[right.x,right.y-sill.y],[right.x,right.y-head.y],[left.x,left.y-head.y]],Color("#88bed0"),Color("#e9ddbd"),4)
		line(left-Vector2(0,head.y*0.82),right-Vector2(0,head.y*0.82),Color("#c7e8e8"),2)
		line(left.lerp(right,0.5)-sill,left.lerp(right,0.5)-head,Color("#e7e4cf"),2)

func draw_roof_panel(centre: Vector2,cell: Vector2i,edges: Array[int]) -> void:
	var tint := extension_roof.lightened(0.10) if (cell.x+cell.y)%3==0 else extension_roof
	diamond(centre,43,24,Color("#34404b"))
	diamond(centre,41,22,tint)
	for index in range(1,4):
		var a := centre+Vector2(-42,0).lerp(Vector2(0,-23),index/4.0)
		line(a,a+Vector2(40,22),tint.lightened(0.22),2)
	for index in edges:
		var a: Vector2 = centre+TILE_CORNERS[index]
		var b: Vector2 = centre+TILE_CORNERS[(index+1)%4]
		line(a,b,Color("#d1c0a6"),3)
	if extension_style == "glazed" and cell == Vector2i(4,4):
		diamond(centre,26,14,Color("#e5dfc7"))
		diamond(centre-Vector2(0,1),21,11,Color("#9bc9d6"))
		line(centre-Vector2(18,0),centre+Vector2(19,0),Color("#d2e4e0"),2)

func diamond(p: Vector2, w: float, h: float, colour: Color) -> void:
	poly([[p.x-w,p.y],[p.x,p.y-h],[p.x+w,p.y],[p.x,p.y+h]],colour)
