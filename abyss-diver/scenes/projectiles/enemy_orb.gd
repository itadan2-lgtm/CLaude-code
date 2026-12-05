# res://scenes/projectiles/enemy_orb.gd
# Slow violet orb spat by eels. The player's hurtbox reads contact_damage and calls
# consume() on touch. Pooled; expires after `lifetime`.
class_name EnemyOrb
extends Area2D

@export var lifetime: float = 4.0

var contact_damage: float = 0.0
var _velocity := Vector2.ZERO
var _life_left: float = 0.0
var _active := false
var _t: float = 0.0

@onready var _glow: Sprite2D = $Glow


func launch(from: Vector2, direction: Vector2, speed: float, damage: float) -> void:
	global_position = from
	_velocity = direction * speed
	contact_damage = damage
	_life_left = lifetime
	_active = true


func consume() -> void:
	if _active:
		_active = false
		PoolManager.release(self)


func _physics_process(delta: float) -> void:
	if not _active:
		return
	_t += delta
	position += _velocity * delta
	_glow.scale = Vector2.ONE * (0.6 + 0.1 * sin(_t * 12.0))
	_life_left -= delta
	if _life_left <= 0.0:
		consume()
