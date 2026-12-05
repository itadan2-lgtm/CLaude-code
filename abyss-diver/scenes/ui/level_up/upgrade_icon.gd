# res://scenes/ui/level_up/upgrade_icon.gd
# Line-art glyphs for the level-up cards, drawn in the card's kind colour.
# Stand-ins until the pixel icons are drawn; one per upgrade id.
class_name UpgradeIcon
extends Control

var upgrade_id: StringName
var color := Color.WHITE


func _ready() -> void:
	custom_minimum_size = Vector2(56, 56)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(color, 0.12)
	box.border_color = color
	box.set_border_width_all(2)
	box.set_corner_radius_all(12)
	draw_style_box(box, r)
	var c := size * 0.5
	var w := 3.0
	match upgrade_id:
		&"harpoon":
			draw_line(c + Vector2(-14, 14), c + Vector2(12, -12), color, w)
			draw_polyline(PackedVector2Array([c + Vector2(3, -13), c + Vector2(13, -13), c + Vector2(13, -3)]), color, w)
		&"ballast_core":
			draw_arc(c + Vector2(0, 3), 11.0, 0.0, TAU, 24, color, w)
			draw_line(c + Vector2(0, -16), c + Vector2(0, -8), color, w)
		&"pressure_valve":
			draw_arc(c, 13.0, PI * 0.8, PI * 2.2, 20, color, w)
			draw_line(c, c + Vector2(8, -8), color, w)
		&"magnet_coil":
			draw_arc(c + Vector2(0, -2), 11.0, PI, TAU, 16, color, w)
			draw_line(c + Vector2(-11, -2), c + Vector2(-11, 12), color, w)
			draw_line(c + Vector2(11, -2), c + Vector2(11, 12), color, w)
		&"hull_plating":
			draw_polyline(PackedVector2Array([c + Vector2(0, -15), c + Vector2(13, -9), c + Vector2(11, 6), c + Vector2(0, 15), c + Vector2(-11, 6), c + Vector2(-13, -9), c + Vector2(0, -15)]), color, w)
		&"fin_thrusters":
			draw_polyline(PackedVector2Array([c + Vector2(-14, 8), c + Vector2(0, -12), c + Vector2(14, 8)]), color, w)
			draw_polyline(PackedVector2Array([c + Vector2(-8, 14), c + Vector2(0, 2), c + Vector2(8, 14)]), color, w)
		&"abyss_lantern":
			draw_polyline(PackedVector2Array([c + Vector2(-7, -12), c + Vector2(7, -12), c + Vector2(10, -6), c + Vector2(10, 9), c + Vector2(0, 14), c + Vector2(-10, 9), c + Vector2(-10, -6), c + Vector2(-7, -12)]), color, w)
			draw_circle(c + Vector2(0, 1), 4.0, Color("FFE9A8"))
		&"sonar_ping":
			draw_circle(c, 3.0, color)
			draw_arc(c, 9.0, 0.0, TAU, 20, color, 2.0)
			draw_arc(c, 15.0, -0.9, 0.9, 12, color, 2.0)
			draw_arc(c, 15.0, PI - 0.9, PI + 0.9, 12, color, 2.0)
		&"drone_blades":
			for k in 3:
				var a := TAU * k / 3.0
				var p := c + Vector2.from_angle(a) * 11.0
				draw_line(p - Vector2.from_angle(a + PI / 2) * 6.0, p + Vector2.from_angle(a + PI / 2) * 6.0, color, w)
			draw_circle(c, 3.0, color)
		&"echo_chamber":
			for k in 3:
				draw_arc(c + Vector2(-8, 0), 6.0 + 5.0 * k, -0.7, 0.7, 10, color, 2.0)
		&"evo_railgun", &"evo_choir", &"evo_maelstrom":
			for k in 8:
				var a := TAU * k / 8.0
				draw_line(c + Vector2.from_angle(a) * 5.0, c + Vector2.from_angle(a) * (15.0 if k % 2 == 0 else 10.0), color, w)
		_:
			draw_circle(c, 6.0, color)
