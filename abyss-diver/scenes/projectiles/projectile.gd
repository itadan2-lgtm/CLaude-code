# res://scenes/projectiles/projectile.gd
# Pooled straight-line projectile. Hits each enemy at most once, passes through
# `pierce` extra enemies, and returns to the pool on expiry or when pierce runs out.
class_name Projectile
extends Area2D

var _velocity := Vector2.ZERO
var _damage: float = 0.0
var _pierce_left: int = 0
var _life_left: float = 0.0
var _active := false
var _already_hit: Dictionary[int, bool] = {}
var tag: StringName = &""  ## Combat.source for this projectile's hits (graft shards)


func _ready() -> void:
	area_entered.connect(_on_area_entered)


func launch(from: Vector2, direction: Vector2, speed: float, damage: float,
		pierce: int, lifetime: float) -> void:
	global_position = from
	rotation = direction.angle()
	_velocity = direction.normalized() * speed
	_damage = damage
	_pierce_left = pierce
	_life_left = lifetime
	_already_hit.clear()
	_active = true
	set_deferred(&"monitoring", true)


func _on_released() -> void:
	_active = false
	tag = &""
	modulate = Color.WHITE
	set_deferred(&"monitoring", false)


func _physics_process(delta: float) -> void:
	if not _active:
		return
	position += _velocity * delta
	_life_left -= delta
	if _life_left <= 0.0:
		PoolManager.release(self)


func _on_area_entered(area: Area2D) -> void:
	if not _active or not area.has_method(&"take_damage"):
		return
	var id := area.get_instance_id()
	if _already_hit.has(id):
		return
	_already_hit[id] = true
	var prev := Combat.source
	Combat.source = tag
	area.call(&"take_damage", _damage, _velocity.normalized())
	Combat.source = prev
	_pierce_left -= 1
	if _pierce_left < 0:
		PoolManager.release(self)
