# res://autoload/game_speed.gd
# The fast-forward button's state. Owns Engine.time_scale so other effects
# (hit-stop, slow-mo) can multiply into it instead of fighting over it.
extends Node

const SPEEDS: Array[float] = [1.0, 2.0]

var speed: float = 1.0
var _effect_scale: float = 1.0  ## hit-stop etc. multiply in here


func toggle() -> void:
	var i := SPEEDS.find(speed)
	set_speed(SPEEDS[(i + 1) % SPEEDS.size()])


func set_speed(value: float) -> void:
	speed = value
	_apply()
	EventBus.game_speed_changed.emit(speed)


## For short effects like hit-stop: set_effect_scale(0.05), then back to 1.0.
func set_effect_scale(value: float) -> void:
	_effect_scale = value
	_apply()


func _apply() -> void:
	Engine.time_scale = speed * _effect_scale
