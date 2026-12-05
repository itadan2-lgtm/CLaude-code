# res://resources/weapon_data.gd
class_name WeaponData
extends Resource

const MAX_LEVEL := 5

@export var id: StringName
@export var display_name: String
@export_range(1, MAX_LEVEL) var level: int = 1

@export_group("Base stats (level 1)")
@export var damage: float = 10.0
@export var cooldown: float = 1.0  ## seconds between shots
@export var projectile_speed: float = 600.0
@export var pierce: int = 0  ## extra enemies a projectile passes through
@export var attack_range: float = 360.0  ## `range` is a built-in function in GDScript
@export var projectile_count: int = 1
@export var spread_degrees: float = 8.0  ## angle between projectiles in a volley

@export_group("Per-level growth")
@export var damage_per_level: float = 4.0
@export var cooldown_mult_per_level: float = 0.9  ## multiplied once per level above 1
@export var pierce_at_levels: Array[int] = []
@export var extra_projectile_at_levels: Array[int] = []


func get_damage() -> float:
	return damage + damage_per_level * (level - 1)


func get_cooldown() -> float:
	return cooldown * pow(cooldown_mult_per_level, level - 1)


func get_pierce() -> int:
	return pierce + _count_reached(pierce_at_levels)


func get_projectile_count() -> int:
	return projectile_count + _count_reached(extra_projectile_at_levels)


func get_lifetime() -> float:
	return attack_range / maxf(projectile_speed, 1.0) * 1.25


func can_level_up() -> bool:
	return level < MAX_LEVEL


func _count_reached(levels: Array[int]) -> int:
	var n := 0
	for l in levels:
		if level >= l:
			n += 1
	return n
