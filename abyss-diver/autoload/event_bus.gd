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

# Bosses and the end of a dive
signal boss_spawned(boss: Node2D, display_name: String)
signal boss_health_changed(hp: float, max_hp: float)
signal boss_defeated(boss_id: StringName, at: Vector2, is_final: bool)
signal chest_collected()
signal chest_offered(offers: Array[Dictionary])  # reel result is offers[0]
signal chest_claimed(upgrade_ids: Array[StringName])
signal revive_offered()
signal revive_answered(accepted: bool)
signal run_ended(summary: Dictionary)  # see Run._summary()
signal announce(text: String)  # big centred banner (boss warnings)
signal reroll_requested()
@warning_ignore_restore("unused_signal")
