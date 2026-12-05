# res://scenes/weapons/sonar/sonar_ping.gd
# Sonar Ping: a ring expands from the diver and knocks enemies back.
# Shockwave Choir (evolved data): three stacked rings, wider and harder.
extends WeaponBase

@export var ring_spacing: float = 0.15  ## seconds between stacked rings
@export var ring_color := Color("FFE9A8")


func _try_fire() -> bool:
	if find_nearest_enemy() == null:
		return false
	for i in data.get_projectile_count():
		if i == 0:
			_ring(i)
		else:
			get_tree().create_timer(ring_spacing * i, false).timeout.connect(_ring.bind(i))
	if player:
		player.get_node(^"Camera2D").call(&"shake", 2.0 + data.get_projectile_count(), 0.12)
	return true


func _ring(index: int) -> void:
	var ring := SonarRing.new()
	ring.damage = get_damage()
	ring.max_radius = data.attack_range * get_area_mult() * (1.0 + 0.15 * index)
	ring.speed = data.projectile_speed
	ring.thickness = 6.0 + 2.0 * index
	ring.color = ring_color
	add_child(ring)
