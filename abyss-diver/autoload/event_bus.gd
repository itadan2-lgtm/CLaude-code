# res://autoload/event_bus.gd
# Signal declarations only. Systems talk through these; nothing here holds state.
extends Node

@warning_ignore_start("unused_signal")
signal enemy_killed(enemy_id: StringName, at: Vector2, xp: int)
signal xp_collected(amount: int)
signal player_damaged(hp: float, max_hp: float)
signal player_died(stats: Dictionary)
signal player_revived()
@warning_ignore_restore("unused_signal")
