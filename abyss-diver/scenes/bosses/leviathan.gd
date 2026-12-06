# res://scenes/bosses/leviathan.gd
# The final boss at 20:00 and 500 m. A long serpent drawn in code: a head that steers,
# and segments that follow it on a chain. Hit shapes ride the head and every other
# segment, so harpoons can hit any part of it. Three patterns, picked in turn:
#   SPIRAL  rings of violet orbs from the head (dodge through the gaps)
#   CHARGE  a coral line marks the lane, then it dashes along it (step out of the lane)
#   ERUPT   coral circles open under the diver and burst (keep moving)
# Under half HP (phase 2) every pattern gets denser and faster.
class_name Leviathan
extends Area2D

const ORB := preload("res://scenes/projectiles/enemy_orb.tscn")
const BURST := preload("res://scenes/fx/death_burst.tscn")
const CORAL := Color("FF5A6E")
const SEGMENTS := 16
const SPACING := 24.0

enum State { ENTER, CRUISE, SPIRAL, CHARGE_TELL, CHARGE, ERUPT, DYING }

@export var max_hp: float = 6000.0
@export var cruise_speed: float = 150.0
@export var orbit_radius: float = 250.0
@export var head_radius: float = 34.0
## Trench variants (TrenchCatalog): name, hide colours, glow accent, and how hard it hits.
@export var display_name := "The Leviathan"
@export var hide_tint := Color(0.13, 0.19, 0.27)
@export var belly_tint := Color(0.22, 0.29, 0.38)
@export var accent := Color(0.45, 0.95, 1.0)
@export var damage_mult: float = 1.0
@export var speed_mult: float = 1.0

var hp: float
var contact_damage: float = 22.0
var target: Node2D
var _state := State.ENTER
var _state_t: float = 0.0
var _pattern: int = 0
var _segs: Array[Vector2] = []
var _vel := Vector2.ZERO
var _dash_dir := Vector2.DOWN
var _volleys: int = 0
var _fire_left: float = 0.0
var _orbit_sign: float = 1.0
var _t: float = 0.0
var _flash: float = 0.0
var _shapes: Array[CollisionShape2D] = []
var _glow: Node2D


func _ready() -> void:
	add_to_group(&"enemies")
	collision_layer = 2
	collision_mask = 0
	monitoring = false
	hp = max_hp
	for i in SEGMENTS:
		_segs.append(global_position + Vector2(0, SPACING * i))
	for i in range(0, SEGMENTS, 2):
		var cs := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = _seg_radius(i)
		cs.shape = circle
		add_child(cs)
		_shapes.append(cs)
	_glow = Node2D.new()
	_glow.material = preload("res://assets/fx/additive_unshaded.tres")
	_glow.draw.connect(_draw_glow)
	_glow.z_index = 1
	add_child(_glow)
	contact_damage = 22.0 * damage_mult
	EventBus.boss_spawned.emit(self, display_name)
	EventBus.boss_health_changed.emit(hp, max_hp)


func is_alive() -> bool:
	return _state != State.DYING


func is_boss() -> bool:
	return true


func get_hit_radius() -> float:
	return head_radius


func get_max_hp() -> float:
	return max_hp


func push(_v: Vector2) -> void:
	pass  # nothing moves the Leviathan


func take_damage(amount: float, _dir: Vector2 = Vector2.ZERO, _knock: float = 0.0) -> void:
	if _state == State.DYING:
		return
	var was_phase_two := phase_two()
	var r := Combat.roll(amount)
	amount = r[0]
	Combat.feedback(get_tree(), global_position - Vector2(0, head_radius), amount, r[1], true)
	hp -= amount
	_flash = 1.0
	if not was_phase_two and phase_two() and hp > 0.0:
		_enrage()
	EventBus.boss_health_changed.emit(maxf(hp, 0.0), max_hp)
	if hp <= 0.0:
		_die()


func _enrage() -> void:
	GameSpeed.hit_stop(0.2, true)
	Sfx.play(&"warning")
	EventBus.announce.emit("%s IS ENRAGED" % display_name.to_upper())
	var cam := get_viewport().get_camera_2d()
	if cam and cam.has_method(&"shake"):
		cam.call(&"shake", 14.0, 0.5)


func phase_two() -> bool:
	return hp < max_hp * 0.5


func _physics_process(delta: float) -> void:
	_t += delta
	_state_t += delta
	_flash = move_toward(_flash, 0.0, delta * 8.0)
	if not is_instance_valid(target):
		return
	var to_p := target.global_position - global_position
	match _state:
		State.ENTER:
			_steer(to_p.normalized() * cruise_speed * 1.4, delta, 3.0)
			if _state_t > 3.0 or to_p.length() < orbit_radius:
				_next_pattern()
		State.CRUISE:
			_orbit(to_p, delta, 1.0)
			if _state_t > (1.1 if phase_two() else 1.8):
				_next_pattern()
		State.SPIRAL:
			_orbit(to_p, delta, 0.35)
			_fire_left -= delta
			if _fire_left <= 0.0:
				_fire_ring()
				_volleys -= 1
				_fire_left = 0.45 if phase_two() else 0.65
				if _volleys <= 0:
					_enter(State.CRUISE)
		State.CHARGE_TELL:
			_steer(Vector2.ZERO, delta, 4.0)
			_dash_dir = _dash_dir.slerp(to_p.normalized(), minf(delta * 3.0, 1.0))
			if _state_t > (0.7 if phase_two() else 0.95):
				_enter(State.CHARGE)
				contact_damage = 30.0 * damage_mult
		State.CHARGE:
			_vel = _dash_dir * (820.0 if phase_two() else 700.0) * speed_mult
			if _state_t > 0.85:
				contact_damage = 22.0 * damage_mult
				_volleys -= 1
				if _volleys > 0:
					_enter(State.CHARGE_TELL)
				else:
					_enter(State.CRUISE)
		State.ERUPT:
			_orbit(to_p, delta, 0.6)
			_fire_left -= delta
			if _fire_left <= 0.0 and _volleys > 0:
				_volleys -= 1
				_fire_left = 0.22
				var at: Vector2 = target.global_position + target.get(&"velocity") * 0.35 \
					+ Vector2.from_angle(randf() * TAU) * randf_range(0.0, 120.0)
				WarningCircle.spawn(get_parent(), at, 72.0, 22.0 * damage_mult, 1.05 if phase_two() else 1.25)
			if _volleys <= 0 and _state_t > 1.8:
				_enter(State.CRUISE)
		State.DYING:
			_vel = _vel.move_toward(Vector2(0, 60), delta * 300.0)
	global_position += _vel * delta
	_follow_chain()
	queue_redraw()
	_glow.queue_redraw()


func _enter(s: State) -> void:
	_state = s
	_state_t = 0.0


func _next_pattern() -> void:
	var p := _pattern % 3
	_pattern += 1
	match p:
		0:
			_enter(State.SPIRAL)
			_volleys = 4 if phase_two() else 3
			_fire_left = 0.3
		1:
			_enter(State.CHARGE_TELL)
			_volleys = 2 if phase_two() else 1
			_dash_dir = (target.global_position - global_position).normalized()
		2:
			_enter(State.ERUPT)
			_volleys = 7 if phase_two() else 5
			_fire_left = 0.2
	_orbit_sign = -_orbit_sign if randf() < 0.4 else _orbit_sign


func _orbit(to_p: Vector2, delta: float, speed_k: float) -> void:
	# Circle the diver at orbit_radius: tangent motion plus a spring on the distance.
	var dist := to_p.length()
	var radial := to_p.normalized() * (dist - orbit_radius) * 1.6
	var tangent := to_p.normalized().orthogonal() * _orbit_sign * cruise_speed
	_steer((tangent + radial).limit_length(cruise_speed * 1.6) * speed_k, delta, 2.5)


func _steer(desired: Vector2, delta: float, rate: float) -> void:
	_vel = _vel.lerp(desired, minf(delta * rate, 1.0))


func _follow_chain() -> void:
	_segs[0] = global_position
	for i in range(1, SEGMENTS):
		var d := _segs[i] - _segs[i - 1]
		if d.length() > SPACING:
			_segs[i] = _segs[i - 1] + d.normalized() * SPACING
	for k in _shapes.size():
		_shapes[k].position = _segs[k * 2] - global_position


func _fire_ring() -> void:
	var root := get_tree().get_first_node_in_group(&"projectile_root")
	if root == null:
		return
	var n := 18 if phase_two() else 14
	var offset := _t * 0.9
	for i in n:
		var dir := Vector2.from_angle(TAU * i / n + offset)
		var orb := PoolManager.acquire(ORB, root) as EnemyOrb
		orb.launch(global_position + dir * head_radius, dir, (135.0 if phase_two() else 115.0) * speed_mult, 12.0 * damage_mult)
	Sfx.play(&"orb", 0.8, 6.0)


func _die() -> void:
	_enter(State.DYING)
	contact_damage = 0.0
	EventBus.boss_health_changed.emit(0.0, max_hp)
	var fx := get_tree().get_first_node_in_group(&"fx_root")
	for i in SEGMENTS:
		get_tree().create_timer(0.09 * i, false).timeout.connect(func() -> void:
			if fx:
				var b := PoolManager.acquire(BURST, fx) as DeathBurst
				b.play(_segs[i], CORAL if i % 3 == 0 else accent, 40.0))
	EventBus.boss_defeated.emit(&"leviathan", global_position, true)
	var tw := create_tween()
	tw.tween_interval(1.4)
	tw.tween_property(self, ^"modulate:a", 0.0, 0.8)
	tw.tween_callback(queue_free)


func _seg_radius(i: int) -> float:
	var k := float(i) / float(SEGMENTS - 1)
	return lerpf(head_radius * 0.85, 8.0, pow(k, 1.3))


func _draw() -> void:
	# Body: dark hide, lit only by the diver's lamp. Drawn tail first so the head sits on top.
	var hide := hide_tint.lerp(Color.WHITE, _flash * 0.7)
	var belly := belly_tint.lerp(Color.WHITE, _flash * 0.7)
	for i in range(SEGMENTS - 1, 0, -1):
		var p := to_local(_segs[i])
		var r := _seg_radius(i)
		draw_circle(p, r, hide)
		draw_circle(p + Vector2(0, r * 0.3), r * 0.6, belly)
		if i % 2 == 0:  # dorsal spines
			var dir := (_segs[i - 1] - _segs[i]).normalized()
			var side := dir.orthogonal()
			draw_colored_polygon(PackedVector2Array([p + side * r * 0.6, p + side * (r + 12.0) - dir * 6.0, p + side * r * 0.1 - dir * 4.0]), hide)
	var fwd := _vel.normalized() if _vel.length() > 5.0 else Vector2.DOWN
	if _state == State.CHARGE_TELL:
		fwd = _dash_dir
	var side := fwd.orthogonal()
	# Jaw and skull
	draw_colored_polygon(PackedVector2Array([
		side * head_radius, fwd * head_radius * 1.7 + side * 10.0,
		fwd * head_radius * 1.9, fwd * head_radius * 1.7 - side * 10.0, -side * head_radius,
		-fwd * head_radius * 0.6]), hide)
	draw_circle(Vector2.ZERO, head_radius, hide)
	# Teeth
	for s in [-1.0, 1.0]:
		for k in 3:
			var base: Vector2 = fwd * head_radius * (0.9 + 0.3 * k) + side * s * (9.0 - 2.0 * k)
			draw_colored_polygon(PackedVector2Array([base, base + fwd * 4.0, base - side * s * 5.0]), Color(0.85, 0.85, 0.8))
	# Charge lane
	if _state == State.CHARGE_TELL:
		var k := _state_t / 0.95
		draw_line(Vector2.ZERO, _dash_dir * 600.0, Color(CORAL, 0.12 + 0.3 * k), 26.0 + 20.0 * k)


func _draw_glow() -> void:
	# Bioluminescence on its own additive layer, so it reads in the midnight zone.
	var fwd := _vel.normalized() if _vel.length() > 5.0 else Vector2.DOWN
	if _state == State.CHARGE_TELL or _state == State.CHARGE:
		fwd = _dash_dir
	var side := fwd.orthogonal()
	var pulse := 0.7 + 0.3 * sin(_t * 4.0)
	var hot := 1.0 if _state in [State.CHARGE_TELL, State.SPIRAL] else 0.6
	for s in [-1.0, 1.0]:
		var eye: Vector2 = fwd * head_radius * 0.6 + side * s * head_radius * 0.5
		_glow.draw_circle(eye, 16.0, Color(1.0, 0.3, 0.35, 0.25 * pulse * hot))
		_glow.draw_circle(eye, 6.0, Color(1.0, 0.45, 0.4, 0.9))
	# Lure dangling ahead of the jaw
	var lure := fwd * head_radius * 2.6 + side * sin(_t * 2.0) * 8.0
	_glow.draw_line(fwd * head_radius * 0.8, lure, Color(accent, 0.35), 2.0)
	_glow.draw_circle(lure, 18.0, Color(accent, 0.18 * pulse))
	_glow.draw_circle(lure, 5.0, Color(accent.lightened(0.5), 0.9))
	# Faint rim so the silhouette separates from the black water
	for i in range(SEGMENTS - 1, -1, -1):
		var q := _glow.to_local(_segs[i])
		_glow.draw_circle(q, _seg_radius(i) * 1.35, Color(accent.darkened(0.3), 0.07))
	# Photophores along the flank
	for i in range(2, SEGMENTS, 2):
		var p := _glow.to_local(_segs[i])
		_glow.draw_circle(p, 7.0, Color(accent, 0.18 * pulse))
		_glow.draw_circle(p, 2.5, Color(accent.lightened(0.4), 0.8))
	if _state == State.SPIRAL:
		_glow.draw_circle(Vector2.ZERO, head_radius * 1.6, Color(0.7, 0.3, 1.0, 0.18 * pulse))
