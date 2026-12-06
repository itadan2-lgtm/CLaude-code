# res://scenes/grafts/organ_pickup.gd
# Dropped by an elite: a pulsing organ in its creature's colour. Sits where it fell until
# the diver's PickupRadius touches it, then flies in and opens the graft panel.
class_name OrganPickup
extends Area2D

var organ_id: StringName
var _target: Node2D
var _speed: float = 0.0
var _t: float = 0.0
var _color := Color.WHITE


static func drop(parent: Node, at: Vector2, id: StringName) -> OrganPickup:
	var o := OrganPickup.new()
	o.organ_id = id
	parent.add_child(o)
	o.global_position = at
	return o


func _ready() -> void:
	collision_layer = 8
	collision_mask = 0
	monitoring = false
	var cs := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 16.0
	cs.shape = shape
	add_child(cs)
	_color = GraftCatalog.organ(organ_id).get("color", Color.WHITE)
	material = preload("res://assets/fx/additive_unshaded.tres")
	z_index = 2


func attract(target: Node2D) -> void:
	if _target == null:
		_target = target
		_speed = -60.0


func _physics_process(delta: float) -> void:
	_t += delta
	queue_redraw()
	if _target == null or not is_instance_valid(_target):
		return
	_speed = minf(_speed + 1200.0 * delta, 700.0)
	var to := _target.global_position - global_position
	if to.length() < 16.0:
		EventBus.organ_collected.emit(organ_id)
		queue_free()
		return
	global_position += to.normalized() * _speed * delta


func _draw() -> void:
	draw_organ(self, Vector2(0, sin(_t * 2.5) * 3.0), 1.0, _color, _t)


## Shared with the graft panel: a beating organ with veins.
static func draw_organ(ci: CanvasItem, at: Vector2, s: float, col: Color, t: float) -> void:
	var beat := 1.0 + 0.12 * maxf(sin(t * 6.0), 0.0)
	ci.draw_circle(at, 46.0 * s, Color(col, 0.08))
	ci.draw_circle(at, 26.0 * s * beat, Color(col, 0.18))
	ci.draw_circle(at + Vector2(-5, 2) * s, 11.0 * s * beat, Color(col, 0.85))
	ci.draw_circle(at + Vector2(6, -2) * s, 9.0 * s * beat, Color(col, 0.85))
	ci.draw_circle(at + Vector2(-3, -3) * s, 4.0 * s, Color(1, 1, 1, 0.6))
	for i in 5:
		var a := TAU * i / 5.0 + 0.4
		var mid := at + Vector2.from_angle(a) * 16.0 * s + Vector2.from_angle(a + 1.2) * 4.0 * s
		ci.draw_polyline(PackedVector2Array([at + Vector2.from_angle(a) * 10.0 * s, mid,
			at + Vector2.from_angle(a + 0.3) * (22.0 + 3.0 * sin(t * 3.0 + i)) * s]), Color(col, 0.55), 1.5 * s)
