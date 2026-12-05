# res://scenes/enemies/enemy_base.gd
# One pooled scene for every regular enemy; EnemyData decides how it looks and moves.
# The spawner writes `separation` each physics tick so crowds spread instead of stacking.
class_name EnemyBase
extends Area2D

const BURST := preload("res://scenes/fx/death_burst.tscn")

var data: EnemyData
var hp: float
var contact_damage: float = 0.0  ## read by the player's hurtbox
var separation := Vector2.ZERO
var _alive := false
var _target: Node2D
var _knockback := Vector2.ZERO
var _anim_time: float = 0.0
var _flash_tween: Tween

@onready var _body: Sprite2D = $Body
@onready var _glow: Sprite2D = $Glow
@onready var _shape: CircleShape2D = $CollisionShape2D.shape
@onready var _mat: ShaderMaterial = _body.material


## Call right after PoolManager.acquire().
func setup(enemy: EnemyData, hp_mult: float, target: Node2D) -> void:
	data = enemy
	hp = enemy.max_hp * hp_mult
	contact_damage = enemy.contact_damage
	_target = target
	_knockback = Vector2.ZERO
	separation = Vector2.ZERO
	_anim_time = randf() * 10.0
	_shape.radius = enemy.radius
	_body.texture = enemy.texture
	_body.hframes = enemy.hframes
	_body.frame = 0
	_body.scale = Vector2.ONE * enemy.sprite_scale
	_glow.modulate = enemy.glow_color
	_glow.scale = Vector2.ONE * (enemy.glow_size / float(_glow.texture.get_width()))
	_alive = true


func _on_acquired() -> void:
	if _flash_tween:
		_flash_tween.kill()
	_mat.set_shader_parameter(&"flash", 0.0)


func is_alive() -> bool:
	return _alive


func _physics_process(delta: float) -> void:
	if not _alive or not is_instance_valid(_target):
		return
	var dir := global_position.direction_to(_target.global_position)
	var push := separation + _knockback
	position += (dir * data.move_speed + push) * delta
	_knockback = _knockback.move_toward(Vector2.ZERO, 900.0 * delta)
	_animate(delta, dir)


func _animate(delta: float, dir: Vector2) -> void:
	_anim_time += delta
	if data.hframes > 1:
		_body.frame = int(_anim_time * data.anim_fps) % data.hframes
	if absf(dir.x) > 0.2:
		_body.flip_h = dir.x < 0.0
	if data.bob_amount > 0.0:
		var s := sin(_anim_time * 6.0) * data.bob_amount
		_body.scale = Vector2(data.sprite_scale * (1.0 + s), data.sprite_scale * (1.0 - s))
	# bioluminescence breathes
	_glow.modulate.a = data.glow_color.a * (0.8 + 0.2 * sin(_anim_time * 3.0))


func take_damage(amount: float, hit_direction: Vector2 = Vector2.ZERO) -> void:
	if not _alive:
		return
	hp -= amount
	_knockback += hit_direction * 220.0 * (1.0 - data.knockback_resist)
	_flash()
	if hp <= 0.0:
		_die()


func _die() -> void:
	_alive = false
	var fx_root := get_tree().get_first_node_in_group(&"fx_root")
	if fx_root:
		var burst := PoolManager.acquire(BURST, fx_root) as DeathBurst
		burst.play(global_position, data.death_color, data.sprite_scale * 6.0)
	EventBus.enemy_killed.emit(data.id, global_position, data.xp)
	PoolManager.release(self)


func _flash() -> void:
	if _flash_tween:
		_flash_tween.kill()
	_mat.set_shader_parameter(&"flash", 1.0)
	_flash_tween = create_tween()
	_flash_tween.tween_method(
		func(v: float) -> void: _mat.set_shader_parameter(&"flash", v), 1.0, 0.0, 0.1)
