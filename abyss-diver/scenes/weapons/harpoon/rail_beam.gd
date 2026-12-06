# res://scenes/weapons/harpoon/rail_beam.gd
# The Railgun Harpoon's shot: an instant line across the screen that hits everything on it.
class_name RailBeam
extends Line2D

var _life: float = 0.28


func fire(from: Vector2, direction: Vector2, length: float, beam_width: float, damage: float) -> void:
	material = preload("res://assets/fx/additive_unshaded.tres")
	global_position = from
	width = beam_width
	default_color = Color(1, 0.93, 0.7, 0.95)
	begin_cap_mode = Line2D.LINE_CAP_ROUND
	end_cap_mode = Line2D.LINE_CAP_ROUND
	points = PackedVector2Array([Vector2.ZERO, direction * length])
	var end := from + direction * length
	for node in get_tree().get_nodes_in_group(&"enemies"):
		var e := node as Node2D
		if e == null or not e.has_method(&"get_hit_radius") or not e.call(&"is_alive"):
			continue
		var p := Geometry2D.get_closest_point_to_segment(e.global_position, from, end)
		if p.distance_to(e.global_position) < beam_width * 0.5 + float(e.call(&"get_hit_radius")):
			e.call(&"take_damage", damage, direction, 320.0)


func _process(delta: float) -> void:
	_life -= delta
	width *= 0.86
	default_color.a = clampf(_life / 0.28, 0.0, 1.0)
	if _life <= 0.0:
		queue_free()
