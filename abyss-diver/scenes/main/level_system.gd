# res://scenes/main/level_system.gd
# XP, levels and the upgrade draft, plus the boss-chest draft. Game rules only: it pauses
# the tree and announces offers on the EventBus; the panels decide how they look.
# One draft at a time: level-ups and chests wait their turn.
class_name LevelSystem
extends Node

const RARITIES: Array[Dictionary] = [
	{"name": "Common", "mult": 1.0, "weight": 70.0, "color": Color(0, 0, 0, 0)},
	{"name": "Rare", "mult": 1.5, "weight": 24.0, "color": Color("73F2FF")},
	{"name": "Abyssal", "mult": 2.0, "weight": 6.0, "color": Color("FFC95A")},
]

@export var player: Player
@export var upgrades: Array[UpgradeData] = []
@export var offer_count: int = 3

var level: int = 1
var xp: int = 0
var _pending_levels: int = 0
var _pending_chests: int = 0
var _chest_open := false
var _pending_organs: Array[StringName] = []
var _graft_open := false
var _offering := false
var _taken: Dictionary[StringName, int] = {}  # upgrade id -> times picked
var _current_offers: Array[Dictionary] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.xp_collected.connect(_on_xp)
	EventBus.upgrade_chosen.connect(_on_upgrade_chosen)
	EventBus.chest_collected.connect(_on_chest_collected)
	EventBus.chest_claimed.connect(_on_chest_claimed)
	EventBus.reroll_requested.connect(_on_reroll)
	EventBus.organ_collected.connect(_on_organ_collected)
	EventBus.graft_answered.connect(_on_graft_answered)
	# The starting weapon counts as level 1 of its card.
	for u in upgrades:
		if u.kind == UpgradeData.Kind.WEAPON and player.get_weapon(u.id):
			_taken[u.id] = 1
	EventBus.xp_changed.emit.call_deferred(xp, xp_needed(), level)


## XP to go from `level` to the next. First level-up after ~5 pearls.
func xp_needed() -> int:
	return 5 + int(round(4.0 * pow(level - 1, 1.3)))


func _on_xp(amount: int) -> void:
	xp += amount
	while xp >= xp_needed():
		xp -= xp_needed()
		level += 1
		_pending_levels += 1
		EventBus.player_leveled_up.emit(level)
	EventBus.xp_changed.emit(xp, xp_needed(), level)
	if _pending_levels > 0 and not _busy():
		_offer.call_deferred()


func _busy() -> bool:
	return _offering or _chest_open or _graft_open


func _offer() -> void:
	if _busy():
		return
	var offers := _build_offers()
	if offers.is_empty():
		_pending_levels = 0  # everything maxed: nothing to draft
		return
	_offering = true
	_current_offers = offers
	get_tree().paused = true
	EventBus.level_up_offered.emit(offers)


## Each offer: {id, name, text, level, rarity, rarity_color, mult, accent}
func _build_offers() -> Array[Dictionary]:
	var pool: Array[UpgradeData] = []
	var offers: Array[Dictionary] = []
	for u in upgrades:
		if u.kind == UpgradeData.Kind.EVOLUTION:
			if _can_evolve(u) and offers.is_empty():
				offers.append(_evolution_offer(u))  # always first, never left to chance
		elif _taken.get(u.id, 0) < u.max_level:
			pool.append(u)
	while offers.size() < offer_count and not pool.is_empty():
		var u := _weighted_pick(pool)
		pool.erase(u)
		var r := _roll_rarity() if u.kind == UpgradeData.Kind.STAT else RARITIES[0]
		var next_level: int = _taken.get(u.id, 0) + 1
		var text := u.describe(r["mult"])
		offers.append({
			"id": u.id, "name": u.display_name, "text": text, "level": next_level,
			"rarity": r["name"], "rarity_color": r["color"], "mult": r["mult"],
			"accent": u.accent,
			"kind": "WEAPON" if u.kind == UpgradeData.Kind.WEAPON else "PASSIVE",
			"new": u.kind == UpgradeData.Kind.WEAPON and next_level == 1,
		})
	return offers


func _can_evolve(u: UpgradeData) -> bool:
	if _taken.get(u.id, 0) > 0:
		return false
	var base := _find(u.base_weapon)
	var w := player.get_weapon(u.base_weapon)
	return base != null and w != null and _taken.get(base.id, 0) >= base.max_level \
		and _taken.get(u.requires_passive, 0) > 0


func _evolution_offer(u: UpgradeData) -> Dictionary:
	return {
		"id": u.id, "name": u.display_name, "text": u.description, "level": 1,
		"rarity": "Evolution", "rarity_color": Color("FFC95A"), "mult": 1.0,
		"accent": u.accent, "kind": "EVOLUTION",
	}


func _on_upgrade_chosen(upgrade_id: StringName) -> void:
	if not _offering:
		return
	var offer: Dictionary = {}
	for o in _current_offers:
		if o["id"] == upgrade_id:
			offer = o
	var u := _find(upgrade_id)
	if u and not offer.is_empty():
		_apply(u, float(offer["mult"]))
	_offering = false
	_pending_levels -= 1
	get_tree().paused = false
	_next_draft()


func _next_draft() -> void:
	if not _pending_organs.is_empty():
		_open_graft.call_deferred()
	elif _pending_chests > 0:
		_open_chest.call_deferred()
	elif _pending_levels > 0:
		_offer.call_deferred()


func _on_reroll() -> void:
	if not _offering:
		return
	_current_offers = _build_offers()
	EventBus.level_up_offered.emit(_current_offers)


func _on_organ_collected(id: StringName) -> void:
	_pending_organs.append(id)
	if not _busy():
		_open_graft.call_deferred()


func _open_graft() -> void:
	if _busy() or _pending_organs.is_empty():
		return
	_graft_open = true
	get_tree().paused = true
	EventBus.graft_offered.emit(_pending_organs.pop_front())


func _on_graft_answered(_slot: int) -> void:
	if not _graft_open:
		return
	_graft_open = false
	get_tree().paused = false
	_next_draft()


func _on_chest_collected() -> void:
	_pending_chests += 1
	if not _busy():
		_open_chest.call_deferred()


func _open_chest() -> void:
	if _busy() or _pending_chests <= 0:
		return
	var offers := _build_offers()
	_pending_chests -= 1
	if offers.is_empty():
		player.heal(player.get_max_hp())  # nothing left to draft: a full heal instead
		return
	_chest_open = true
	_current_offers = offers
	get_tree().paused = true
	EventBus.chest_offered.emit(offers)


func _on_chest_claimed(ids: Array[StringName]) -> void:
	if not _chest_open:
		return
	for o in _current_offers:
		if o["id"] in ids:
			var u := _find(o["id"])
			if u:
				_apply(u, float(o["mult"]))
	_chest_open = false
	get_tree().paused = false
	_next_draft()


func _apply(u: UpgradeData, mult: float) -> void:
	_taken[u.id] = _taken.get(u.id, 0) + 1
	match u.kind:
		UpgradeData.Kind.WEAPON:
			var w := player.get_weapon(u.id)
			if w:
				w.level_up()
			elif u.weapon_scene:
				player.add_weapon(u.weapon_scene.instantiate() as WeaponBase)
		UpgradeData.Kind.STAT:
			player.add_stat(u.stat, u.amount * mult)
		UpgradeData.Kind.EVOLUTION:
			player.remove_weapon(u.base_weapon)
			player.add_weapon(u.replaces_with.instantiate() as WeaponBase)


func _find(upgrade_id: StringName) -> UpgradeData:
	for u in upgrades:
		if u.id == upgrade_id:
			return u
	return null


func _weighted_pick(pool: Array[UpgradeData]) -> UpgradeData:
	var total := 0.0
	for u in pool:
		total += u.weight
	var roll := randf() * total
	for u in pool:
		roll -= u.weight
		if roll <= 0.0:
			return u
	return pool.back()


func _roll_rarity() -> Dictionary:
	var roll := randf() * 100.0
	for r in RARITIES:
		roll -= float(r["weight"])
		if roll <= 0.0:
			return r
	return RARITIES[0]
