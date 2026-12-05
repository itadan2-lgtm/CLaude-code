# res://scenes/main/test_arena.gd
# Build-step-1 sandbox. This scene is the only place the joystick and the player
# meet: it wires one signal between them, so neither knows about the other.
extends Node2D

const DUMMY := preload("res://scenes/enemies/dummy_enemy.tscn")
const PROJECTILE := preload("res://scenes/projectiles/projectile.tscn")

@export var dummy_count: int = 30
@export var spawn_radius_min: float = 220.0
@export var spawn_radius_max: float = 420.0
@export var revive_delay: float = 1.5

@onready var _player: Player = $World/Player
@onready var _enemies: Node2D = $World/Enemies
@onready var _joystick: VirtualJoystick = $UIManager/VirtualJoystick
@onready var _debug: Label = $UIManager/DebugLabel

var _kills: int = 0


func _ready() -> void:
	_joystick.direction_changed.connect(_player.set_move_input)
	EventBus.enemy_killed.connect(_on_enemy_killed)
	EventBus.player_died.connect(_on_player_died)
	PoolManager.prewarm(DUMMY, dummy_count + 10)
	for i in dummy_count:
		_spawn_dummy()


func _spawn_dummy() -> void:
	var dummy := PoolManager.acquire(DUMMY, _enemies) as Node2D
	var angle := randf() * TAU
	var dist := randf_range(spawn_radius_min, spawn_radius_max)
	dummy.global_position = _player.global_position + Vector2.from_angle(angle) * dist


func _on_enemy_killed(_id: StringName, _at: Vector2, _xp: int) -> void:
	_kills += 1
	_spawn_dummy.call_deferred()  # keep the arena at dummy_count


func _on_player_died(_stats: Dictionary) -> void:
	await get_tree().create_timer(revive_delay).timeout
	_player.revive()


func _process(_delta: float) -> void:
	_debug.text = "FPS %d\nProjectiles %d active / %d pooled\nDummies %d active / %d pooled\nHP %d / %d   Kills %d\nMove %s" % [
		Engine.get_frames_per_second(),
		PoolManager.get_active_count(PROJECTILE), PoolManager.get_pool_size(PROJECTILE),
		PoolManager.get_active_count(DUMMY), PoolManager.get_pool_size(DUMMY),
		_player.hp, _player.max_hp, _kills,
		_joystick.get_direction().snapped(Vector2(0.01, 0.01)),
	]
