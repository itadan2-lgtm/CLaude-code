# res://scenes/weapons/harpoon/harpoon.gd
# Auto-aims a piercing bolt at the nearest enemy. Extra projectiles fan out evenly.
# Railgun Harpoon (rail = true): an instant beam through the whole screen instead.
extends WeaponBase

@export var rail := false
@export var beam_length: float = 1100.0
@export var beam_width: float = 18.0


func _try_fire() -> bool:
	var target := find_nearest_enemy()
	if target == null:
		return false
	var aim := global_position.direction_to(target.global_position)
	if rail:
		var beam := RailBeam.new()
		var root := get_tree().get_first_node_in_group(PROJECTILE_ROOT_GROUP)
		(root if root else get_tree().current_scene).add_child(beam)
		beam.fire(global_position, aim, beam_length, beam_width * get_area_mult(), get_damage())
		if player:
			player.get_node(^"Camera2D").call(&"shake", 5.0, 0.15)
		return true
	var count := data.get_projectile_count()
	var step := deg_to_rad(data.spread_degrees)
	var start := -step * (count - 1) * 0.5
	for i in count:
		spawn_projectile(aim.rotated(start + step * i))
	return true
