# res://resources/trench_catalog.gd
# The ocean chart: four trenches, each one a 20-minute dive through its own depth band,
# with its own creatures, its own hazard, its own Leviathan and its own salvage material.
# Beating a trench's Leviathan opens the next on the chart (the Sub Pen must reach it).
class_name TrenchCatalog
extends RefCounted

## Roster weights are for [jelly, brute, splitter, eel, lunger] in data/waves/stage_1.tres order.
const TRENCHES: Array[Dictionary] = [
	{
		"id": &"shelf", "name": "The Shelf", "start": 0.0, "end": 500.0,
		"blurb": "Sunlit kelp falling away into the dark. Where every diver starts.",
		"hp": 1.0, "dmg": 1.0, "density": 1.0, "elite_every": 75.0, "hazard": &"",
		"hazard_text": "No hazard", "weights": [],
		"surface": Color(0.62, 0.74, 0.86), "abyss": Color(0.1, 0.11, 0.2),
		"material": &"scale", "material_name": "Leviathan Scale", "reward_mult": 1.0,
		"boss": {"name": "The Leviathan", "hp": 6000.0, "hide": Color(0.13, 0.19, 0.27),
			"belly": Color(0.22, 0.29, 0.38), "accent": Color(0.45, 0.95, 1.0), "dmg": 1.0, "speed": 1.0},
	},
	{
		"id": &"vents", "name": "Vent Fields", "start": 500.0, "end": 1500.0,
		"blurb": "Black smokers boil the water. Eels and lungers hunt in the heat.",
		"hp": 2.0, "dmg": 1.3, "density": 1.1, "elite_every": 65.0, "hazard": &"vents",
		"hazard_text": "Vents erupt under you. They burn creatures too.",
		"weights": [2.0, 1.0, 1.0, 3.0, 3.0],
		"surface": Color(0.86, 0.66, 0.56), "abyss": Color(0.24, 0.08, 0.06),
		"material": &"vent_glass", "material_name": "Vent Glass", "reward_mult": 1.8,
		"water": [Color("6A2E1C"), Color("361409"), Color("140604")],
		"boss": {"name": "The Magma Leviathan", "hp": 14000.0, "hide": Color(0.24, 0.1, 0.07),
			"belly": Color(0.42, 0.18, 0.1), "accent": Color(1.0, 0.55, 0.25), "dmg": 1.45, "speed": 1.15},
	},
	{
		"id": &"wrecks", "name": "Wreck Graveyard", "start": 1500.0, "end": 4000.0,
		"blurb": "A field of drowned ships. Currents sweep through the hulls.",
		"hp": 3.6, "dmg": 1.7, "density": 1.2, "elite_every": 55.0, "hazard": &"currents",
		"hazard_text": "Currents drag you and the crowd sideways.",
		"weights": [2.0, 3.0, 3.0, 1.0, 1.5],
		"surface": Color(0.56, 0.74, 0.64), "abyss": Color(0.06, 0.14, 0.1),
		"material": &"wreck_iron", "material_name": "Wreck Iron", "reward_mult": 2.8,
		"water": [Color("2C5042"), Color("12291F"), Color("050F0A")],
		"boss": {"name": "The Wreck Wyrm", "hp": 26000.0, "hide": Color(0.14, 0.19, 0.13),
			"belly": Color(0.3, 0.33, 0.22), "accent": Color(0.6, 1.0, 0.45), "dmg": 1.9, "speed": 1.25},
	},
	{
		"id": &"hadal", "name": "Hadal Trench", "start": 4000.0, "end": 11000.0,
		"blurb": "The bottom of the world. Your lamp barely reaches your hands.",
		"hp": 6.0, "dmg": 2.3, "density": 1.3, "elite_every": 42.0, "hazard": &"crush",
		"hazard_text": "Crushing dark: a tiny lamp, and the dark closes in.",
		"weights": [2.0, 2.0, 2.0, 2.0, 2.0],
		"surface": Color(0.5, 0.5, 0.74), "abyss": Color(0.04, 0.03, 0.1),
		"material": &"hadal_pearl", "material_name": "Hadal Pearl", "reward_mult": 4.0,
		"water": [Color("2A1E48"), Color("140D28"), Color("05030D")],
		"boss": {"name": "The Abyssal Leviathan", "hp": 50000.0, "hide": Color(0.1, 0.06, 0.18),
			"belly": Color(0.22, 0.14, 0.32), "accent": Color(0.82, 0.45, 1.0), "dmg": 2.6, "speed": 1.35},
	},
]


static func get_trench(id: StringName) -> Dictionary:
	for t in TRENCHES:
		if t["id"] == id:
			return t
	return TRENCHES[0]


static func index_of(id: StringName) -> int:
	for i in TRENCHES.size():
		if TRENCHES[i]["id"] == id:
			return i
	return 0


## The trench's wave table: stage_1's pacing, with this trench's roster, toughness and crowd.
static func wave_table(base: WaveTable, t: Dictionary, pressure_hp := 1.0, pressure_density := 1.0) -> WaveTable:
	var table := WaveTable.new()
	var roster: Array = t["weights"]
	for i in base.steps.size():
		var step := base.steps[i].duplicate() as WaveStep
		step.hp_mult = base.steps[i].hp_mult * float(t["hp"]) * pressure_hp
		var dens := float(t["density"]) * pressure_density
		step.max_alive = int(base.steps[i].max_alive * dens)
		step.spawn_interval = base.steps[i].spawn_interval / dens
		if not roster.is_empty():
			var w: Array[float] = []
			for k in roster.size():
				# the first minutes bring in the roster gradually, strongest kinds last
				var ramp := clampf(float(i + 1) / 3.0, 0.0, 1.0)
				w.append(float(roster[k]) * (1.0 if k == 0 else ramp))
			step.weights = w
		table.steps.append(step)
	return table


## Pressure: optional, stacking modifiers for a trench you've already cleared. Pressure N
## opens once the trench's Leviathan has fallen at pressure N-1. Each level pays more.
const PRESSURE: Array[Dictionary] = [
	{"text": "Creatures have +30% HP", "hp": 1.3},
	{"text": "Elites come 30% sooner", "elite": 0.7},
	{"text": "Creatures hit 25% harder", "dmg": 1.25},
	{"text": "20% more creatures", "density": 1.2},
	{"text": "Titans have +60% HP", "titan": 1.6},
	{"text": "Your lamp is 15% smaller", "lamp": 0.85},
	{"text": "Creatures have +30% HP", "hp": 1.3},
	{"text": "The Leviathan has +50% HP", "boss_hp": 1.5},
	{"text": "Creatures swim 15% faster", "speed": 1.15},
	{"text": "No revive", "no_revive": true},
]
const MAX_PRESSURE := 10


## Salvage multiplier for a pressure level.
static func pressure_reward(p: int) -> float:
	return 1.0 + 0.3 * p


## Everything a dive needs to know about where it is: trench data, folded with pressure.
static func config(id: StringName, pressure: int) -> Dictionary:
	var t := get_trench(id)
	var c := {
		"trench": t, "pressure": pressure, "hp": 1.0, "dmg": float(t["dmg"]), "density": 1.0,
		"elite_every": float(t["elite_every"]), "titan": 1.0, "boss_hp": 1.0, "lamp": 1.0,
		"speed": 1.0, "revive": true,
		"reward": float(t["reward_mult"]) * pressure_reward(pressure),
	}
	if t["hazard"] == &"crush":
		c["lamp"] = 0.6
	for i in mini(pressure, PRESSURE.size()):
		var m: Dictionary = PRESSURE[i]
		for k in ["hp", "density", "titan", "boss_hp", "lamp", "speed", "dmg"]:
			if m.has(k):
				c[k] = float(c[k]) * float(m[k])
		if m.has("elite"):
			c["elite_every"] = float(c["elite_every"]) * float(m["elite"])
		if m.get("no_revive", false):
			c["revive"] = false
	return c
