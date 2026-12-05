# res://scenes/spawner/enemy_spawner.gd
# Reads the WaveTable for the current run time and keeps the water full.
# Also owns crowd separation: one spatial-hash pass per tick instead of physics bodies.
class_name EnemySpawner
extends Node

const CELL := 32.0

@export var wave_table: WaveTable
@export var enemy_scene: PackedScene
@export var director: RunDirector
@export var enemies_root: Node2D
@export var target: Node2D
@export var prewarm: int = 160
@export var below_bias: float = 0.65  ## share of spawns from below: we are descending
@export var separation_strength: float = 70.0

var _spawn_left: float = 0.5


func _ready() -> void:
	PoolManager.prewarm(enemy_scene, prewarm)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(target):
		return
	var step := wave_table.step_at(director.elapsed)
	var active := _active_enemies()
	_separate(active)
	_recycle_far(active)
	_spawn_left -= delta
	if _spawn_left > 0.0 or step == null:
		return
	_spawn_left = step.spawn_interval
	var room := step.max_alive - active.size()
	for i in mini(step.batch_size, room):
		_spawn(step)


func _active_enemies() -> Array[EnemyBase]:
	var out: Array[EnemyBase] = []
	for child in enemies_root.get_children():
		var e := child as EnemyBase
		if e and e.is_alive():
			out.append(e)
	return out


func _spawn(step: WaveStep) -> void:
	var e := PoolManager.acquire(enemy_scene, enemies_root) as EnemyBase
	e.global_position = _spawn_point()
	e.setup(step.pick_enemy(), step.hp_mult, target)


func _spawn_point() -> Vector2:
	# A ring just outside the visible area, weighted toward the bottom of the screen.
	var half := get_viewport().get_visible_rect().size * 0.5
	var radius := half.length() + 40.0
	var angle: float
	if randf() < below_bias:
		angle = randf_range(0.15 * PI, 0.85 * PI)  # +y is down
	else:
		angle = randf() * TAU
	return target.global_position + Vector2.from_angle(angle) * radius


func _recycle_far(active: Array[EnemyBase]) -> void:
	# Enemies left far behind reappear ahead instead of being lost.
	var limit := get_viewport().get_visible_rect().size.length() * 1.1
	for e in active:
		var offset := e.global_position - target.global_position
		if offset.length() > limit:
			e.global_position = target.global_position - offset.normalized() * limit * 0.55


func _separate(active: Array[EnemyBase]) -> void:
	var grid: Dictionary[Vector2i, Array] = {}
	for e in active:
		var c := Vector2i(floori(e.position.x / CELL), floori(e.position.y / CELL))
		if not grid.has(c):
			grid[c] = []
		grid[c].append(e)
	for e in active:
		var c := Vector2i(floori(e.position.x / CELL), floori(e.position.y / CELL))
		var push := Vector2.ZERO
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				var bucket: Array = grid.get(c + Vector2i(dx, dy), [])
				for other: EnemyBase in bucket:
					if other == e:
						continue
					var d := e.position - other.position
					var min_d := e.data.radius + other.data.radius
					var dist := d.length()
					if dist < min_d and dist > 0.01:
						push += d / dist * (min_d - dist) / min_d
		e.separation = push * separation_strength
