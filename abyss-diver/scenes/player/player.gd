# res://scenes/player/player.gd
# Movement, health and weapon slots. Knows nothing about UI or ads: the scene that
# owns the player feeds it a move vector with set_move_input().
class_name Player
extends CharacterBody2D

@export var move_speed: float = 220.0
@export var acceleration: float = 2400.0  ## px/s² toward the target speed
@export var friction: float = 3000.0  ## px/s² when there is no input; high = snappy
@export var max_hp: float = 100.0
@export var invulnerability_time: float = 0.6
@export var pickup_radius: float = 48.0
@export var starting_weapons: Array[PackedScene] = []

var hp: float
var _move_input := Vector2.ZERO
var _invuln_left: float = 0.0
var _dead := false
var _time_alive: float = 0.0
var _flash_tween: Tween

@onready var _body: Polygon2D = $Body
@onready var _hurtbox: Area2D = $Hurtbox
@onready var _pickup_shape: CollisionShape2D = $PickupRadius/CollisionShape2D
@onready var _weapons: Node2D = $Weapons
@onready var _camera: ShakeCamera = $Camera2D


func _ready() -> void:
	hp = max_hp
	(_pickup_shape.shape as CircleShape2D).radius = pickup_radius
	for scene in starting_weapons:
		add_weapon(scene.instantiate() as WeaponBase)


## Analog move vector, length 0..1. Connect a joystick's direction_changed here.
func set_move_input(direction: Vector2) -> void:
	_move_input = direction.limit_length(1.0)


func add_weapon(weapon: WeaponBase) -> void:
	_weapons.add_child(weapon)


func is_dead() -> bool:
	return _dead


func _physics_process(delta: float) -> void:
	if _dead:
		velocity = Vector2.ZERO
		return
	_time_alive += delta
	var input := _move_input
	if input == Vector2.ZERO:
		input = Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	if input != Vector2.ZERO:
		velocity = velocity.move_toward(input * move_speed, acceleration * delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, friction * delta)
	move_and_slide()

	if _invuln_left > 0.0:
		_invuln_left -= delta
		_body.modulate.a = 0.45 if fmod(_invuln_left, 0.12) < 0.06 else 1.0
		if _invuln_left <= 0.0:
			_body.modulate.a = 1.0
	else:
		_check_contact_damage()


func _check_contact_damage() -> void:
	# Polling overlaps (not area_entered) means standing inside a crowd keeps hurting.
	var worst: float = 0.0
	for area in _hurtbox.get_overlapping_areas():
		if &"contact_damage" in area:
			worst = maxf(worst, float(area.get(&"contact_damage")))
	if worst > 0.0:
		take_damage(worst)


func take_damage(amount: float) -> void:
	if _dead or _invuln_left > 0.0:
		return
	hp = maxf(hp - amount, 0.0)
	_invuln_left = invulnerability_time
	_flash()
	_camera.shake(6.0, 0.18)
	EventBus.player_damaged.emit(hp, max_hp)
	if hp <= 0.0:
		_die()


func revive() -> void:
	if not _dead:
		return
	_dead = false
	hp = max_hp
	_invuln_left = 2.0
	EventBus.player_damaged.emit(hp, max_hp)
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
