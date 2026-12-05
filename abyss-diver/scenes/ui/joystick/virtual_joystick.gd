# res://scenes/ui/joystick/virtual_joystick.gd
# Floating joystick: appears where a thumb first lands in the lower part of the
# screen, follows one touch index, and emits an analog direction (length 0..1).
# Mouse works on desktop through Project Settings > Input Devices >
# Pointing > Emulate Touch From Mouse (already on in project.godot).
class_name VirtualJoystick
extends Control

signal direction_changed(direction: Vector2)

@export var dead_zone: float = 10.0  ## px before any output
@export var max_radius: float = 70.0  ## px; knob clamps here, output reaches 1.0
@export_range(0.0, 1.0) var active_area_top: float = 0.3  ## touches above this fraction are ignored
@export var base_color := Color(1, 1, 1, 0.12)
@export var ring_color := Color(1, 1, 1, 0.35)
@export var knob_color := Color(0.6, 0.95, 1, 0.75)
@export var knob_radius: float = 24.0

var _touch_index: int = -1
var _origin := Vector2.ZERO
var _knob_offset := Vector2.ZERO
var _output := Vector2.ZERO


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE  # never blocks buttons underneath


func get_direction() -> Vector2:
	return _output


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		var pos := (make_input_local(touch) as InputEventScreenTouch).position
		if touch.pressed and _touch_index == -1 and pos.y >= size.y * active_area_top:
			_touch_index = touch.index
			_origin = pos
			_set_knob(Vector2.ZERO)
		elif not touch.pressed and touch.index == _touch_index:
			_release()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _touch_index:
			var pos := (make_input_local(drag) as InputEventScreenDrag).position
			_set_knob(pos - _origin)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		_release()


func _set_knob(offset: Vector2) -> void:
	_knob_offset = offset.limit_length(max_radius)
	var length := offset.length()
	var strength := 0.0
	if length > dead_zone:
		strength = clampf((length - dead_zone) / (max_radius - dead_zone), 0.0, 1.0)
	_emit(offset.normalized() * strength if strength > 0.0 else Vector2.ZERO)
	queue_redraw()


func _release() -> void:
	if _touch_index == -1:
		return
	_touch_index = -1
	_knob_offset = Vector2.ZERO
	_emit(Vector2.ZERO)
	queue_redraw()


func _emit(direction: Vector2) -> void:
	if direction.is_equal_approx(_output):
		return
	_output = direction
	direction_changed.emit(_output)


func _draw() -> void:
	if _touch_index == -1:
		return
	draw_circle(_origin, max_radius, base_color)
	draw_arc(_origin, max_radius, 0.0, TAU, 48, ring_color, 2.0, true)
	draw_circle(_origin + _knob_offset, knob_radius, knob_color)
