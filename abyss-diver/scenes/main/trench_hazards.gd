# res://scenes/main/trench_hazards.gd
# Each trench's signature danger, run alongside the waves:
#   vents     orange rings open on the sea floor and erupt; they burn creatures too, so
#             dragging a crowd over a vent is a tactic
#   currents  every so often a current sweeps through, dragging the diver and the crowd
#   crush     the Hadal dark: a small lamp, and the dark periodically squeezes it further
class_name TrenchHazards
extends Node2D

const VENT := Color("FF8A3A")

var hazard: StringName = &""
var player: Player
var damage_scale: float = 1.0
var ambience: DepthAmbience
var _left: float = 8.0
var _current_dir := Vector2.ZERO
var _current_left: float = 0.0
var _current_strength: float = 0.0
var _streaks: Array[Vector3] = []
var _t: float = 0.0


func _ready() -> void:
	z_index = 3
	material = preload("res://assets/fx/additive_unshaded.tres")
	for i in 40:
		_streaks.append(Vector3(randf_range(-400, 400), randf_range(-600, 600), randf_range(40, 120)))


func _physics_process(delta: float) -> void:
	_t += delta
	if not is_instance_valid(player) or player.is_dead():
		return
	global_position = player.global_position
	_left -= delta
	match hazard:
		&"vents":
			if _left <= 0.0:
				_left = randf_range(4.5, 7.0)
				_vents()
		&"currents":
			if _left <= 0.0 and _current_left <= 0.0:
				_left = randf_range(10.0, 15.0)
				_current_left = 4.5
				_current_dir = Vector2.from_angle(randf() * TAU)
				EventBus.announce.emit("A CURRENT SWEEPS %s" % _compass(_current_dir))
			_currents(delta)
		&"crush":
			if _left <= 0.0:
				_left = randf_range(14.0, 20.0)
				EventBus.announce.emit("THE DARK PRESSES IN")
				var tw := create_tween()
				tw.tween_method(func(k: float) -> void: ambience.crush = k, 0.0, 1.0, 1.0)
				tw.tween_interval(3.5)
				tw.tween_method(func(k: float) -> void: ambience.crush = k, 1.0, 0.0, 1.5)
	queue_redraw()


func _vents() -> void:
	var fx := get_tree().get_first_node_in_group(&"fx_root")
	if fx == null:
		return
	var ahead: Vector2 = player.velocity * 0.6
	var spots := [player.global_position + ahead + Vector2.from_angle(randf() * TAU) * randf_range(20.0, 110.0)]
	for i in 2:
		spots.append(player.global_position + Vector2.from_angle(randf() * TAU) * randf_range(160.0, 300.0))
	for at in spots:
		var w := WarningCircle.spawn(fx, at, randf_range(64.0, 90.0), 16.0 * damage_scale, 1.5)
		w.color = VENT
		w.enemy_damage = 60.0 * damage_scale


func _currents(delta: float) -> void:
	if _current_left <= 0.0:
		_current_strength = move_toward(_current_strength, 0.0, delta * 2.0)
	else:
		_current_left -= delta
		_current_strength = move_toward(_current_strength, 1.0, delta * 1.5)
	if _current_strength <= 0.01:
		player.external_push = Vector2.ZERO
		return
	player.external_push = _current_dir * 150.0 * _current_strength
	for e in GraftFx.enemies_near(get_tree(), player.global_position, 700.0, null, 120):
		e.call(&"push", _current_dir * 380.0 * _current_strength * delta)


func _compass(d: Vector2) -> String:
	var names := ["EAST", "SOUTH-EAST", "SOUTH", "SOUTH-WEST", "WEST", "NORTH-WEST", "NORTH", "NORTH-EAST"]
	return names[posmod(roundi(d.angle() / (TAU / 8.0)), 8)]


func _draw() -> void:
	if hazard != &"currents" or _current_strength <= 0.01:
		return
	for s in _streaks:
		var p := Vector2(s.x, s.y) + _current_dir * fposmod(_t * s.z * 3.0, 800.0) - _current_dir * 400.0
		p = Vector2(fposmod(p.x + 400.0, 800.0) - 400.0, fposmod(p.y + 600.0, 1200.0) - 600.0)
		draw_line(p, p + _current_dir * s.z * 0.4, Color(0.75, 0.95, 1.0, 0.18 * _current_strength), 2.0)
