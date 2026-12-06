# res://scenes/weapons/orbit/drone_blades.gd
# Drone Blades: brass blades orbit the diver and cut whatever they touch, once per
# `cooldown` per enemy. Maelstrom (vortex = true): many more, wider, and the spin
# drags nearby enemies inward.
extends WeaponBase

const GLOW := preload("res://assets/fx/glow_soft.tres")

@export var blade_radius: float = 11.0  ## hit radius of one blade
@export var vortex := false
@export var pull_strength: float = 70.0
@export var blade_color := Color("F0C060")

var _angle: float = 0.0
var _next_hit: Dictionary[int, float] = {}  # enemy id -> time it can be hit again
var _clock: float = 0.0


func _ready() -> void:
	super()
	material = preload("res://assets/fx/additive_unshaded.tres")


func _physics_process(delta: float) -> void:
	_clock += delta
	_angle += data.projectile_speed * delta
	var radius := data.attack_range * get_area_mult()
	var blades := _blade_positions(radius)
	var hit_r := blade_radius * get_area_mult()
	for node in get_tree().get_nodes_in_group(&"enemies"):
		var e := node as Node2D
		if e == null or not e.has_method(&"get_hit_radius") or not e.call(&"is_alive"):
			continue
		var local := e.global_position - global_position
		if vortex and local.length() < radius * 1.5:
			e.call(&"push", (-local.normalized() + local.orthogonal().normalized() * 0.5) * pull_strength * delta * 6.0)
		var id := e.get_instance_id()
		if _next_hit.get(id, 0.0) > _clock:
			continue
		for b in blades:
			if b.distance_to(local) < hit_r + float(e.call(&"get_hit_radius")):
				_next_hit[id] = _clock + get_cooldown()
				e.call(&"take_damage", get_damage(), local.normalized(), 140.0)
				break
	if Engine.get_physics_frames() % 120 == 0:
		_prune()
	queue_redraw()


func _blade_positions(radius: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var n := data.get_projectile_count()
	for i in n:
		out.append(Vector2.from_angle(_angle + TAU * i / n) * radius)
	return out


func _prune() -> void:
	for id in _next_hit.keys():
		if _next_hit[id] < _clock:
			_next_hit.erase(id)


func _draw() -> void:
	var radius := data.attack_range * get_area_mult()
	if vortex:
		for k in 3:
			var a := _angle * 0.6 + k * TAU / 3.0
			draw_arc(Vector2.ZERO, radius * (0.7 + 0.25 * k), a, a + 1.6, 24, Color(blade_color, 0.18), 5.0, true)
	var s := get_area_mult() * (1.25 if vortex else 1.0)
	for b in _blade_positions(radius):
		var tangent := b.orthogonal().normalized()
		var out := b.normalized()
		draw_texture_rect(GLOW, Rect2(b - Vector2(18, 18) * s, Vector2(36, 36) * s), false, Color(blade_color, 0.45))
		draw_colored_polygon(PackedVector2Array([
			b + tangent * 11.0 * s, b + out * 4.0 * s, b - tangent * 7.0 * s, b - out * 4.0 * s]), Color("FFE9A8"))
