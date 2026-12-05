# res://resources/upgrade_data.gd
## A level-up card: either levels a weapon or raises a player stat.
class_name UpgradeData
extends Resource

enum Kind { WEAPON, STAT, EVOLUTION }

@export var id: StringName
@export var display_name: String
@export_multiline var description: String = ""  ## "{value}" is replaced with the amount
@export var kind: Kind = Kind.STAT
@export var max_level: int = 5
@export var weight: float = 1.0
@export var accent := Color(0.5, 0.9, 1.0)

@export_group("Weapon")
@export var weapon_scene: PackedScene  ## added on first pick, levelled after

@export_group("Evolution")
@export var base_weapon: StringName  ## must be at max level...
@export var requires_passive: StringName  ## ...and this passive owned
@export var replaces_with: PackedScene  ## the evolved weapon

@export_group("Stat")
@export var stat: StringName  ## a key in Player.stats
@export var amount: float = 0.1  ## added per pick, scaled by rarity
@export var percent := true  ## show as "+10%" rather than "+10"


func describe(rarity_mult: float) -> String:
	var v := amount * rarity_mult
	var shown := ("+%d%%" % roundi(v * 100.0)) if percent else ("+%d" % roundi(v))
	return description.replace("{value}", shown)
