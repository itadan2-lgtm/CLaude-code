# res://autoload/game_speed.gd
# The fast-forward button's state. Owns Engine.time_scale so other effects
# (hit-stop, slow-mo) can multiply into it instead of fighting over it.
extends Node


const SPEEDS: Array[float] = [1.0, 2.0]

var speed: float = 1.0
var _effect_scale: float = 1.0  ## hit-stop etc. multiply in here


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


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


# --- Hit-stop ---------------------------------------------------------------------
# A few frames of near-freeze on big moments (crits, boss hits, boss deaths). Measured
# in real time, so it lasts the same at 1x and 2x. A weaker stop never cuts a stronger
# one short, and a short cooldown keeps a crit storm from turning into a slideshow.

const STOP_SCALE := 0.05
const STOP_COOLDOWN := 0.25

var _stop_until: float = 0.0
var _stop_ready_at: float = 0.0


func hit_stop(duration: float, ignore_cooldown := false) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if not ignore_cooldown and now < _stop_ready_at:
		return
	_stop_until = maxf(_stop_until, now + duration)
	_stop_ready_at = _stop_until + STOP_COOLDOWN
	set_effect_scale(STOP_SCALE)


func _process(_delta: float) -> void:
	if _effect_scale < 1.0 and Time.get_ticks_msec() / 1000.0 >= _stop_until:
		set_effect_scale(1.0)
