# res://scenes/enemies/enemy_base.gd
# One pooled scene for every regular enemy; EnemyData decides how it looks and moves.
# Behaviours: CHASE (swarm), SPITTER (keeps range, fires orbs), LUNGER (tell, then dash),
# SPLITTER (chases, splits on death), BOSS_SLAM (mini-boss: plants itself, rings the
# ground in coral, then slams). The spawner writes `separation` every physics tick.
class_name EnemyBase
extends Area2D

const BURST := preload("res://scenes/fx/death_burst.tscn")
const ORB := preload("res://scenes/projectiles/enemy_orb.tscn")
const SELF_PATH := "res://scenes/enemies/enemy_base.tscn"

enum Lunge { APPROACH, TELL, DASH, RECOVER }

static var _self_scene: PackedScene
## Set per dive from the trench and pressure (TrenchCatalog.config).
static var damage_scale: float = 1.0
static var speed_scale: float = 1.0

var data: EnemyData
var hp: float
var contact_damage: float = 0.0  ## read by the player's hurtbox
var separation := Vector2.ZERO
var _alive := false
var _target: Node2D
var _hp_mult: float = 1.0
var _knockback := Vector2.ZERO
var _anim_time: float = 0.0
var _flash_tween: Tween
var _fire_left: float = 0.0
var _strafe_sign: float = 1.0
var _lunge := Lunge.APPROACH
var _lunge_left: float = 0.0
var _dash_dir := Vector2.ZERO
var _slam_left: float = 0.0
var _slamming: float = 0.0  ## > 0 while rooted for a slam
var elite := false  ## bigger, tougher, glows in its organ's colour, drops the organ
var organ: StringName = &""
var radius: float = 9.0
var _sprite_scale: float = 2.0
var _crown: Node2D
var _base_hp_mult: float = 1.0

@onready var _body: Sprite2D = $Body
@onready var _glow: Sprite2D = $Glow
@onready var _tell: Line2D = $Tell
@onready var _shape: CircleShape2D = $CollisionShape2D.shape
@onready var _mat: ShaderMaterial = _body.material


## Call right after PoolManager.acquire().
func setup(enemy: EnemyData, hp_mult: float, target: Node2D, is_elite := false) -> void:
	data = enemy
	elite = is_elite and GraftCatalog.organ_for(enemy.id) != &""
	organ = GraftCatalog.organ_for(enemy.id) if elite else &""
	_base_hp_mult = hp_mult
	_hp_mult = hp_mult * (7.0 if elite else 1.0)
	hp = enemy.max_hp * _hp_mult
	radius = enemy.radius * (1.5 if elite else 1.0)
	_sprite_scale = enemy.sprite_scale * (1.6 if elite else 1.0)
	contact_damage = enemy.contact_damage * (1.4 if elite else 1.0) * damage_scale
	_target = target
	_knockback = Vector2.ZERO
	separation = Vector2.ZERO
	_anim_time = randf() * 10.0
	_fire_left = randf_range(0.5, enemy.fire_interval)
	_strafe_sign = 1.0 if randf() < 0.5 else -1.0
	_lunge = Lunge.APPROACH
	_tell.visible = false
	_slam_left = enemy.slam_interval * 0.6
	_slamming = 0.0
	_shape.radius = radius
	_body.texture = enemy.texture
	_body.hframes = enemy.hframes
	_body.frame = 0
	_body.position = Vector2.ZERO
	_body.scale = Vector2.ONE * enemy.sprite_scale
	_glow.modulate = enemy.glow_color
	_glow.scale = Vector2.ONE * (enemy.glow_size / float(_glow.texture.get_width()))
	if elite:
		_glow.modulate = Color(GraftCatalog.organ(organ)["color"], 0.8)
		_glow.scale *= 2.4
	_set_crown()
	_alive = true
	if elite:
		EventBus.elite_spawned.emit(self, organ)
	if enemy.is_boss:
		EventBus.boss_spawned.emit(self, enemy.display_name)
		EventBus.boss_health_changed.emit(hp, get_max_hp())


func _on_acquired() -> void:
	if _flash_tween:
		_flash_tween.kill()
	_mat.set_shader_parameter(&"flash", 0.0)


func is_alive() -> bool:
	return _alive


func get_hit_radius() -> float:
	return radius


func get_max_hp() -> float:
	return data.max_hp * _hp_mult


func is_boss() -> bool:
	return data != null and data.is_boss


func _physics_process(delta: float) -> void:
	if not _alive or not is_instance_valid(_target):
		return
	var to_target := _target.global_position - global_position
	var dir := to_target.normalized()
	var move := dir * data.move_speed
	match data.behavior:
		EnemyData.Behavior.SPITTER:
			move = _spitter(delta, to_target, dir)
		EnemyData.Behavior.LUNGER:
			move = _lunger(delta, to_target, dir)
		EnemyData.Behavior.BOSS_SLAM:
			move = _boss_slam(delta, to_target, dir)
	position += (move * speed_scale + separation + _knockback) * delta
	_knockback = _knockback.move_toward(Vector2.ZERO, 900.0 * delta)
	_animate(delta, dir)


func _spitter(delta: float, to_target: Vector2, dir: Vector2) -> Vector2:
	var dist := to_target.length()
	var move: Vector2
	if dist > data.preferred_range + 40.0:
		move = dir * data.move_speed
	elif dist < data.preferred_range - 40.0:
		move = -dir * data.move_speed
	else:
		move = dir.orthogonal() * _strafe_sign * data.move_speed * 0.6
	_fire_left -= delta
	if _fire_left <= 0.0 and dist < data.preferred_range * 1.6:
		_fire_left = data.fire_interval
		_spit(dir)
	return move


func _spit(dir: Vector2) -> void:
	var root := get_tree().get_first_node_in_group(&"projectile_root")
	if root == null:
		return
	var orb := PoolManager.acquire(ORB, root) as EnemyOrb
	orb.launch(global_position + dir * radius, dir, data.orb_speed, data.orb_damage * damage_scale)
	Sfx.play(&"orb")
	_body.scale = Vector2(_sprite_scale * 1.25, _sprite_scale * 0.8)  # recoil squash


func _lunger(delta: float, to_target: Vector2, dir: Vector2) -> Vector2:
	_lunge_left -= delta
	match _lunge:
		Lunge.APPROACH:
			contact_damage = data.contact_damage * damage_scale
			if to_target.length() < data.lunge_range:
				_lunge = Lunge.TELL
				_lunge_left = data.telegraph_time
				_dash_dir = dir
				_tell.visible = true
				_tell.points = PackedVector2Array([Vector2.ZERO, _dash_dir * data.dash_speed * data.dash_time])
			return dir * data.move_speed
		Lunge.TELL:
			# lure flares coral and the body shivers: read the tell, sidestep
			var k := 1.0 - _lunge_left / data.telegraph_time
			_glow.modulate = data.glow_color.lerp(Color(data.tell_color, 0.85), k)
			_body.position = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 2.0 * k
			_tell.default_color = Color(data.tell_color, 0.15 + 0.35 * k)
			if _lunge_left <= 0.0:
				_lunge = Lunge.DASH
				_lunge_left = data.dash_time
				_tell.visible = false
				_body.position = Vector2.ZERO
				contact_damage = data.contact_damage * 1.6 * damage_scale
			return Vector2.ZERO
		Lunge.DASH:
			if _lunge_left <= 0.0:
				_lunge = Lunge.RECOVER
				_lunge_left = data.recover_time
				_glow.modulate = data.glow_color
				contact_damage = data.contact_damage * damage_scale
			return _dash_dir * data.dash_speed
		_:
			if _lunge_left <= 0.0:
				_lunge = Lunge.APPROACH
			return dir * data.move_speed * 0.3
	return Vector2.ZERO


func _boss_slam(delta: float, to_target: Vector2, dir: Vector2) -> Vector2:
	if _slamming > 0.0:
		_slamming -= delta
		var k := 1.0 - _slamming / data.slam_tell
		_body.position = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 3.0 * k
		_glow.modulate = data.glow_color.lerp(Color(data.tell_color, 0.8), k)
		return Vector2.ZERO
	_body.position = Vector2.ZERO
	_slam_left -= delta
	if _slam_left <= 0.0 and to_target.length() < data.slam_range:
		_slam_left = data.slam_interval
		_slamming = data.slam_tell
		var fx := get_tree().get_first_node_in_group(&"fx_root")
		if fx:
			var ring := WarningCircle.spawn(fx, global_position, data.slam_radius, data.slam_damage * damage_scale, data.slam_tell)
			ring.on_burst = _on_slam
		return Vector2.ZERO
	return dir * data.move_speed


func _on_slam() -> void:
	_glow.modulate = data.glow_color
	_body.scale = Vector2(_sprite_scale * 1.3, _sprite_scale * 0.75)
	var cam := get_viewport().get_camera_2d()
	if cam and cam.has_method(&"shake"):
		cam.call(&"shake", 10.0, 0.3)


func _animate(delta: float, dir: Vector2) -> void:
	_anim_time += delta
	if data.hframes > 1:
		_body.frame = int(_anim_time * data.anim_fps) % data.hframes
	var face := _dash_dir if _lunge == Lunge.DASH else dir
	if absf(face.x) > 0.2:
		_body.flip_h = face.x > 0.0 if data.behavior != EnemyData.Behavior.CHASE else face.x < 0.0
	if data.bob_amount > 0.0:
		var s := sin(_anim_time * 6.0) * data.bob_amount
		_body.scale = Vector2(_sprite_scale * (1.0 + s), _sprite_scale * (1.0 - s))
	else:
		_body.scale = _body.scale.move_toward(Vector2.ONE * _sprite_scale, delta * 4.0)
	if _lunge != Lunge.TELL and _slamming <= 0.0:
		_glow.modulate.a = (0.8 if elite else data.glow_color.a) * (0.8 + 0.2 * sin(_anim_time * 3.0))
	if elite and _crown:
		_crown.queue_redraw()


## A continuous shove (vortex pulls, currents). Scaled by knockback resistance.
func push(velocity_change: Vector2) -> void:
	_knockback += velocity_change * (1.0 - data.knockback_resist) * (0.4 if elite else 1.0)


func take_damage(amount: float, hit_direction: Vector2 = Vector2.ZERO, knock: float = 220.0) -> void:
	if not _alive:
		return
	var r := Combat.roll(amount)
	amount = r[0]
	Combat.feedback(get_tree(), global_position - Vector2(0, radius), amount, r[1], data.is_boss)
	hp -= amount
	EventBus.enemy_hit.emit(self, amount, global_position)
	_knockback += hit_direction * knock * (1.0 - data.knockback_resist)
	_flash()
	if data.is_boss:
		EventBus.boss_health_changed.emit(maxf(hp, 0.0), get_max_hp())
	if hp <= 0.0:
		_die()


func _die() -> void:
	_alive = false
	_tell.visible = false
	var fx_root := get_tree().get_first_node_in_group(&"fx_root")
	if fx_root:
		var burst := PoolManager.acquire(BURST, fx_root) as DeathBurst
		burst.play(global_position, data.death_color, _sprite_scale * 6.0)
	if data.behavior == EnemyData.Behavior.SPLITTER and data.split_into:
		_split.call_deferred(global_position)
	EventBus.enemy_killed.emit(data.id, global_position, data.xp * (10 if elite else 1))
	if elite:
		EventBus.elite_killed.emit(organ, global_position)
		elite = false
		_set_crown()
	if data.is_boss:
		EventBus.boss_defeated.emit(data.id, global_position, false)
	PoolManager.release(self)


## Leave quietly: no burst, no pearl, no kill credit.
func dissolve() -> void:
	if not _alive:
		return
	_alive = false
	elite = false
	_set_crown()
	_tell.visible = false
	PoolManager.release(self)


## Elites wear a slowly turning ring of organ-coloured motes, so they read at a glance.
func _set_crown() -> void:
	if _crown == null:
		if not elite:
			return
		_crown = Node2D.new()
		_crown.material = preload("res://assets/fx/additive_unshaded.tres")
		_crown.draw.connect(func() -> void:
			if not elite:
				return
			var col: Color = GraftCatalog.organ(organ)["color"]
			var t := _anim_time
			for i in 6:
				var a := t * 1.2 + TAU * i / 6.0
				_crown.draw_circle(Vector2.from_angle(a) * (radius + 10.0), 2.5, Color(col, 0.85))
			_crown.draw_arc(Vector2.ZERO, radius + 10.0, 0, TAU, 32, Color(col, 0.25), 1.5))
		add_child(_crown)
	_crown.visible = elite


func _split(at: Vector2) -> void:
	if _self_scene == null:
		_self_scene = load(SELF_PATH)
	for i in data.split_count:
		var child := PoolManager.acquire(_self_scene, get_parent()) as EnemyBase
		var out := Vector2.from_angle(TAU * i / data.split_count + randf() * 0.6)
		child.global_position = at + out * 8.0
		child.setup(data.split_into, _base_hp_mult, _target)
		child._knockback = out * 260.0


func _flash() -> void:
	if _flash_tween:
		_flash_tween.kill()
	_mat.set_shader_parameter(&"flash", 1.0)
	_flash_tween = create_tween()
	_flash_tween.tween_method(
		func(v: float) -> void: _mat.set_shader_parameter(&"flash", v), 1.0, 0.0, 0.1)
