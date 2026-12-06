# res://resources/enemy_data.gd
class_name EnemyData
extends Resource

enum Behavior { CHASE, SPITTER, LUNGER, SPLITTER, BOSS_SLAM }

@export var id: StringName
@export var display_name: String
@export var max_hp: float = 10.0
@export var move_speed: float = 60.0
@export var contact_damage: float = 8.0
@export var xp: int = 1
@export var radius: float = 9.0  ## collision radius in px
@export var knockback_resist: float = 0.0  ## 0 = full knockback, 1 = immovable
@export var behavior: Behavior = Behavior.CHASE

@export_group("Spitter")
@export var preferred_range: float = 230.0  ## keeps this far from the diver and strafes
@export var fire_interval: float = 2.4
@export var orb_speed: float = 150.0
@export var orb_damage: float = 8.0

@export_group("Lunger")
@export var lunge_range: float = 210.0  ## starts the tell inside this distance
@export var telegraph_time: float = 0.7
@export var dash_speed: float = 560.0
@export var dash_time: float = 0.42
@export var recover_time: float = 1.1
@export var tell_color := Color("FF5A6E")  ## coral = danger

@export_group("Splitter")
@export var split_into: EnemyData
@export var split_count: int = 2

@export_group("Boss")
@export var is_boss := false  ## shows the boss bar, drops a chest, never recycled
@export var slam_range: float = 150.0  ## starts a slam when the diver is this close
@export var slam_radius: float = 120.0
@export var slam_damage: float = 26.0
@export var slam_tell: float = 1.0
@export var slam_interval: float = 3.2

@export_group("Look")
@export var texture: Texture2D
@export var hframes: int = 1  ## frames laid out horizontally; cycled at anim_fps
@export var anim_fps: float = 4.0
@export var sprite_scale: float = 2.0
@export var glow_color := Color(0.7, 0.3, 1.0, 0.55)  ## bioluminescent halo, visible in the dark
@export var glow_size: float = 56.0  ## halo diameter in px
@export var bob_amount: float = 0.0  ## vertical squash while swimming (jellies)
@export var death_color := Color(0.9, 0.6, 1.0)
