# res://scenes/player/player.gd
# Movement, health, stats and weapon slots. Knows nothing about UI or ads: the scene
# that owns the player feeds it a move vector with set_move_input().
class_name Player
extends CharacterBody2D

signal stats_changed()

@export var move_speed: float = 220.0
@export var acceleration: float = 2400.0  ## px/s² toward the target speed
@export var friction: float = 3000.0  ## px/s² when there is no input; high = snappy
@export var max_hp: float = 100.0
@export var invulnerability_time: float = 0.6
@export var pickup_radius: float = 56.0
@export var light_radius: float = 300.0  ## px lit around the diver at the surface
@export var starting_weapons: Array[PackedScene] = []
## Read SaveData's loadout (hub upgrades, gear, chosen diver). Off in test arenas.
@export var use_meta_loadout := true

## Upgrade bonuses, all starting at 0. Read through the helpers below.
var stats: Dictionary[StringName, float] = {
	&"might": 0.0,   # +damage fraction
	&"haste": 0.0,   # +fire-rate fraction
	&"swim": 0.0,    # +move speed fraction
	&"magnet": 0.0,  # +pickup radius fraction
	&"hull": 0.0,    # +max HP (flat)
	&"lamp": 0.0,    # +light radius fraction
	&"area": 0.0,    # +weapon area fraction (Echo Chamber)
}

var hp: float
var _move_input := Vector2.ZERO
var _invuln_left: float = 0.0
var _dead := false
var _time_alive: float = 0.0
var _flash_tween: Tween
var _depth_light_factor: float = 1.0
var _swim_phase: float = 0.0
## Px/s added on top of swimming (trench currents). Doesn't build up velocity.
var external_push := Vector2.ZERO

@onready var _body: Sprite2D = $Body
@onready var _hurtbox: Area2D = $Hurtbox
@onready var _pickup_shape: CollisionShape2D = $PickupRadius/CollisionShape2D
@onready var _weapons: Node2D = $Weapons
@onready var _camera: ShakeCamera = $Camera2D
@onready var _lamp: PointLight2D = $Lamp
@onready var _lamp_tex_size: float = float(_lamp.texture.get_width())
@onready var _lamp_haze: Sprite2D = $LampHaze


func _ready() -> void:
	if use_meta_loadout:
		_apply_loadout(SaveData.loadout())
	hp = get_max_hp()
	_apply_stats()
	$PickupRadius.area_entered.connect(_on_pickup_entered)
	_apply_stats.call_deferred()  # re-announce HP once the HUD has connected
	for scene in starting_weapons:
		add_weapon(scene.instantiate() as WeaponBase)


func _apply_loadout(lo: Dictionary) -> void:
	starting_weapons = [load(lo["weapon"]) as PackedScene]
	_body.self_modulate = lo["tint"]
	for stat in lo["stats"]:
		stats[stat] = stats.get(stat, 0.0) + float(lo["stats"][stat])


## Analog move vector, length 0..1. Connect a joystick's direction_changed here.
func set_move_input(direction: Vector2) -> void:
	_move_input = direction.limit_length(1.0)


func add_weapon(weapon: WeaponBase) -> void:
	weapon.player = self
	_weapons.add_child(weapon)


func remove_weapon(weapon_id: StringName) -> void:
	var w := get_weapon(weapon_id)
	if w:
		_weapons.remove_child(w)
		w.queue_free()


func get_weapon(weapon_id: StringName) -> WeaponBase:
	for w in _weapons.get_children():
		if w is WeaponBase and (w as WeaponBase).data.id == weapon_id:
			return w
	return null


func add_stat(stat: StringName, amount: float) -> void:
	stats[stat] = stats.get(stat, 0.0) + amount
	if stat == &"hull":
		hp += amount  # new hull plating arrives full
	_apply_stats()


func get_stat(stat: StringName) -> float:
	return stats.get(stat, 0.0)


func get_max_hp() -> float:
	return max_hp + get_stat(&"hull")


## Called by the run's ambience as the dive gets deeper (1.0 at the surface).
func set_depth_light_factor(factor: float) -> void:
	_depth_light_factor = factor
	_apply_light()


func is_dead() -> bool:
	return _dead


func _apply_stats() -> void:
	(_pickup_shape.shape as CircleShape2D).radius = pickup_radius * (1.0 + get_stat(&"magnet"))
	_apply_light()
	EventBus.player_damaged.emit(hp, get_max_hp())
	stats_changed.emit()


func _apply_light() -> void:
	var radius := light_radius * (1.0 + get_stat(&"lamp")) * _depth_light_factor
	_lamp.texture_scale = radius * 2.0 / _lamp_tex_size
	_lamp_haze.scale = Vector2.ONE * (radius * 1.6 / float(_lamp_haze.texture.get_width()))


func _on_pickup_entered(area: Area2D) -> void:
	if area.has_method(&"attract"):
		area.call(&"attract", self)


func _physics_process(delta: float) -> void:
	if _dead:
		velocity = Vector2.ZERO
		return
	_time_alive += delta
	var input := _move_input
	if input == Vector2.ZERO:
		input = Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	var speed := move_speed * (1.0 + get_stat(&"swim"))
	if input != Vector2.ZERO:
		velocity = velocity.move_toward(input * speed, acceleration * delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, friction * delta)
	var own := velocity
	velocity += external_push
	move_and_slide()
	velocity = own
	_animate_swim(delta)

	if _invuln_left > 0.0:
		_invuln_left -= delta
		_body.modulate.a = 0.45 if fmod(_invuln_left, 0.12) < 0.06 else 1.0
		if _invuln_left <= 0.0:
			_body.modulate.a = 1.0
	_check_contact_damage()


func _animate_swim(delta: float) -> void:
	if absf(velocity.x) > 10.0:
		_body.flip_h = velocity.x < 0.0
	var moving := velocity.length() / maxf(move_speed, 1.0)
	_swim_phase += delta * (3.0 + 7.0 * moving)
	_body.position.y = sin(_swim_phase) * (1.0 + 1.5 * moving)
	_body.rotation = clampf(velocity.x / 900.0, -0.25, 0.25)


func _check_contact_damage() -> void:
	# Polling overlaps (not area_entered) means standing inside a crowd keeps hurting.
	# Shots (anything with consume()) pop on touch even during i-frames.
	var worst: float = 0.0
	for area in _hurtbox.get_overlapping_areas():
		if &"contact_damage" in area:
			worst = maxf(worst, float(area.get(&"contact_damage")))
		if area.has_method(&"consume"):
			area.call(&"consume")
	if worst > 0.0 and _invuln_left <= 0.0:
		take_damage(worst)


func take_damage(amount: float) -> void:
	if _dead or _invuln_left > 0.0:
		return
	hp = maxf(hp - amount, 0.0)
	_invuln_left = invulnerability_time
	EventBus.player_hurt.emit(amount)
	_flash()
	_camera.shake(6.0, 0.18)
	Sfx.play(&"hurt")
	GameSpeed.hit_stop(0.05, true)
	EventBus.player_damaged.emit(hp, get_max_hp())
	if hp <= 0.0:
		_die()


func heal(amount: float) -> void:
	hp = minf(hp + amount, get_max_hp())
	EventBus.player_damaged.emit(hp, get_max_hp())


func revive() -> void:
	if not _dead:
		return
	_dead = false
	hp = get_max_hp()
	_invuln_left = 2.0
	EventBus.player_damaged.emit(hp, get_max_hp())
	EventBus.player_revived.emit()


func _die() -> void:
	_dead = true
	_body.modulate.a = 1.0
	_camera.shake(14.0, 0.4)
	EventBus.player_died.emit({"time_alive": _time_alive})


func _flash() -> void:
	var mat := _body.material as ShaderMaterial
	if _flash_tween:
		_flash_tween.kill()
	mat.set_shader_parameter(&"flash", 1.0)
	_flash_tween = create_tween()
	_flash_tween.tween_method(
		func(v: float) -> void: mat.set_shader_parameter(&"flash", v), 1.0, 0.0, 0.15)
