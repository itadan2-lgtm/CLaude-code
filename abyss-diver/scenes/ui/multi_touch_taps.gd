# res://scenes/ui/multi_touch_taps.gd
# Godot turns only the FIRST finger on the screen into mouse clicks, so while a thumb is
# still resting on the joystick, a tap from another finger never reaches a button and a
# paused draft (level-up, chest, organ graft) looks frozen. This node watches the other
# fingers and presses the topmost visible button under a short tap itself.
class_name MultiTouchTaps
extends Node

const MAX_SLIDE := 24.0  ## px a finger may drift and still count as a tap

var ui_root: Node
var _down: Dictionary = {}  # touch index -> press position


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _input(event: InputEvent) -> void:
	if not event is InputEventScreenTouch:
		return
	var t := event as InputEventScreenTouch
	if t.index == 0:
		return  # the first finger is already a mouse click
	if t.pressed:
		_down[t.index] = t.position
	elif _down.has(t.index):
		var start: Vector2 = _down[t.index]
		_down.erase(t.index)
		if start.distance_to(t.position) <= MAX_SLIDE:
			var b := _button_at(ui_root, t.position)
			if b:
				b.pressed.emit()
				get_viewport().set_input_as_handled()


## The last (topmost) visible, enabled button under the point.
func _button_at(n: Node, pt: Vector2) -> Button:
	if n == null:
		return null
	if n is CanvasItem and not (n as CanvasItem).is_visible_in_tree():
		return null
	var found: Button = null
	if n is Button and not (n as Button).disabled and (n as Button).get_global_rect().has_point(pt):
		found = n
	for c in n.get_children():
		var hit := _button_at(c, pt)
		if hit:
			found = hit
	return found
