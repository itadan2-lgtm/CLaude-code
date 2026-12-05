# res://scenes/main/run.gd
# One dive. Composes the systems and wires the few connections between them:
# joystick -> player, kills -> pearls. Rules live in the systems themselves.
extends Node2D

const PEARL := preload("res://scenes/pickups/pearl.tscn")

@export var revive_delay: float = 1.5  ## temporary until the revive offer lands in step 4

@onready var _player: Player = $World/Player
@onready var _pickups: Node2D = $World/Pickups
@onready var _joystick: VirtualJoystick = $UIManager/VirtualJoystick
@onready var _hud: Control = $UIManager/HUD


func _ready() -> void:
	_joystick.direction_changed.connect(_player.set_move_input)
	EventBus.enemy_killed.connect(_on_enemy_killed)
	EventBus.player_died.connect(_on_player_died)
	PoolManager.prewarm(PEARL, 200)
	_hud.show_debug = OS.is_debug_build()


func _on_enemy_killed(_id: StringName, at: Vector2, xp: int) -> void:
	var pearl := PoolManager.acquire(PEARL, _pickups) as Pearl
	pearl.drop(at, xp)


func _on_player_died(_stats: Dictionary) -> void:
	await get_tree().create_timer(revive_delay).timeout
	_player.revive()


func _process(_delta: float) -> void:
	if _hud.show_debug:
		_hud.call(&"set_debug_text", "FPS %d  enemies %d" % [
			Engine.get_frames_per_second(), $World/Enemies.get_child_count()])
