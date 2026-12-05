# res://scenes/main/depth_ambience.gd
# Turns depth into mood: the world darkens, the diver's lamp shrinks (the signature
# mechanic: "lamp" upgrades fight this), surface light fades, the vignette closes in.
class_name DepthAmbience
extends Node

@export var canvas_modulate: CanvasModulate
@export var water: CanvasItem
@export var vignette: CanvasItem
@export var player: Player
@export var surface_ambient := Color(0.62, 0.74, 0.86)
@export var abyss_ambient := Color(0.1, 0.11, 0.2)
@export var lamp_at_bottom: float = 0.6  ## light radius multiplier at max depth

var _target: float = 0.0
var _current: float = 0.0


func _ready() -> void:
	EventBus.depth_changed.connect(func(d: float, m: float) -> void: _target = d / m)
	_apply()


func _process(delta: float) -> void:
	_current = move_toward(_current, _target, delta * 0.08)
	_apply()


func _apply() -> void:
	var t := ease(_current, 0.8)
	canvas_modulate.color = surface_ambient.lerp(abyss_ambient, t)
	(water.material as ShaderMaterial).set_shader_parameter(&"depth", _current)
	(vignette.material as ShaderMaterial).set_shader_parameter(&"strength", lerpf(0.45, 0.85, t))
	player.set_depth_light_factor(lerpf(1.0, lamp_at_bottom, t))
