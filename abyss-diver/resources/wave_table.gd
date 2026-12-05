# res://resources/wave_table.gd
## The whole run's escalation, tuned in one .tres file.
class_name WaveTable
extends Resource

@export var steps: Array[WaveStep] = []  ## sorted by start_time


func step_at(seconds: float) -> WaveStep:
	var current: WaveStep = steps[0] if not steps.is_empty() else null
	for s in steps:
		if s.start_time <= seconds:
			current = s
	return current
