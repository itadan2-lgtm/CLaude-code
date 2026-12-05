# res://autoload/event_bus.gd
# Signal declarations only. Systems talk through these; nothing here holds state.
extends Node

@warning_ignore_start("unused_signal")
# Combat
signal enemy_killed(enemy_id: StringName, at: Vector2, xp: int)
signal player_damaged(hp: float, max_hp: float)
signal player_died(stats: Dictionary)
signal player_revived()

# Progression inside a run
signal xp_collected(amount: int)
signal xp_changed(current: int, needed: int, level: int)
signal player_leveled_up(level: int)
signal level_up_offered(offers: Array[Dictionary])  # see LevelSystem._build_offer
signal upgrade_chosen(upgrade_id: StringName)

# Run clock
signal run_time_changed(seconds: float)
signal depth_changed(depth_m: float, max_depth_m: float)
signal game_speed_changed(speed: float)
@warning_ignore_restore("unused_signal")
