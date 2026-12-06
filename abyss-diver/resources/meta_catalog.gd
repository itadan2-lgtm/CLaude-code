# res://resources/meta_catalog.gd
# Everything the hub sells, in one place. Fixed content: 4 permanent upgrades,
# 6 gear items in 2 slots, 2 divers. Stat keys match Player.stats.
class_name MetaCatalog
extends RefCounted

const UPGRADES: Array[Dictionary] = [
	{"id": &"hull", "name": "Hull", "stat": &"hull", "per_level": 10.0, "max": 5, "unit": "+%d HP", "base_cost": 60},
	{"id": &"might", "name": "Damage", "stat": &"might", "per_level": 0.06, "max": 5, "unit": "+%d%% damage", "base_cost": 80},
	{"id": &"swim", "name": "Speed", "stat": &"swim", "per_level": 0.05, "max": 5, "unit": "+%d%% speed", "base_cost": 70},
	{"id": &"magnet", "name": "Magnet", "stat": &"magnet", "per_level": 0.12, "max": 5, "unit": "+%d%% pickup", "base_cost": 50},
]

const GEAR: Array[Dictionary] = [
	{"id": &"barbed_tips", "slot": &"mod", "name": "Barbed Tips", "text": "+15% damage", "stats": {&"might": 0.15}, "cost": 300},
	{"id": &"overclock_coil", "slot": &"mod", "name": "Overclock Coil", "text": "+12% fire rate", "stats": {&"haste": 0.12}, "cost": 400},
	{"id": &"wide_bore", "slot": &"mod", "name": "Wide Bore", "text": "+15% area", "stats": {&"area": 0.15}, "cost": 500},
	{"id": &"kelp_weave", "slot": &"suit", "name": "Kelp Weave", "text": "+20 HP", "stats": {&"hull": 20.0}, "cost": 300},
	{"id": &"fin_suit", "slot": &"suit", "name": "Fin Suit", "text": "+12% speed", "stats": {&"swim": 0.12}, "cost": 400},
	{"id": &"lantern_suit", "slot": &"suit", "name": "Lantern Suit", "text": "+25% light, +20% pickup", "stats": {&"lamp": 0.25, &"magnet": 0.2}, "cost": 500},
]

const DIVERS: Array[Dictionary] = [
	{"id": &"diver", "name": "Brass Diver", "text": "Starts with the Harpoon.", "weapon": "res://scenes/weapons/harpoon/harpoon.tscn",
		"tint": Color(1, 1, 1), "cost": 0},
	{"id": &"lumen", "name": "Lumen", "text": "Starts with Sonar Ping. Glows teal.", "weapon": "res://scenes/weapons/sonar/sonar_ping.tscn",
		"tint": Color(0.65, 1.0, 0.92), "cost": 1500},
]

## Salvage for each day of the 7-day streak (day 7 is the big one).
const STREAK_REWARDS: Array[int] = [50, 75, 100, 125, 150, 200, 400]


static func upgrade(id: StringName) -> Dictionary:
	for u in UPGRADES:
		if u["id"] == id:
			return u
	return {}


static func gear(id: StringName) -> Dictionary:
	for g in GEAR:
		if g["id"] == id:
			return g
	return {}


static func diver(id: StringName) -> Dictionary:
	for d in DIVERS:
		if d["id"] == id:
			return d
	return DIVERS[0]


static func upgrade_cost(id: StringName, level: int) -> int:
	return int(round(float(upgrade(id)["base_cost"]) * pow(level + 1, 1.5)))
