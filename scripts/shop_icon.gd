extends Control

const ART = preload("res://assets/shop.png")
const ICONS := ["shovel","crew","barrow","clock","pallet","machine","cash"]
var kind := "shovel"

func _draw() -> void:
	draw_texture_rect_region(ART,Rect2(Vector2.ZERO,size),Rect2(ICONS.find(kind)*96,0,96,96))
