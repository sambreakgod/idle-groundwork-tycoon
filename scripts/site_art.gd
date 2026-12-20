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
