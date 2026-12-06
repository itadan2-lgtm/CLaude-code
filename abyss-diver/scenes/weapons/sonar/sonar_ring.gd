# res://scenes/weapons/sonar/sonar_ring.gd
# One expanding pulse. Hits every enemy its edge sweeps over, once, pushing it outward.
class_name SonarRing
extends Node2D

var damage: float = 8.0
var max_radius: float = 150.0
var speed: float = 520.0
var knock: float = 380.0
var thickness: float = 6.0
var color := Color("FFE9A8")

var _radius: float = 8.0
var _hit: Dictionary[int, bool] = {}


func _ready() -> void:
	material = preload("res://assets/fx/additive_unshaded.tres")


func _physics_process(delta: float) -> void:
	var prev := _radius
	_radius += speed * delta
	var center := global_position
	for node in get_tree().get_nodes_in_group(&"enemies"):
		var e := node as Node2D
		if e == null or not e.has_method(&"get_hit_radius") or not e.call(&"is_alive") or _hit.has(e.get_instance_id()):
			continue
		var d := center.distance_to(e.global_position)
		if d >= prev - float(e.call(&"get_hit_radius")) and d <= _radius + float(e.call(&"get_hit_radius")):
			_hit[e.get_instance_id()] = true
			e.call(&"take_damage", damage, center.direction_to(e.global_position), knock)
	queue_redraw()
	if _radius >= max_radius:
		queue_free()


func _draw() -> void:
	var k := 1.0 - _radius / max_radius
	draw_arc(Vector2.ZERO, _radius, 0.0, TAU, 64, Color(color, 0.85 * k), thickness, true)
	draw_arc(Vector2.ZERO, _radius - thickness, 0.0, TAU, 64, Color(color, 0.25 * k), thickness * 2.0, true)
