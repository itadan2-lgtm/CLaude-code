# res://scenes/fx/damage_number.gd
# Pooled floating number. Lives on the Numbers CanvasLayer (follows the camera but sits
# outside CanvasModulate), so it stays readable in the midnight zone. Crits are bigger,
# gold and pop with an overshoot.
class_name DamageNumber
extends Node2D

const FONT := preload("res://assets/fonts/Silkscreen-Regular.ttf")
const LIFE := 0.6

static var active_count: int = 0

var _text := ""
var _crit := false
var _t: float = 0.0
var _active := false
var _drift := Vector2.ZERO


func show_number(at: Vector2, amount: float, crit: bool) -> void:
	global_position = at + Vector2(randf_range(-8, 8), -10)
	_text = str(int(ceil(amount)))
	if crit:
		_text += "!"
	_crit = crit
	_t = 0.0
	_drift = Vector2(randf_range(-14, 14), -46 if crit else -34)
	if not _active:
		active_count += 1
	_active = true
	queue_redraw()


func _process(delta: float) -> void:
	if not _active:
		return
	_t += delta
	position += _drift * delta
	_drift.y += 40.0 * delta
	if _t >= LIFE:
		_active = false
		active_count -= 1
		PoolManager.release(self)
		return
	queue_redraw()


func _draw() -> void:
	if not _active:
		return
	var k := _t / LIFE
	var size := 22 if _crit else 13
	var pop := 1.0 + (0.6 * (1.0 - clampf(_t / 0.12, 0.0, 1.0)) if _crit else 0.0)
	var alpha := 1.0 - clampf((k - 0.6) / 0.4, 0.0, 1.0)
	var color := Color(1.0, 0.82, 0.35, alpha) if _crit else Color(0.92, 0.97, 1.0, alpha * 0.85)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * pop)
	var w := FONT.get_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string_outline(FONT, Vector2(-w * 0.5, 0), _text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(0.0, 0.02, 0.06, alpha))
	draw_string(FONT, Vector2(-w * 0.5, 0), _text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
