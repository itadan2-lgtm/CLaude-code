# res://scenes/main/run.gd
# One dive. Composes the systems and wires the few connections between them:
# joystick -> player, kills -> pearls, titans -> chests, death -> revive offer -> results.
# Rules live in the systems themselves.
extends Node2D

const PEARL := preload("res://scenes/pickups/pearl.tscn")
const BURST := preload("res://scenes/fx/death_burst.tscn")

@export var death_pause: float = 0.9  ## seconds to watch the diver sink before the offer
@export var victory_pause: float = 3.0  ## let the Leviathan's death play out

@onready var _player: Player = $World/Player
@onready var _pickups: Node2D = $World/Pickups
@onready var _enemies: Node2D = $World/Enemies
@onready var _joystick: VirtualJoystick = $UIManager/VirtualJoystick
@onready var _hud: Control = $UIManager/HUD
@onready var _director: RunDirector = $RunDirector
@onready var _levels: LevelSystem = $LevelSystem

var _kills: int = 0
var _titans: int = 0
var _ended := false
var _elites: int = 0
var grafts: GraftSystem
var cfg: Dictionary  ## TrenchCatalog.config for this dive


func _ready() -> void:
	_apply_trench()
	Monetization.reset_run()
	_joystick.direction_changed.connect(_player.set_move_input)
	EventBus.enemy_killed.connect(_on_enemy_killed)
	EventBus.player_died.connect(_on_player_died)
	EventBus.revive_answered.connect(_on_revive_answered)
	EventBus.boss_defeated.connect(_on_boss_defeated)
	EventBus.elite_killed.connect(_on_elite_killed)
	grafts = GraftSystem.new()
	grafts.name = "GraftSystem"
	grafts.player = _player
	grafts.levels = _levels
	add_child(grafts)
	var panel := preload("res://scenes/ui/graft/graft_panel.gd").new()
	panel.name = "GraftPanel"
	panel.setup(grafts)
	$UIManager.add_child(panel)
	$UIManager.move_child(panel, $UIManager/RevivePanel.get_index())
	var taps := MultiTouchTaps.new()
	taps.ui_root = $UIManager
	add_child(taps)
	PoolManager.prewarm(PEARL, 200)
	PoolManager.prewarm(preload("res://scenes/fx/damage_number.tscn"), 60)
	EventBus.xp_collected.connect(func(_a: int) -> void: Sfx.play_pearl())
	EventBus.player_leveled_up.connect(func(_l: int) -> void: Sfx.play(&"levelup"))
	EventBus.announce.connect(func(_t: String) -> void: Sfx.play(&"warning"))
	Sfx.play_ambient(-12.0)
	_hud.show_debug = OS.is_debug_build()


func _on_enemy_killed(_id: StringName, at: Vector2, xp: int) -> void:
	_kills += 1
	Sfx.play(&"kill")
	# Deferred: kills arrive from physics callbacks, where a pool miss can't add an Area2D.
	_drop_pearl.call_deferred(at, xp)


func _drop_pearl(at: Vector2, xp: int) -> void:
	var pearl := PoolManager.acquire(PEARL, _pickups) as Pearl
	pearl.drop(at, xp)


## Trench + pressure: waves, toughness, hazards, depth band, light, the Leviathan.
func _apply_trench() -> void:
	var id := SaveData.trench if SaveData.trench_unlocked(SaveData.trench) else &"shelf"
	cfg = TrenchCatalog.config(id, SaveData.pressure_for(id))
	var t: Dictionary = cfg["trench"]
	var spawner: EnemySpawner = $EnemySpawner
	spawner.wave_table = TrenchCatalog.wave_table(spawner.wave_table, t, cfg["hp"], cfg["density"])
	EnemyBase.damage_scale = cfg["dmg"]
	EnemyBase.speed_scale = cfg["speed"]
	_director.start_depth_m = t["start"]
	_director.max_depth_m = t["end"]
	RunDirector.active_start_m = t["start"]
	_director.elite_interval = float(cfg["elite_every"]) * SaveData.elite_rate_mult()
	_director.titan_hp_scale = float(t["hp"]) * float(cfg["hp"]) * float(cfg["titan"])
	var boss: Dictionary = t["boss"].duplicate()
	boss["hp"] = float(boss["hp"]) * float(cfg["boss_hp"])
	_director.boss = boss
	var amb: DepthAmbience = $DepthAmbience
	amb.start_m = t["start"]
	amb.surface_ambient = t["surface"]
	amb.abyss_ambient = t["abyss"]
	amb.lamp_mult = cfg["lamp"]
	if t.has("water"):
		var mat := ($World/Backdrop/Water as CanvasItem).material as ShaderMaterial
		mat.set_shader_parameter(&"shallow", t["water"][0])
		mat.set_shader_parameter(&"mid", t["water"][1])
		mat.set_shader_parameter(&"deep", t["water"][2])
		amb.water_floor = 0.36
	if t["hazard"] != &"":
		var hz := TrenchHazards.new()
		hz.hazard = t["hazard"]
		hz.player = _player
		hz.damage_scale = cfg["dmg"]
		hz.ambience = amb
		$World.add_child(hz)


func _on_elite_killed(organ_id: StringName, at: Vector2) -> void:
	_elites += 1
	GameSpeed.hit_stop(0.12, true)
	Sfx.play(&"boom", 1.2)
	OrganPickup.drop.call_deferred(_pickups, at, organ_id)


func _on_boss_defeated(_id: StringName, at: Vector2, is_final: bool) -> void:
	GameSpeed.hit_stop(0.3 if is_final else 0.18, true)
	Sfx.play(&"victory" if is_final else &"boom")
	if is_final:
		await get_tree().create_timer(victory_pause, false).timeout
		_end_run(true)
	else:
		_titans += 1
		BossChest.drop.call_deferred(_pickups, at)


func _on_player_died(_stats: Dictionary) -> void:
	if _ended:
		return
	await get_tree().create_timer(death_pause, false).timeout
	if cfg["revive"] and Monetization.can_show(&"revive"):
		get_tree().paused = true
		EventBus.revive_offered.emit()
	else:
		_end_run(false)


func _on_revive_answered(accepted: bool) -> void:
	if not accepted:
		_end_run(false)
		return
	get_tree().paused = false
	_player.revive()
	Sfx.play(&"revive")
	_clear_pulse()


## Revive reward: a lamp flash that wipes regular enemies off the screen and dents bosses.
func _clear_pulse() -> void:
	var reach := get_viewport().get_visible_rect().size.length() * 0.6
	for node in _enemies.get_children():
		var e := node as Node2D
		if e == null or not e.has_method(&"take_damage") or not e.call(&"is_alive"):
			continue
		if e.global_position.distance_to(_player.global_position) > reach:
			continue
		var boss: bool = e.has_method(&"is_boss") and e.call(&"is_boss")
		var dmg: float = float(e.call(&"get_max_hp")) * 0.08 if boss else 1e9
		e.call(&"take_damage", dmg, _player.global_position.direction_to(e.global_position), 600.0)
	var fx := get_tree().get_first_node_in_group(&"fx_root")
	if fx:
		var b := PoolManager.acquire(BURST, fx) as DeathBurst
		b.play(_player.global_position, Color(0.6, 1.0, 1.0), 120.0)


func _end_run(victory: bool) -> void:
	if _ended:
		return
	_ended = true
	get_tree().paused = true
	EventBus.run_ended.emit(_summary(victory))


## {victory, time, depth, kills, level, titans, near_miss, salvage, record, first_dive}
func _summary(victory: bool) -> Dictionary:
	var t: Dictionary = cfg["trench"]
	var depth := _director.get_depth_m()
	var max_depth := _director.max_depth_m
	var boss_name: String = t["boss"]["name"]
	var near := ""
	var lev := _director.leviathan
	var best := SaveData.trench_best_depth(t["id"])
	var to_record := best - depth
	if victory:
		near = "%s fell. %s goes quiet." % [boss_name, t["name"]]
	elif is_instance_valid(lev):
		near = "%s had only %d%% HP left!" % [boss_name, maxi(ceili(lev.hp / lev.max_hp * 100.0), 1)]
	elif max_depth - depth <= (max_depth - float(t["start"])) * 0.24:
		near = "Just %d m short of %s's lair!" % [maxi(ceili(max_depth - depth), 1), boss_name]
	elif to_record > 0.0 and to_record <= (max_depth - float(t["start"])) * 0.12:
		near = "Only %d m short of your record (%d m)!" % [maxi(ceili(to_record), 1), int(best)]
	else:
		near = "%s waits %d m below." % [boss_name, ceili(max_depth - depth)]
	var progress := clampf((depth - float(t["start"])) / maxf(max_depth - float(t["start"]), 1.0), 0.0, 1.0)
	var base := progress * 300.0 + _kills * 0.08 + _levels.level * 3 + _titans * 30 + _elites * 12 + (250 if victory else 0)
	var salvage := int(base * float(cfg["reward"]))
	var first_dive := SaveData.take_first_dive_bonus()
	if first_dive:
		salvage = int(salvage * 1.5)
	var mats := _titans + (3 + int(cfg["pressure"]) / 3 if victory else 0)
	SaveData.add_material(t["material"], mats)
	var record := SaveData.record_dive(depth, victory, t["id"], int(cfg["pressure"]))
	SaveData.add_salvage(salvage)
	return {
		"victory": victory, "time": _director.elapsed, "depth": depth, "kills": _kills,
		"level": _levels.level, "titans": _titans, "near_miss": near, "salvage": salvage,
		"record": record, "first_dive": first_dive, "trench": t["name"], "pressure": cfg["pressure"],
		"elites": _elites, "materials": mats, "material_name": t["material_name"],
		"grafts": grafts.ids() if grafts else [],
	}


func _process(_delta: float) -> void:
	if _hud.show_debug:
		_hud.call(&"set_debug_text", "FPS %d  enemies %d" % [
			Engine.get_frames_per_second(), _enemies.get_child_count()])
