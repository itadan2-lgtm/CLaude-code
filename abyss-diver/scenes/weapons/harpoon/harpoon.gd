# res://scenes/weapons/harpoon/harpoon.gd
# Auto-aims a piercing bolt at the nearest enemy. Extra projectiles fan out evenly.
extends WeaponBase


func _try_fire() -> bool:
	var target := find_nearest_enemy()
	if target == null:
		return false
	var aim := global_position.direction_to(target.global_position)
	var count := data.get_projectile_count()
	var step := deg_to_rad(data.spread_degrees)
	var start := -step * (count - 1) * 0.5
	for i in count:
		spawn_projectile(aim.rotated(start + step * i))
	return true
