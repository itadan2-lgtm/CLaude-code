# res://autoload/save_data.gd
# Everything that outlives a dive: Salvage, permanent upgrades, gear, divers, and the
# daily systems (streak, AFK chest, free chest, first-dive bonus, energy).
# Clock: now() is the system's unix time plus `debug_time_offset`, so tests can skip days.
# Stored as JSON with a schema version: bump SCHEMA and add a step to _migrate() when the
# shape changes. Older ConfigFile saves (user://save.cfg) are imported once.
extends Node

const PATH := "user://save.json"
const LEGACY_PATH := "user://save.cfg"
const SCHEMA := 1
const KEYS: Array[String] = ["salvage", "best_depth", "leviathan_kills", "upgrades", "owned_gear",
	"equipped", "owned_divers", "diver", "streak_day", "streak_last", "streak_freezes", "afk_since",
	"free_chest_day", "first_dive_day", "energy", "energy_since", "ad_day", "ads_today", "sound_on",
	"last_depth", "dives", "modules", "trench", "trench_best", "trench_kills", "pressure",
	"pressure_best", "materials"]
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
var sound_on := true
var last_depth: float = -1.0  ## -1 until the first dive
var dives: int = 0
var modules: Dictionary = {}  # station module id -> level
var trench: StringName = &"shelf"  ## the trench the next dive goes to
var trench_best: Dictionary = {}  # trench id -> deepest metres reached
var trench_kills: Dictionary = {}  # trench id -> times its Leviathan fell
var pressure: Dictionary = {}  # trench id -> pressure picked for the next dive
var pressure_best: Dictionary = {}  # trench id -> highest pressure cleared
var materials: Dictionary = {}  # material id -> count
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
	var data := _read()
	var fresh := data.is_empty()
	var g := func(key: String, def: Variant) -> Variant: return data.get(key, def)
	salvage = int(g.call("salvage", 0))
	best_depth = float(g.call("best_depth", 0.0))
	leviathan_kills = int(g.call("leviathan_kills", 0))
	upgrades = _names_dict(g.call("upgrades", {}), true)
	owned_gear = _names(g.call("owned_gear", []))
	equipped = _names_dict(g.call("equipped", {"mod": "", "suit": ""}), false)
	owned_divers = _names(g.call("owned_divers", ["diver"]))
	diver = StringName(g.call("diver", "diver"))
	streak_day = int(g.call("streak_day", 0))
	streak_last = int(g.call("streak_last", -1))
	streak_freezes = int(g.call("streak_freezes", 1))
	afk_since = float(g.call("afk_since", now() if fresh else 0.0))
	free_chest_day = int(g.call("free_chest_day", -1))
	first_dive_day = int(g.call("first_dive_day", -1))
	energy = int(g.call("energy", ENERGY_CAP))
	energy_since = float(g.call("energy_since", now()))
	ad_day = int(g.call("ad_day", -1))
	ads_today = _names_dict(g.call("ads_today", {}), true)
	sound_on = bool(g.call("sound_on", true))
	last_depth = float(g.call("last_depth", -1.0))
	dives = int(g.call("dives", 0))
	modules = _names_dict(g.call("modules", {}), true)
	trench = StringName(g.call("trench", "shelf"))
	trench_best = _names_dict(g.call("trench_best", {}), true)
	trench_kills = _names_dict(g.call("trench_kills", {}), true)
	pressure = _names_dict(g.call("pressure", {}), true)
	pressure_best = _names_dict(g.call("pressure_best", {}), true)
	materials = _names_dict(g.call("materials", {}), true)
	# saves from before the chart: the old single dive was The Shelf
	if not trench_best.has(&"shelf") and best_depth > 0.0:
		trench_best[&"shelf"] = int(best_depth)
		trench_kills[&"shelf"] = leviathan_kills
	_regen_energy()
	Sfx.enabled = sound_on


func _read() -> Dictionary:
	if FileAccess.file_exists(path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if parsed is Dictionary:
			return _migrate(parsed)
		push_warning("SaveData: %s is not valid JSON, starting fresh" % path)
		return {}
	if path == PATH and FileAccess.file_exists(LEGACY_PATH):
		var cfg := ConfigFile.new()
		if cfg.load(LEGACY_PATH) == OK:
			var data := {}
			for key in cfg.get_section_keys("meta"):
				data[key] = cfg.get_value("meta", key)
			return data
	return {}


## Brings older save shapes up to SCHEMA. Returns the "meta" block.
func _migrate(doc: Dictionary) -> Dictionary:
	var schema := int(doc.get("schema", 1))
	var meta: Dictionary = doc.get("meta", {})
	if schema > SCHEMA:
		push_warning("SaveData: save is from a newer version (schema %d)" % schema)
	# schema 1 is current: nothing to do yet. Future: `if schema < 2: meta[...] = ...`
	return meta


func _names(a: Array) -> Array:
	return a.map(func(v: Variant) -> StringName: return StringName(str(v)))


func _names_dict(d: Dictionary, numeric: bool) -> Dictionary:
	var out := {}
	for k in d:
		out[StringName(str(k))] = int(d[k]) if numeric else StringName(str(d[k]))
	return out


func save() -> void:
	var meta := {}
	for key in KEYS:
		meta[key] = get(key)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"schema": SCHEMA, "meta": meta}, "  "))
		f.close()
	changed.emit()


func set_sound(on: bool) -> void:
	sound_on = on
	Sfx.enabled = on
	save()


func reset() -> void:
	if FileAccess.file_exists(path):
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


## Returns true when this dive set a new depth record for its trench.
func record_dive(depth: float, killed_leviathan: bool, trench_id: StringName = &"shelf", at_pressure := 0) -> bool:
	var best := trench_best_depth(trench_id)
	var record := depth > best + 0.5
	trench_best[trench_id] = int(maxf(best, depth))
	last_depth = depth
	dives += 1
	if trench_id == &"shelf":
		best_depth = maxf(best_depth, depth)
	if killed_leviathan:
		trench_kills[trench_id] = trench_kills_of(trench_id) + 1
		pressure_best[trench_id] = maxi(int(pressure_best.get(trench_id, -1)), at_pressure)
		if trench_id == &"shelf":
			leviathan_kills += 1
	save()
	return record


# --- The chart: trenches, pressure, materials -----------------------------------------

func trench_best_depth(id: StringName) -> float:
	return float(trench_best.get(id, 0))


func trench_kills_of(id: StringName) -> int:
	return int(trench_kills.get(id, 0))


## A trench opens when the one above it has been cleared and the Sub Pen can reach it.
func trench_unlocked(id: StringName) -> bool:
	var i := TrenchCatalog.index_of(id)
	if i == 0:
		return true
	var above: StringName = TrenchCatalog.TRENCHES[i - 1]["id"]
	return trench_kills_of(above) > 0 and module_level(&"sub_pen") >= i


## Highest pressure that can be picked: one above the highest cleared.
func max_pressure(id: StringName) -> int:
	return mini(int(pressure_best.get(id, -1)) + 1, TrenchCatalog.MAX_PRESSURE)


func pressure_for(id: StringName) -> int:
	return clampi(int(pressure.get(id, 0)), 0, max_pressure(id))


func set_trench(id: StringName) -> void:
	if trench_unlocked(id):
		trench = id
		save()


func set_pressure(id: StringName, p: int) -> void:
	pressure[id] = clampi(p, 0, max_pressure(id))
	save()


func material_count(id: StringName) -> int:
	return int(materials.get(id, 0))


func add_material(id: StringName, n: int) -> void:
	if n > 0:
		materials[id] = material_count(id) + n
		save()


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


## Upgrade cap: 5, and 5 more per Machine Shop level.
func upgrade_max(id: StringName) -> int:
	return int(MetaCatalog.upgrade(id).get("max", 5)) + 5 * module_level(&"workshop")


func buy_upgrade(id: StringName) -> bool:
	var u := MetaCatalog.upgrade(id)
	var lvl := upgrade_level(id)
	if u.is_empty() or lvl >= upgrade_max(id) or not spend(MetaCatalog.upgrade_cost(id, lvl)):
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
	if module_level(&"beacon") > 0:
		stats[&"lamp"] = stats.get(&"lamp", 0.0) + [0.0, 0.12, 0.25][module_level(&"beacon")]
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
	var cleared := 0
	for id in trench_kills:
		cleared += 1 if int(trench_kills[id]) > 0 else 0
	return (20.0 + minf(best_depth, 500.0) * 0.2 + 40.0 * cleared) * [1.0, 1.5, 2.0][mini(module_level(&"drone_bay"), 2)]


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


## Graft slots in a dive: 2, plus the Bio Lab's levels (station module).
func graft_slots() -> int:
	return 2 + module_level(&"lab")


func module_level(id: StringName) -> int:
	return int(modules.get(id, 0))


## The next level's cost, or {} when the module is complete.
func module_next(id: StringName) -> Dictionary:
	var m := MetaCatalog.module(id)
	var lvl := module_level(id)
	return {} if m.is_empty() or lvl >= m["levels"].size() else m["levels"][lvl]


func can_build(id: StringName) -> bool:
	var n := module_next(id)
	return not n.is_empty() and salvage >= int(n["salvage"]) and material_count(n["material"]) >= int(n["count"])


func build_module(id: StringName) -> bool:
	if not can_build(id):
		return false
	var n := module_next(id)
	salvage -= int(n["salvage"])
	materials[n["material"]] = material_count(n["material"]) - int(n["count"])
	modules[id] = module_level(id) + 1
	save()
	return true


## Elite spawn interval multiplier from the Sonar Mast.
func elite_rate_mult() -> float:
	return [1.0, 0.8, 0.65][mini(module_level(&"sonar"), 2)]


func daily_ads_left(placement: StringName) -> int:
	if ad_day != today():
		ad_day = today()
		ads_today = {}
	return int(DAILY_AD_CAPS.get(placement, 0)) - int(ads_today.get(placement, 0))


func note_daily_ad(placement: StringName) -> void:
	daily_ads_left(placement)
	ads_today[placement] = int(ads_today.get(placement, 0)) + 1
	save()
