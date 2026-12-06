# res://scenes/weapons/weapon_base.gd
# Auto-firing weapon. Counts down its cooldown, then fires as soon as a target is
# in range (it holds a ready shot instead of wasting it on empty water).
class_name WeaponBase
extends Node2D

const ENEMY_GROUP := &"enemies"
const PROJECTILE_ROOT_GROUP := &"projectile_root"

@export var data: WeaponData
@export var projectile_scene: PackedScene
@export var prewarm_projectiles: int = 64

var player: Player  ## set by Player.add_weapon; stats scale damage and fire rate
var _cooldown_left: float = 0.0


func _ready() -> void:
	assert(data != null, "%s has no WeaponData" % name)
	data = data.duplicate()  # each instance levels up on its own copy
	if projectile_scene:
		PoolManager.prewarm(projectile_scene, prewarm_projectiles)


func _physics_process(delta: float) -> void:
	_cooldown_left -= delta
	if _cooldown_left <= 0.0 and _try_fire():
		_cooldown_left = get_cooldown()
		var sound := fire_sound()
		if sound != &"":
			Sfx.play(sound)


## Override for a custom sound; blades and vortices hum along silently.
func fire_sound() -> StringName:
	var id := String(data.id)
	if id.begins_with("railgun"):
		return &"rail"
	if id.contains("sonar") or id.contains("choir"):
		return &"sonar"
	if id.contains("harpoon"):
		return &"shot"
	return &""


func get_damage() -> float:
	return data.get_damage() * (1.0 + (player.get_stat(&"might") if player else 0.0))


func get_cooldown() -> float:
	return data.get_cooldown() / (1.0 + (player.get_stat(&"haste") if player else 0.0))


func get_area_mult() -> float:
	return 1.0 + (player.get_stat(&"area") if player else 0.0)


func level_up() -> void:
	if data.can_level_up():
		data.level += 1


## Override. Return true if a shot was fired, which restarts the cooldown.
func _try_fire() -> bool:
	return false


func find_nearest_enemy() -> Node2D:
	var best: Node2D = null
	var best_d2 := data.attack_range * data.attack_range
	var from := global_position
	for node in get_tree().get_nodes_in_group(ENEMY_GROUP):
		var enemy := node as Node2D
		if enemy == null or not enemy.is_visible_in_tree():
			continue
		if enemy.has_method(&"is_alive") and not enemy.call(&"is_alive"):
			continue
		var d2 := from.distance_squared_to(enemy.global_position)
		if d2 < best_d2:
			best_d2 = d2
			best = enemy
	return best


func spawn_projectile(direction: Vector2) -> Projectile:
	var root := get_tree().get_first_node_in_group(PROJECTILE_ROOT_GROUP)
	if root == null:
		root = get_tree().current_scene
	var p := PoolManager.acquire(projectile_scene, root) as Projectile
	p.launch(global_position, direction, data.projectile_speed, get_damage(),
		data.get_pierce(), data.get_lifetime())
	return p
