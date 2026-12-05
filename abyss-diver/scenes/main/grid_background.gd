# res://scenes/main/grid_background.gd
# Placeholder water: dark fill plus a grid, so movement is visible while testing.
extends Node2D

@export var half_extent: float = 2000.0
@export var cell: float = 64.0
@export var fill := Color(0.02, 0.05, 0.1)
@export var line := Color(0.1, 0.2, 0.3, 0.6)


func _draw() -> void:
	var r := Rect2(-half_extent, -half_extent, half_extent * 2.0, half_extent * 2.0)
	draw_rect(r, fill)
	var x := -half_extent
	while x <= half_extent:
		draw_line(Vector2(x, -half_extent), Vector2(x, half_extent), line)
		draw_line(Vector2(-half_extent, x), Vector2(half_extent, x), line)
		x += cell
