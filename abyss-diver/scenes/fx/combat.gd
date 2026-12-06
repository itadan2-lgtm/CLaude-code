# res://scenes/fx/combat.gd
# Shared hit rules and feedback, so every damage source (projectiles, rails, sonar rings,
# blades) feels the same: crit roll, hit tick or crit ping, damage number, hit-stop.
class_name Combat
extends RefCounted

const CRIT_CHANCE := 0.08
const CRIT_MULT := 2.0
const MAX_NUMBERS := 70  ## beyond this, only crits get a number
const NUMBER := preload("res://scenes/fx/damage_number.tscn")

## Where the hit being dealt right now comes from: &"" = a weapon, else a graft effect
## (&"arc", &"cloud", &"shard", &"spike", &"lure"). Set around take_damage calls.
static var source: StringName = &""


## Returns [final_amount, is_crit].
static func roll(amount: float) -> Array:
	var crit := randf() < CRIT_CHANCE
	return [amount * (CRIT_MULT if crit else 1.0), crit]


static func feedback(tree: SceneTree, at: Vector2, amount: float, crit: bool, boss := false) -> void:
	if crit:
		Sfx.play(&"crit")
		GameSpeed.hit_stop(0.07 if boss else 0.035)
	else:
		Sfx.play(&"hit")
	if not crit and DamageNumber.active_count >= MAX_NUMBERS:
		return
	var root := tree.get_first_node_in_group(&"number_root")
	if root:
		var n := PoolManager.acquire(NUMBER, root) as DamageNumber
		n.show_number(at, amount, crit)
