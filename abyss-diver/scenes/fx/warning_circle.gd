# res://scenes/fx/warning_circle.gd
# A coral danger ring that fills over `tell` seconds, then bursts: anything with
# take_damage in the "player" group inside the radius gets hit once. Used by the
# Shell Titan's slam and the Leviathan's eruptions. Reading these is the skill test.
class_name WarningCircle
extends Node2D

const CORAL := Color("FF5A6E")

var radius: float = 80.0
var damage: float = 20.0
var tell: float = 1.0
var _t: float = 0.0
var _burst_t: float = -1.0
var on_burst: Callable
var color := CORAL
var enemy_damage: float = 0.0  ## > 0: the burst also hurts creatures (vents)


static func spawn(parent: Node, at: Vector2, r: float, dmg: float, tell_time: float) -> WarningCircle:
	var w := WarningCircle.new()
	w.radius = r
	w.damage = dmg
	w.tell = tell_time
	w.z_index = -1
	parent.add_child(w)
	w.global_position = at
	return w


func _physics_process(delta: float) -> void:
	_t += delta
	if _burst_t < 0.0 and _t >= tell:
		_burst_t = 0.0
		_hit()
	elif _burst_t >= 0.0:
		_burst_t += delta
		if _burst_t > 0.35:
			queue_free()
	queue_redraw()


func _ready() -> void:
	material = preload("res://assets/fx/additive_unshaded.tres")


func _hit() -> void:
	Sfx.play(&"slam", 1.0 if radius > 100.0 else 1.35, 0.0 if radius > 100.0 else -6.0)
	for p in get_tree().get_nodes_in_group(&"player"):
		if p is Node2D and (p as Node2D).global_position.distance_to(global_position) < radius + 10.0:
			p.call(&"take_damage", damage)
	if enemy_damage > 0.0:
		for e in GraftFx.enemies_near(get_tree(), global_position, radius + 6.0):
			GraftFx.hit(e, enemy_damage, &"vent", global_position.direction_to(e.global_position), 260.0)
	if on_burst.is_valid():
		on_burst.call()


func _draw() -> void:
	if _burst_t < 0.0:
		var k := clampf(_t / tell, 0.0, 1.0)
		draw_circle(Vector2.ZERO, radius, Color(color, 0.08 + 0.1 * k))
		draw_circle(Vector2.ZERO, radius * k, Color(color, 0.18))
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(color, 0.5 + 0.4 * k), 3.0, true)
	else:
		var k := _burst_t / 0.35
		draw_circle(Vector2.ZERO, radius * (1.0 + 0.15 * k), Color(1.0, 0.75, 0.7, 0.55 * (1.0 - k)))
		draw_arc(Vector2.ZERO, radius * (1.0 + 0.4 * k), 0.0, TAU, 48, Color(color, 1.0 - k), 4.0, true)
