# res://autoload/save_data.gd
# Everything that outlives a dive: Salvage, permanent upgrades, gear, divers, and the
# daily systems (streak, AFK chest, free chest, first-dive bonus, energy).
# Clock: now() is the system's unix time plus `debug_time_offset`, so tests can skip days.
extends Node

const PATH := "user://save.cfg"
const ENERGY_CAP := 5
const ENERGY_REGEN := 1800.0  ## seconds per energy
const AFK_CAP_HOURS := 12.0
const DAILY_AD_CAPS := {&"afk_boost": 2, &"energy_refill": 2}

signal changed()

var salvage: int = 0
var best_depth: float = 0.0
var leviathan_kills: int = 0
var upgrades: Dictionary = {}  # id -> level
var owned_gear: Array = []
var equipped: Dictionary = {&"mod": &"", &"suit": &""}
var owned_divers: Array = [&"diver"]
var diver: StringName = &"diver"
var streak_day: int = 0  # 0..7, days claimed in the current week
var streak_last: int = -1  # day index of the last claim
var streak_freezes: int = 1
var afk_since: float = 0.0
var free_chest_day: int = -1
var first_dive_day: int = -1
var energy: int = ENERGY_CAP
var energy_since: float = 0.0  # time the next regen counts from
var ad_day: int = -1
var ads_today: Dictionary = {}
var debug_time_offset: float = 0.0
var path := PATH  ## tests point this somewhere else


func _ready() -> void:
	load_game()


func now() -> float:
	return Time.get_unix_time_from_system() + debug_time_offset


func today() -> int:
	var bias_min: int = Time.get_time_zone_from_system().get("bias", 0)
	return int(floor((now() + bias_min * 60.0) / 86400.0))


func load_game() -> void:
	var cfg := ConfigFile.new()
	var fresh := cfg.load(path) != OK
	var g := func(key: String, def: Variant) -> Variant: return cfg.get_value("meta", key, def)
	salvage = g.call("salvage", 0)
	best_depth = g.call("best_depth", 0.0)
	leviathan_kills = g.call("leviathan_kills", 0)
	upgrades = g.call("upgrades", {})
	owned_gear = g.call("owned_gear", [])
	equipped = g.call("equipped", {&"mod": &"", &"suit": &""})
	owned_divers = g.call("owned_divers", [&"diver"])
	diver = g.call("diver", &"diver")
	streak_day = g.call("streak_day", 0)
	streak_last = g.call("streak_last", -1)
	streak_freezes = g.call("streak_freezes", 1)
	afk_since = g.call("afk_since", now() if fresh else 0.0)
	free_chest_day = g.call("free_chest_day", -1)
	first_dive_day = g.call("first_dive_day", -1)
	energy = g.call("energy", ENERGY_CAP)
	energy_since = g.call("energy_since", now())
	ad_day = g.call("ad_day", -1)
	ads_today = g.call("ads_today", {})
	_regen_energy()


func save() -> void:
	var cfg := ConfigFile.new()
	for key in ["salvage", "best_depth", "leviathan_kills", "upgrades", "owned_gear", "equipped",
			"owned_divers", "diver", "streak_day", "streak_last", "streak_freezes", "afk_since",
			"free_chest_day", "first_dive_day", "energy", "energy_since", "ad_day", "ads_today"]:
		cfg.set_value("meta", key, get(key))
	cfg.save(path)
	changed.emit()


func reset() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	load_game()


# --- Salvage and records -------------------------------------------------------

func add_salvage(amount: int) -> void:
	salvage += amount
	save()


func spend(amount: int) -> bool:
	if salvage < amount:
		return false
	salvage -= amount
	save()
	return true


## Returns true when this dive set a new depth record.
func record_dive(depth: float, killed_leviathan: bool) -> bool:
	var record := depth > best_depth + 0.5
	best_depth = maxf(best_depth, depth)
	if killed_leviathan:
		leviathan_kills += 1
	save()
	return record


## The first dive of each day pays +50% Salvage. Call once at the end of a dive.
func take_first_dive_bonus() -> bool:
	if first_dive_day == today():
		return false
	first_dive_day = today()
	save()
	return true


# --- Permanent upgrades, gear, divers -------------------------------------------

func upgrade_level(id: StringName) -> int:
	return int(upgrades.get(id, 0))


func buy_upgrade(id: StringName) -> bool:
	var u := MetaCatalog.upgrade(id)
	var lvl := upgrade_level(id)
	if u.is_empty() or lvl >= int(u["max"]) or not spend(MetaCatalog.upgrade_cost(id, lvl)):
		return false
	upgrades[id] = lvl + 1
	save()
	return true


func buy_or_equip_gear(id: StringName) -> bool:
	var g := MetaCatalog.gear(id)
	if g.is_empty():
		return false
	if not id in owned_gear:
		if not spend(int(g["cost"])):
			return false
		owned_gear.append(id)
	equipped[g["slot"]] = &"" if equipped.get(g["slot"]) == id else id  # tap again to unequip
	save()
	return true


func buy_or_pick_diver(id: StringName) -> bool:
	var d := MetaCatalog.diver(id)
	if not id in owned_divers:
		if not spend(int(d["cost"])):
			return false
		owned_divers.append(id)
	diver = id
	save()
	return true


## What a dive starts with: {weapon: PackedScene path, tint: Color, stats: {stat: bonus}}
func loadout() -> Dictionary:
	var stats: Dictionary = {}
	for u in MetaCatalog.UPGRADES:
		var lvl := upgrade_level(u["id"])
		if lvl > 0:
			stats[u["stat"]] = stats.get(u["stat"], 0.0) + float(u["per_level"]) * lvl
	for slot in equipped:
		var g := MetaCatalog.gear(equipped[slot])
		for s in g.get("stats", {}):
			stats[s] = stats.get(s, 0.0) + float(g["stats"][s])
	var d := MetaCatalog.diver(diver)
	return {"weapon": d["weapon"], "tint": d["tint"], "stats": stats}


# --- Daily systems -------------------------------------------------------------

## 0 = can't claim today, else the day number (1..7) a claim would pay for.
func streak_claimable() -> int:
	var t := today()
	if streak_last == t:
		return 0
	return 1 if _streak_broken() else (streak_day % 7) + 1


func _streak_broken() -> bool:
	if streak_last < 0:
		return true
	var missed := today() - streak_last - 1
	return missed > streak_freezes


func claim_streak() -> int:
	var day := streak_claimable()
	if day == 0:
		return 0
	if not _streak_broken() and streak_last >= 0:
		streak_freezes -= maxi(today() - streak_last - 1, 0)  # freezes cover missed days
	if day == 7:
		streak_freezes = mini(streak_freezes + 1, 2)  # a full week earns a freeze back
	streak_day = day
	streak_last = today()
	var reward: int = MetaCatalog.STREAK_REWARDS[day - 1]
	salvage += reward
	save()
	return reward


## AFK chest: Salvage piles up while you're away, up to 12 hours.
func afk_rate_per_hour() -> float:
	return 20.0 + best_depth * 0.2


func afk_hours() -> float:
	return clampf((now() - afk_since) / 3600.0, 0.0, AFK_CAP_HOURS)


func afk_amount() -> int:
	return int(afk_hours() * afk_rate_per_hour())


func claim_afk(multiplier: int = 1) -> int:
	var amount := afk_amount() * multiplier
	afk_since = now()
	salvage += amount
	save()
	return amount


func free_chest_ready() -> bool:
	return free_chest_day != today()


func open_free_chest() -> int:
	if not free_chest_ready():
		return 0
	free_chest_day = today()
	var amount := randi_range(80, 200)
	salvage += amount
	save()
	return amount


func _regen_energy() -> void:
	if energy >= ENERGY_CAP:
		energy_since = now()
		return
	var gained := int((now() - energy_since) / ENERGY_REGEN)
	if gained > 0:
		energy = mini(energy + gained, ENERGY_CAP)
		energy_since += gained * ENERGY_REGEN
		if energy >= ENERGY_CAP:
			energy_since = now()


func get_energy() -> int:
	_regen_energy()
	return energy


## Seconds until the next energy point, or 0 when full.
func energy_eta() -> float:
	_regen_energy()
	return 0.0 if energy >= ENERGY_CAP else ENERGY_REGEN - (now() - energy_since)


func spend_energy() -> bool:
	_regen_energy()
	if energy <= 0:
		return false
	if energy >= ENERGY_CAP:
		energy_since = now()
	energy -= 1
	save()
	return true


func add_energy(amount: int) -> void:
	energy = energy + amount  # refills may overfill past the cap
	save()


func daily_ads_left(placement: StringName) -> int:
	if ad_day != today():
		ad_day = today()
		ads_today = {}
	return int(DAILY_AD_CAPS.get(placement, 0)) - int(ads_today.get(placement, 0))


func note_daily_ad(placement: StringName) -> void:
	daily_ads_left(placement)
	ads_today[placement] = int(ads_today.get(placement, 0)) + 1
	save()
