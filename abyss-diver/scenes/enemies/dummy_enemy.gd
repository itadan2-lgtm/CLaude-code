# res://scenes/enemies/dummy_enemy.gd
# Test-only target: drifts toward the player, flashes when hit, returns to the
# pool at 0 HP. The real enemy_base comes in build step 2.
class_name DummyEnemy
extends Area2D

@export var max_hp: float = 30.0
@export var move_speed: float = 35.0
@export var contact_damage: float = 10.0
@export var xp: int = 1
@export var knockback: float = 6.0

var hp: float
var _alive := false
var _target: Node2D
var _flash_tween: Tween

@onready var _mat: ShaderMaterial = $Body.material


func _on_acquired() -> void:
	hp = max_hp
	_alive = true
	if _flash_tween:
		_flash_tween.kill()
	_mat.set_shader_parameter(&"flash", 0.0)


func is_alive() -> bool:
	return _alive


func _physics_process(delta: float) -> void:
	if not _alive:
		return
	if not is_instance_valid(_target):
		_target = get_tree().get_first_node_in_group(&"player") as Node2D
		if _target == null:
			return
	position += global_position.direction_to(_target.global_position) * move_speed * delta


func take_damage(amount: float, hit_direction: Vector2 = Vector2.ZERO) -> void:
	if not _alive:
		return
	hp -= amount
	position += hit_direction * knockback
	_flash()
	if hp <= 0.0:
		_alive = false
		EventBus.enemy_killed.emit(&"dummy", global_position, xp)
		PoolManager.release(self)


func _flash() -> void:
	if _flash_tween:
		_flash_tween.kill()
	_mat.set_shader_parameter(&"flash", 1.0)
	_flash_tween = create_tween()
	_flash_tween.tween_method(
		func(v: float) -> void: _mat.set_shader_parameter(&"flash", v), 1.0, 0.0, 0.1)
