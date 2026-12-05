# res://scenes/fx/death_burst.gd
# Pooled one-shot spark burst in the enemy's glow colour. Unshaded, so it lights up the dark.
class_name DeathBurst
extends CPUParticles2D


func _ready() -> void:
	finished.connect(func() -> void: PoolManager.release(self))


func play(at: Vector2, tint: Color, radius: float) -> void:
	global_position = at
	color = tint
	emission_sphere_radius = radius * 0.3
	restart()
