# res://scenes/grafts/graft_system.gd
# Owns the diver's grafts for one dive and makes them do things. Listens on the
# EventBus: hits (enemy_hit), kills, wounds (player_hurt) and the graft draft answer.
# Combat.source tells it where a hit came from, so effects never chain off themselves
# (except where a hybrid says they should).
class_name GraftSystem
extends Node

const PROJECTILE := preload("res://scenes/projectiles/projectile.tscn")
const MAX_ARCS_PER_FRAME := 6
const MAX_CLOUDS := 12

@export var player: Player
@export var levels: LevelSystem

var slot_count: int = 2
var slots: Array[Dictionary] = []  ## {id, tier}; size == slot_count, empty = {}
var hybrids: Array[Dictionary] = []
var _lure_left := 3.0
var _arcs_this_frame := 0
var _offered: StringName = &""
var _glow: Node2D


func _ready() -> void:
	slot_count = SaveData.graft_slots()
	for i in slot_count:
		slots.append({})
	EventBus.enemy_hit.connect(_on_enemy_hit)
	EventBus.enemy_killed.connect(_on_enemy_killed)
	EventBus.player_hurt.connect(_on_player_hurt)
	EventBus.graft_offered.connect(func(id: StringName) -> void: _offered = id)
	EventBus.graft_answered.connect(_on_graft_answered)
	PoolManager.prewarm(PROJECTILE, 40)
	if player:
		_glow = _GraftGlow.new()
		_glow.system = self
		player.add_child(_glow)
	EventBus.grafts_changed.emit.call_deferred(slots, hybrids)


func tier(id: StringName) -> int:
	for s in slots:
		if s.get("id") == id:
			return int(s["tier"])
	return 0


func has_hybrid(name: String) -> bool:
	for h in hybrids:
		if h["name"] == name:
			return true
	return false


func ids() -> Array:
	return slots.filter(func(s: Dictionary) -> bool: return not s.is_empty()).map(func(s: Dictionary) -> StringName: return s["id"])


## What grafting `id` into `index` would do: "graft", "deepen", "replace" or "maxed".
func action_for(id: StringName, index: int) -> String:
	var s: Dictionary = slots[index]
	if s.is_empty():
		return "graft"
	if s["id"] == id:
		return "maxed" if int(s["tier"]) >= GraftCatalog.MAX_TIER else "deepen"
	return "replace"


## Hybrids that would be newly woken by grafting `id` into `index`.
func hybrids_if(id: StringName, index: int) -> Array[Dictionary]:
	var after := []
	for i in slots.size():
		if i == index:
			after.append(id)
		elif not slots[i].is_empty():
			after.append(slots[i]["id"])
	var now_names := hybrids.map(func(h: Dictionary) -> String: return h["name"])
	return GraftCatalog.hybrids_for(after).filter(func(h: Dictionary) -> bool: return not h["name"] in now_names)


## Hybrids that grafting `id` into `index` would break (it replaces one of their pair).
func hybrids_lost_if(id: StringName, index: int) -> Array[Dictionary]:
	var after := []
	for i in slots.size():
		if i == index:
			after.append(id)
		elif not slots[i].is_empty():
			after.append(slots[i]["id"])
	var after_names := GraftCatalog.hybrids_for(after).map(func(h: Dictionary) -> String: return h["name"])
	return hybrids.filter(func(h: Dictionary) -> bool: return not h["name"] in after_names)


func graft(id: StringName, index: int) -> void:
	var action := action_for(id, index)
	if action == "maxed":
		return
	var old: Dictionary = slots[index]
	if action == "deepen":
		slots[index] = {"id": id, "tier": int(old["tier"]) + 1}
	else:
		if not old.is_empty() and old["id"] == &"shell_plate":
			player.add_stat(&"hull", -15.0 * int(old["tier"]))
		slots[index] = {"id": id, "tier": 1}
	if id == &"shell_plate":
		player.add_stat(&"hull", 15.0)
	hybrids = GraftCatalog.hybrids_for(ids())
	Sfx.play(&"levelup", 0.8)
	EventBus.grafts_changed.emit(slots, hybrids)


func _on_graft_answered(index: int) -> void:
	if _offered == &"":
		return
	if index < 0:
		player.heal(player.get_max_hp() * 0.3)
	else:
		graft(_offered, index)
	_offered = &""


func _scale() -> float:
	var lvl := levels.level if levels else 1
	return (1.0 + player.get_stat(&"might")) * (1.0 + 0.07 * (lvl - 1))


func _physics_process(delta: float) -> void:
	_arcs_this_frame = 0
	var lure := tier(&"angler_lure")
	if lure > 0 and is_instance_valid(player) and not player.is_dead():
		_lure_left -= delta
		if _lure_left <= 0.0:
			_lure_left = [6.0, 5.0, 4.0][lure - 1]
			_drop_lure(lure)


func _fx_root() -> Node:
	return get_tree().get_first_node_in_group(&"fx_root")


# --- On hit: Eel Nerve, Mitosis Gland ------------------------------------------------

func _on_enemy_hit(enemy: Node2D, amount: float, at: Vector2) -> void:
	var src := Combat.source
	var eel := tier(&"eel_nerve")
	if eel > 0 and (src == &"" or (src == &"shard" and has_hybrid("Live Wire"))):
		if randf() < [0.15, 0.22, 0.30][eel - 1]:
			_arc_from(enemy, at, amount * 0.6, eel + 1)
	var mito := tier(&"mitosis_gland")
	if mito > 0 and (src == &"" or (src == &"spike" and has_hybrid("Shrapnel"))):
		if randf() < [0.2, 0.3, 0.4][mito - 1]:
			_shards(at, amount * 0.45, mito + 1, &"shard", Color("9BFF7A"))


func _arc_from(origin: Node2D, at: Vector2, damage: float, count: int) -> void:
	if _arcs_this_frame >= MAX_ARCS_PER_FRAME:
		return
	_arcs_this_frame += 1
	var from := at
	var hit_list := GraftFx.enemies_near(get_tree(), at, 170.0, origin, count)
	var fx := _fx_root()
	for e in hit_list:
		if fx:
			var bolt := GraftFx.Arc.new()
			bolt.a = from
			bolt.b = e.global_position
			fx.add_child(bolt)
		from = e.global_position
		GraftFx.hit(e, damage, &"arc")
	if not hit_list.is_empty():
		Sfx.play(&"rail", 1.6, -10.0)


func _shards(at: Vector2, damage: float, count: int, tag: StringName, color: Color) -> void:
	var root := get_tree().get_first_node_in_group(&"projectile_root")
	if root == null:
		return
	var start := randf() * TAU
	for i in count:
		var dir := Vector2.from_angle(start + TAU * i / count)
		var p := PoolManager.acquire(PROJECTILE, root) as Projectile
		p.launch(at + dir * 14.0, dir, 520.0, damage, 0, 0.42)
		p.tag = tag
		p.modulate = color


# --- On kill: Jelly Bell ------------------------------------------------------------

func _on_enemy_killed(_id: StringName, at: Vector2, _xp: int) -> void:
	var jelly := tier(&"jelly_bell")
	if jelly <= 0 or GraftFx.Cloud.count >= MAX_CLOUDS:
		return
	if randf() < [0.22, 0.34, 0.5][jelly - 1]:
		_cloud.call_deferred(at, [48.0, 60.0, 74.0][jelly - 1], [10.0, 14.0, 20.0][jelly - 1])


func _cloud(at: Vector2, radius: float, dps: float, life := 2.6) -> void:
	var fx := _fx_root()
	if fx == null:
		return
	var c := GraftFx.Cloud.new()
	c.radius = radius
	c.dps = dps * _scale()
	c.life = life
	c.storm = has_hybrid("Storm Bell")
	fx.add_child(c)
	c.global_position = at


# --- When hurt: Shell Plate ------------------------------------------------------------

func _on_player_hurt(_amount: float) -> void:
	var shell := tier(&"shell_plate")
	if shell <= 0:
		return
	_shards.call_deferred(player.global_position, 14.0 * _scale(), [6, 8, 12][shell - 1], &"spike", Color("FFB070"))


# --- Every few seconds: Angler Lure ------------------------------------------------------

func _drop_lure(t: int) -> void:
	var fx := _fx_root()
	if fx == null:
		return
	var lure := GraftFx.Lure.new()
	lure.pull_strength = [700.0, 950.0, 1200.0][t - 1]
	lure.burst_radius = [100.0, 115.0, 140.0][t - 1]
	lure.damage = [30.0, 45.0, 65.0][t - 1] * _scale()
	lure.on_burst = _on_lure_burst
	fx.add_child(lure)
	lure.global_position = player.global_position + Vector2.from_angle(randf() * TAU) * randf_range(90.0, 150.0)


func _on_lure_burst(at: Vector2) -> void:
	if has_hybrid("Anchor"):
		_shards.call_deferred(at, 14.0 * _scale(), 8, &"spike", Color("FFB070"))
	if has_hybrid("Siren"):
		_cloud.call_deferred(at, 120.0, 16.0, 3.5)


## Organs on the diver: small glowing growths that pulse in their colours.
class _GraftGlow extends Node2D:
	var system: GraftSystem
	var _t := 0.0
	const SPOTS := [Vector2(-9, -6), Vector2(9, -6), Vector2(0, 8), Vector2(0, -16)]

	func _ready() -> void:
		material = GraftFx.ADDITIVE
		z_index = 1

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		for i in system.slots.size():
			var s: Dictionary = system.slots[i]
			if s.is_empty():
				continue
			var col: Color = GraftCatalog.organ(s["id"])["color"]
			var p: Vector2 = SPOTS[i % SPOTS.size()] * 2.0
			var pulse := 0.6 + 0.4 * sin(_t * 4.0 + i * 1.7)
			draw_circle(p, 9.0 + 3.0 * int(s["tier"]), Color(col, 0.10 * pulse))
			draw_circle(p, 3.0 + int(s["tier"]), Color(col, 0.55 * pulse))
