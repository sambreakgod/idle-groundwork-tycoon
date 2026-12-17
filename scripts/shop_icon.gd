extends Control

var kind := "shovel"
const LIGHT := Color("#ffce61")
const DARK := Color("#19282a")

func _draw() -> void:
	var p := size * 0.5
	draw_circle(p,30,DARK,true,-1,true)
	draw_set_transform(p)
	match kind:
		"crew":
			draw_circle(Vector2(0,2),12,Color("#eabd89"),true,-1,true)
			draw_colored_polygon(PackedVector2Array([Vector2(-16,0),Vector2(-12,-11),Vector2(-3,-17),Vector2(6,-16),Vector2(13,-9),Vector2(16,0)]),LIGHT)
			draw_line(Vector2(-17,0),Vector2(17,0),LIGHT,4,true)
		"barrow","machine","pallet":
			draw_rect(Rect2(-16,-10,24,17),LIGHT)
			draw_rect(Rect2(-11,-16,15,10),LIGHT)
			draw_line(Vector2(5,-6),Vector2(18,8),LIGHT,5,true)
			draw_circle(Vector2(-7,10),5,Color("#a8b6a6"),true,-1,true)
			draw_circle(Vector2(6,10),5,Color("#a8b6a6"),true,-1,true)
		"clock":
			draw_arc(Vector2.ZERO,14,0,TAU,24,LIGHT,3,true)
			draw_line(Vector2(0,-9),Vector2.ZERO,LIGHT,3,true)
			draw_line(Vector2.ZERO,Vector2(7,4),LIGHT,3,true)
		"cash":
			draw_string(ThemeDB.fallback_font,Vector2(-10,11),"£",HORIZONTAL_ALIGNMENT_LEFT,-1,30,LIGHT)
		_:
			draw_line(Vector2(-13,14),Vector2(11,-14),LIGHT,5,true)
			draw_colored_polygon(PackedVector2Array([Vector2(-18,11),Vector2(-11,17),Vector2(-17,20),Vector2(-22,16)]),Color("#b5ccc5"))
