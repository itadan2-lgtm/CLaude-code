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
var start_m: float = 0.0  ## the trench's first metre
var lamp_mult: float = 1.0  ## trench and pressure
var crush: float = 0.0  ## 0..1, the Hadal dark squeezing the lamp
var water_floor: float = 0.0  ## deeper trenches start past the sunlit caustics
var _current: float = 0.0


func _ready() -> void:
	EventBus.depth_changed.connect(func(d: float, m: float) -> void: _target = (d - start_m) / maxf(m - start_m, 1.0))
	_apply()


func _process(delta: float) -> void:
	_current = move_toward(_current, _target, delta * 0.08)
	_apply()


func _apply() -> void:
	var t := ease(_current, 0.8)
	canvas_modulate.color = surface_ambient.lerp(abyss_ambient, t)
	(water.material as ShaderMaterial).set_shader_parameter(&"depth", lerpf(water_floor, 1.0, _current))
	(vignette.material as ShaderMaterial).set_shader_parameter(&"strength", lerpf(0.45, 0.85, t))
	player.set_depth_light_factor(lerpf(1.0, lamp_at_bottom, t) * lamp_mult * (1.0 - 0.45 * crush))
