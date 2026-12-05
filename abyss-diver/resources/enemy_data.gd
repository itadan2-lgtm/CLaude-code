# res://resources/enemy_data.gd
class_name EnemyData
extends Resource

@export var id: StringName
@export var display_name: String
@export var max_hp: float = 10.0
@export var move_speed: float = 60.0
@export var contact_damage: float = 8.0
@export var xp: int = 1
@export var radius: float = 9.0  ## collision radius in px
@export var knockback_resist: float = 0.0  ## 0 = full knockback, 1 = immovable

@export_group("Look")
@export var texture: Texture2D
@export var hframes: int = 1  ## frames laid out horizontally; cycled at anim_fps
@export var anim_fps: float = 4.0
@export var sprite_scale: float = 2.0
@export var glow_color := Color(0.7, 0.3, 1.0, 0.55)  ## bioluminescent halo, visible in the dark
@export var glow_size: float = 56.0  ## halo diameter in px
@export var bob_amount: float = 0.0  ## vertical squash while swimming (jellies)
@export var death_color := Color(0.9, 0.6, 1.0)
