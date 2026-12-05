# res://scenes/spawner/run_director.gd
# The run clock. Time drives depth: 0 m at the start, max_depth_m at run_length.
# Mini-bosses and the Leviathan get scheduled here in build step 4.
# Runs in game time, so the fast-forward button (GameSpeed) speeds the whole dive up.
class_name RunDirector
extends Node

@export var run_length: float = 1200.0  ## seconds (20 minutes; the fast-forward button halves it)
@export var max_depth_m: float = 500.0
@export var tick_interval: float = 0.25  ## how often depth is broadcast

var elapsed: float = 0.0
var _tick_left: float = 0.0


func get_depth_m() -> float:
	return minf(elapsed / run_length, 1.0) * max_depth_m


func _physics_process(delta: float) -> void:
	elapsed += delta
	_tick_left -= delta
	if _tick_left <= 0.0:
		_tick_left = tick_interval
		EventBus.run_time_changed.emit(elapsed)
		EventBus.depth_changed.emit(get_depth_m(), max_depth_m)
