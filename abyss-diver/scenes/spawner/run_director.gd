# res://scenes/spawner/run_director.gd
# The run clock and the boss schedule. Time drives depth: 0 m at the start, max_depth_m
# at run_length, where the Leviathan wakes. Three Shell Titans break up the dive.
# Runs in game time, so the fast-forward button (GameSpeed) speeds the whole dive up.
class_name RunDirector
extends Node

const TITAN := preload("res://data/enemies/shell_titan.tres")
const LEVIATHAN := preload("res://scenes/bosses/leviathan.tscn")

@export var run_length: float = 1200.0  ## seconds (20 minutes; the fast-forward button halves it)
@export var max_depth_m: float = 500.0
@export var start_depth_m: float = 0.0
## The current dive's start, for HUD gauges (set from the trench at run start).
static var active_start_m: float = 0.0
@export var tick_interval: float = 0.25  ## how often depth is broadcast
## [seconds, hp multiplier] for each Shell Titan
@export var titan_schedule: Array[Vector2] = [Vector2(300, 1.0), Vector2(600, 2.4), Vector2(900, 4.2)]
@export var leviathan_crowd_keep: int = 40  ## regulars left when it surfaces
@export var warning_lead: float = 8.0  ## banner this many seconds before a boss
@export var elite_first: float = 45.0  ## seconds until the first elite
@export var elite_interval: float = 75.0
@export var spawner: EnemySpawner
@export var player: Node2D

var elapsed: float = 0.0
var leviathan: Leviathan
var _tick_left: float = 0.0
var _next_titan: int = 0
var _warned: Dictionary[int, bool] = {}
var _leviathan_due := true
var _bosses_alive: int = 0
var _next_elite: float = -1.0
var titan_hp_scale: float = 1.0
var boss: Dictionary = {}  ## TrenchCatalog boss entry, hp already scaled


func _ready() -> void:
	EventBus.boss_spawned.connect(func(_b: Node2D, _n: String) -> void:
		_bosses_alive += 1
		_update_crowd())
	EventBus.boss_defeated.connect(func(_id: StringName, _at: Vector2, _final: bool) -> void:
		_bosses_alive = maxi(_bosses_alive - 1, 0)
		_update_crowd())


func get_depth_m() -> float:
	return start_depth_m + minf(elapsed / run_length, 1.0) * (max_depth_m - start_depth_m)


func _physics_process(delta: float) -> void:
	elapsed += delta
	_tick_left -= delta
	if _tick_left <= 0.0:
		_tick_left = tick_interval
		EventBus.run_time_changed.emit(elapsed)
		EventBus.depth_changed.emit(get_depth_m(), max_depth_m)
	_schedule()


func _schedule() -> void:
	if _next_elite < 0.0:
		_next_elite = elite_first
	if elapsed >= _next_elite and _leviathan_due:
		_next_elite = maxf(_next_elite + elite_interval, elapsed + elite_interval * 0.5)
		var e := spawner.spawn_elite(elapsed) if spawner else null
		if e:
			EventBus.announce.emit("A GLOWING %s HUNTS YOU" % e.data.display_name.to_upper())
	if _next_titan < titan_schedule.size():
		var at := titan_schedule[_next_titan].x
		if elapsed >= at - warning_lead and not _warned.has(_next_titan):
			_warned[_next_titan] = true
			EventBus.announce.emit("SOMETHING HEAVY STIRS BELOW")
		if elapsed >= at:
			_spawn_titan(titan_schedule[_next_titan].y)
			_next_titan += 1
	if _leviathan_due and elapsed >= run_length - warning_lead and not _warned.has(-1):
		_warned[-1] = true
		EventBus.announce.emit("%s WAKES" % String(boss.get("name", "The Leviathan")).to_upper())
	if _leviathan_due and elapsed >= run_length:
		_leviathan_due = false
		_spawn_leviathan()


func _spawn_titan(hp_mult: float) -> void:
	if spawner == null or not is_instance_valid(player):
		return
	spawner.spawn_enemy(TITAN, hp_mult * titan_hp_scale, player.global_position + Vector2(randf_range(-120, 120), 560))


func _spawn_leviathan() -> void:
	if spawner == null or not is_instance_valid(player):
		return
	leviathan = LEVIATHAN.instantiate() as Leviathan
	if not boss.is_empty():
		leviathan.max_hp = boss["hp"]
		leviathan.display_name = boss["name"]
		leviathan.hide_tint = boss["hide"]
		leviathan.belly_tint = boss["belly"]
		leviathan.accent = boss["accent"]
		leviathan.damage_mult = boss["dmg"]
		leviathan.speed_mult = boss["speed"]
		leviathan.cruise_speed *= float(boss["speed"])
	leviathan.target = player
	leviathan.position = player.global_position + Vector2(0, 720)
	spawner.enemies_root.add_child(leviathan)
	spawner.thin_out(leviathan_crowd_keep)


func _update_crowd() -> void:
	# Fewer regulars while a boss is out, so the fight stays readable.
	if spawner:
		spawner.crowd_scale = 1.0 if _bosses_alive == 0 else (0.3 if is_instance_valid(leviathan) else 0.55)
