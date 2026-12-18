extends Control

const INK := Color("#243638")
const GOLD := Color("#ffca55")
const STEEL := Color("#41585c")
const GRASS := Color("#86ad68")
const CYAN := Color("#9ec8c5")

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

func extension_bay(bay: int) -> void:
	# Isometric front elevation and tiled lean-to roof along the existing wall.
	poly([[0,0],[42,23],[117,-18],[75,-41]],Color("#5e7b5570"))
	poly([[42,23],[117,-18],[117,-130],[42,-63]],Color("#8c493d"),INK,2)
	for course in range(5):
		var y := 15-course*15
		line(Vector2(44,y),Vector2(115,y-39),Color("#b67457"),2)
	poly([[0,0],[42,23],[42,-63],[0,-86]],Color("#bc694b"),INK,2)
	poly([[0,-86],[42,-63],[117,-130],[75,-153]],Color("#536772"),INK,2)
	for row in range(1,5):
		var left := Vector2(0,-86).lerp(Vector2(75,-153),row/5.0)
		line(left,left+Vector2(42,23),Color("#8296a0"),2)
		line(left+Vector2(2,3),left+Vector2(40,23),Color("#354b5a"),2)
	line(Vector2(0,-86),Vector2(42,-63),Color("#fcdebc"),4)
	for course in range(6):
		var y := -6-course*13
		line(Vector2(2,y),Vector2(40,y+21),Color("#df9b72"),2)
		line(Vector2(13+course%2*13,y+6+course%2*7),Vector2(13+course%2*13,y+14+course%2*7),Color("#df9b72"),2)
	if bay == 3:
		poly([[6,2],[34,17],[34,-46],[6,-61]],Color("#eed8b7"),INK,2)
		poly([[10,3],[30,14],[30,-42],[10,-53]],Color("#34687a"),INK,2)
		line(Vector2(13,-38),Vector2(26,-30),CYAN,4)
		draw_circle(Vector2(24,-10),2,GOLD)
	elif bay%2==1:
		poly([[10,-32],[32,-20],[32,-52],[10,-64]],CYAN,INK,3)
		line(Vector2(13,-48),Vector2(29,-39),Color("#ffebc4"),3)
		line(Vector2(21,-57),Vector2(21,-26),Color("#ffebc4"),3)
