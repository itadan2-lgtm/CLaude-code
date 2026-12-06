# res://autoload/save_data.gd
# The little that outlives a dive: Salvage (meta currency) and personal bests.
extends Node

const PATH := "user://save.cfg"

var salvage: int = 0
var best_depth: float = 0.0
var leviathan_kills: int = 0


func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		salvage = cfg.get_value("meta", "salvage", 0)
		best_depth = cfg.get_value("meta", "best_depth", 0.0)
		leviathan_kills = cfg.get_value("meta", "leviathan_kills", 0)


func add_salvage(amount: int) -> void:
	salvage += amount
	save()


## Returns true when this dive set a new depth record.
func record_dive(depth: float, killed_leviathan: bool) -> bool:
	var record := depth > best_depth + 0.5
	best_depth = maxf(best_depth, depth)
	if killed_leviathan:
		leviathan_kills += 1
	save()
	return record


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "salvage", salvage)
	cfg.set_value("meta", "best_depth", best_depth)
	cfg.set_value("meta", "leviathan_kills", leviathan_kills)
	cfg.save(PATH)
