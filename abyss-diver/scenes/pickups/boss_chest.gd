# res://scenes/pickups/boss_chest.gd
# Dropped by a Shell Titan. Brass box with a gold glow that bobs where it fell until the
# player's PickupRadius touches it, then flies in like a pearl and opens the chest reel.
class_name BossChest
extends Area2D

var _target: Node2D
var _speed: float = 0.0
var _t: float = 0.0
var _glow: Node2D


static func drop(parent: Node, at: Vector2) -> BossChest:
	var c := BossChest.new()
	parent.add_child(c)
	c.global_position = at
	return c


func _ready() -> void:
	collision_layer = 8
	collision_mask = 0
	monitoring = false
	var cs := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 18.0
	cs.shape = shape
	add_child(cs)
	_glow = Node2D.new()
	_glow.material = preload("res://assets/fx/additive_unshaded.tres")
	_glow.show_behind_parent = true
	_glow.draw.connect(func() -> void:
		var p := 0.75 + 0.25 * sin(_t * 3.0)
		_glow.draw_circle(Vector2.ZERO, 60.0, Color(1.0, 0.75, 0.3, 0.12 * p))
		_glow.draw_circle(Vector2.ZERO, 32.0, Color(1.0, 0.8, 0.35, 0.22 * p))
		for i in 4:  # light rays
			var a := _t * 0.6 + TAU * i / 4.0
			_glow.draw_line(Vector2.ZERO, Vector2.from_angle(a) * 70.0, Color(1.0, 0.85, 0.45, 0.12 * p), 6.0))
	add_child(_glow)
	z_index = 2


## Called by the player's PickupRadius.
func attract(target: Node2D) -> void:
	if _target == null:
		_target = target
		_speed = -80.0


func _physics_process(delta: float) -> void:
	_t += delta
	queue_redraw()
	_glow.queue_redraw()
	if _target == null or not is_instance_valid(_target):
		return
	_speed = minf(_speed + 1200.0 * delta, 700.0)
	var to := _target.global_position - global_position
	if to.length() < 16.0:
		EventBus.chest_collected.emit()
		queue_free()
		return
	global_position += to.normalized() * _speed * delta


func _draw() -> void:
	var bob := Vector2(0, sin(_t * 2.5) * 3.0)
	var brass := Color("C8923A")
	var dark := Color("6B4320")
	var gold := Color("FFD27A")
	draw_rect(Rect2(Vector2(-16, -6) + bob, Vector2(32, 18)), dark)
	draw_rect(Rect2(Vector2(-14, -4) + bob, Vector2(28, 14)), brass)
	draw_rect(Rect2(Vector2(-17, -15) + bob, Vector2(34, 10)), dark)
	draw_rect(Rect2(Vector2(-15, -13) + bob, Vector2(30, 7)), brass.lightened(0.15))
	draw_rect(Rect2(Vector2(-3, -8) + bob, Vector2(6, 8)), gold)
	draw_rect(Rect2(Vector2(-12, -2) + bob, Vector2(2, 10)), dark)
	draw_rect(Rect2(Vector2(10, -2) + bob, Vector2(2, 10)), dark)
