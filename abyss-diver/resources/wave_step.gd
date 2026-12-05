# res://resources/wave_step.gd
## One phase of a WaveTable. Active from start_time until the next step's start_time.
class_name WaveStep
extends Resource

@export var start_time: float = 0.0  ## seconds into the run
@export var spawn_interval: float = 1.0  ## seconds between batches
@export var batch_size: int = 3
@export var max_alive: int = 60
@export var hp_mult: float = 1.0
@export var enemies: Array[EnemyData] = []
@export var weights: Array[float] = []  ## same length as enemies; missing = 1.0


func pick_enemy() -> EnemyData:
	var total := 0.0
	for i in enemies.size():
		total += _weight(i)
	var roll := randf() * total
	for i in enemies.size():
		roll -= _weight(i)
		if roll <= 0.0:
			return enemies[i]
	return enemies.back()


func _weight(i: int) -> float:
	return weights[i] if i < weights.size() else 1.0
