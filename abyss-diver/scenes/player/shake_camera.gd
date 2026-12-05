# res://scenes/player/shake_camera.gd
class_name ShakeCamera
extends Camera2D

var _intensity: float = 0.0
var _duration: float = 0.0
var _time_left: float = 0.0


## Shakes by up to `intensity` px, decaying to zero over `duration` s.
## A weaker shake never cuts a stronger one short.
func shake(intensity: float, duration: float) -> void:
	if intensity < _current_strength():
		return
	_intensity = intensity
	_duration = maxf(duration, 0.01)
	_time_left = _duration


func _process(delta: float) -> void:
	if _time_left <= 0.0:
		offset = Vector2.ZERO
		return
	_time_left = maxf(_time_left - delta, 0.0)
	var s := _current_strength()
	offset = Vector2(randf_range(-s, s), randf_range(-s, s))


func _current_strength() -> float:
	if _time_left <= 0.0:
		return 0.0
	var k := _time_left / _duration
	return _intensity * k * k  # quadratic falloff feels punchier than linear
