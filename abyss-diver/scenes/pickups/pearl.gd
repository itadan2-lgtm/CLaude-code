# res://scenes/pickups/pearl.gd
# XP pearl. Sits still and glimmers until the player's PickupRadius touches it, then
# accelerates into the diver and pays out through EventBus.xp_collected.
class_name Pearl
extends Area2D

const TIERS: Array[Dictionary] = [
	{"min": 1, "scale": 2.0, "tint": Color(0.85, 0.97, 1.0), "glow": Color(0.5, 0.85, 1.0, 0.5)},
	{"min": 5, "scale": 2.6, "tint": Color(0.75, 1.0, 0.8), "glow": Color(0.4, 1.0, 0.6, 0.6)},
	{"min": 25, "scale": 3.2, "tint": Color(1.0, 0.85, 0.45), "glow": Color(1.0, 0.75, 0.3, 0.7)},
]

var value: int = 1
var _target: Node2D
var _speed: float = 0.0
var _t: float = 0.0
var _active := false

@onready var _body: Sprite2D = $Body
@onready var _glow: Sprite2D = $Glow


func drop(at: Vector2, xp: int) -> void:
	global_position = at
	value = xp
	_target = null
	_speed = 0.0
	_t = randf() * TAU
	_active = true
	var tier: Dictionary = TIERS[0]
	for t in TIERS:
		if xp >= int(t["min"]):
			tier = t
	_body.scale = Vector2.ONE * float(tier["scale"])
	_body.modulate = tier["tint"]
	_glow.modulate = tier["glow"]


## Called by the player's PickupRadius.
func attract(target: Node2D) -> void:
	if _active and _target == null:
		_target = target
		_speed = -120.0  # tiny hop away first: the classic "snap in" feel


func _physics_process(delta: float) -> void:
	if not _active:
		return
	_t += delta
	_glow.scale = Vector2.ONE * (0.45 + 0.08 * sin(_t * 4.0))
	if _target == null or not is_instance_valid(_target):
		return
	_speed = minf(_speed + 1600.0 * delta, 900.0)
	var to := _target.global_position - global_position
	if to.length() < 14.0:
		_active = false
		EventBus.xp_collected.emit(value)
		PoolManager.release(self)
		return
	global_position += to.normalized() * _speed * delta
