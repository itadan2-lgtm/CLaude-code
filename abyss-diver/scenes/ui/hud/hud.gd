# res://scenes/ui/hud/hud.gd
# Listens to the EventBus only. XP bar across the top, HP and level under it,
# run clock in the middle, and the depth gauge down the right edge: the run's
# "timer" is how deep you are, with the Leviathan waiting at the bottom.
extends Control

const PIXEL_FONT := preload("res://assets/fonts/Silkscreen-Regular.ttf")
const CYAN := Color("73F2FF")
const DIM := Color(0.45, 0.95, 1.0, 0.25)
const GAUGE_TOP := 112.0
const GAUGE_BOTTOM_MARGIN := 120.0

@export var show_debug := false:
	set = _set_show_debug

var _xp_ratio: float = 0.0
var _xp_shown: float = 0.0
var _depth: float = 0.0
var _max_depth: float = 500.0
var _kills: int = 0

var _level_label: Label
var _hp_bar: ProgressBar
var _time_label: Label
var _kills_label: Label
var _depth_label: Label
var _debug_label: Label
var _ff_button: Button
var _boss_name: Label
var _boss_ratio: float = 0.0
var _boss_shown: float = 0.0
var _boss_visible := false
var _banner: Label
var _grafts: Array = []  # GraftSystem.slots
var _hybrid_label: Label
var _elites: Array[Node2D] = []
var _t: float = 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()
	EventBus.xp_changed.connect(_on_xp_changed)
	EventBus.player_damaged.connect(_on_hp)
	EventBus.run_time_changed.connect(_on_time)
	EventBus.depth_changed.connect(_on_depth)
	EventBus.enemy_killed.connect(func(_i: StringName, _a: Vector2, _x: int) -> void:
		_kills += 1
		_kills_label.text = "%d" % _kills)
	EventBus.boss_spawned.connect(func(_b: Node2D, boss_name: String) -> void:
		_boss_name.text = boss_name.to_upper()
		_boss_visible = true
		_boss_name.visible = true
		_boss_shown = 0.0)
	EventBus.boss_health_changed.connect(func(hp: float, max_hp: float) -> void:
		_boss_ratio = hp / maxf(max_hp, 1.0))
	EventBus.boss_defeated.connect(func(_id: StringName, _at: Vector2, _f: bool) -> void:
		_boss_visible = false
		_boss_name.visible = false)
	EventBus.announce.connect(_announce)
	EventBus.grafts_changed.connect(func(slots: Array, hybrids: Array) -> void:
		_grafts = slots
		_hybrid_label.text = "  ".join(hybrids.map(func(h: Dictionary) -> String: return String(h["name"]).to_upper())))
	EventBus.elite_spawned.connect(func(e: Node2D, _o: StringName) -> void: _elites.append(e))


func _build() -> void:
	_level_label = _label(Vector2(12, 16), 22, CYAN)
	_level_label.text = "LV 1"
	_hp_bar = ProgressBar.new()
	_hp_bar.position = Vector2(84, 24)
	_hp_bar.size = Vector2(128, 12)
	_hp_bar.show_percentage = false
	_hp_bar.add_theme_stylebox_override(&"background", _box(Color(0.05, 0.1, 0.15, 0.85), Color(0.3, 0.5, 0.6, 0.8)))
	_hp_bar.add_theme_stylebox_override(&"fill", _box(Color("FF5A6E"), Color(0, 0, 0, 0)))
	add_child(_hp_bar)
	_time_label = _label(Vector2(0, 16), 22, Color(0.85, 0.95, 1.0))
	_time_label.size.x = 120
	_time_label.text = "00:00"
	_time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_kills_label = _label(Vector2(0, 16), 22, Color("E58CFF"))
	_kills_label.size.x = 90
	_kills_label.text = "0"
	_kills_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_depth_label = _label(Vector2.ZERO, 14, CYAN)
	_depth_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_depth_label.size.x = 64
	_build_fast_forward()
	_debug_label = _label(Vector2(12, 112), 13, Color(0.7, 0.8, 0.9, 0.8))
	_debug_label.visible = show_debug
	_hybrid_label = _label(Vector2(12, 82), 11, Color("FFC95A"))
	_boss_name = _label(Vector2(0, 104), 16, Color("FF8A94"))
	_boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_name.visible = false
	_banner = _label(Vector2(0, 300), 26, Color("FF8A94"))
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_theme_constant_override(&"outline_size", 10)
	_banner.add_theme_color_override(&"font_outline_color", Color(0.3, 0.0, 0.05, 0.8))
	_banner.modulate.a = 0.0


func _announce(text: String) -> void:
	_banner.text = text
	var tw := _banner.create_tween()
	tw.tween_property(_banner, ^"modulate:a", 1.0, 0.4)
	for i in 3:
		tw.tween_property(_banner, ^"modulate:a", 0.55, 0.35)
		tw.tween_property(_banner, ^"modulate:a", 1.0, 0.35)
	tw.tween_property(_banner, ^"modulate:a", 0.0, 0.8)


func _set_show_debug(v: bool) -> void:
	show_debug = v
	if _debug_label:
		_debug_label.visible = v


func _build_fast_forward() -> void:
	# Top-right, under the kill count: outside the joystick's zone (lower 70%).
	_ff_button = Button.new()
	_ff_button.size = Vector2(96, 44)
	_ff_button.focus_mode = Control.FOCUS_NONE
	_ff_button.tooltip_text = "Fast forward"
	_ff_button.add_theme_font_override(&"font", PIXEL_FONT)
	_ff_button.add_theme_font_size_override(&"font_size", 18)
	_ff_button.pressed.connect(GameSpeed.toggle)
	add_child(_ff_button)
	EventBus.game_speed_changed.connect(_style_fast_forward)
	_style_fast_forward(GameSpeed.speed)


func _style_fast_forward(speed: float) -> void:
	var fast := speed > 1.0
	_ff_button.text = "%s %d×" % [">>" if fast else ">", int(speed)]
	for state in [&"normal", &"hover", &"pressed"]:
		var b := StyleBoxFlat.new()
		b.bg_color = Color(CYAN, 0.9) if fast else Color(0.03, 0.09, 0.15, 0.85)
		b.border_color = CYAN if fast else Color(CYAN, 0.45)
		b.set_border_width_all(2)
		b.set_corner_radius_all(10)
		if fast:
			b.shadow_color = Color(CYAN, 0.35)
			b.shadow_size = 8
		_ff_button.add_theme_stylebox_override(state, b)
	var text_color := Color("03141C") if fast else CYAN
	for c in [&"font_color", &"font_hover_color", &"font_pressed_color"]:
		_ff_button.add_theme_color_override(c, text_color)


func _label(pos: Vector2, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_font_override(&"font", PIXEL_FONT)
	l.add_theme_font_size_override(&"font_size", font_size)
	l.add_theme_color_override(&"font_color", color)
	l.add_theme_color_override(&"font_outline_color", Color(0, 0.02, 0.05))
	l.add_theme_constant_override(&"outline_size", 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


func _box(bg: Color, border: Color) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = bg
	b.border_color = border
	b.set_border_width_all(1 if border.a > 0.0 else 0)
	b.set_corner_radius_all(3)
	return b


func set_debug_text(text: String) -> void:
	_debug_label.text = text


func _on_xp_changed(current: int, needed: int, level: int) -> void:
	_xp_ratio = float(current) / float(maxi(needed, 1))
	if level > int(_level_label.text.substr(3)):
		_xp_shown = 0.0  # bar refills from empty after a level-up
	_level_label.text = "LV %d" % level


func _on_hp(hp: float, max_hp: float) -> void:
	_hp_bar.max_value = max_hp
	_hp_bar.value = hp


func _on_time(seconds: float) -> void:
	_time_label.text = "%02d:%02d" % [int(seconds) / 60, int(seconds) % 60]


func _frac() -> float:
	var start := RunDirector.active_start_m
	return clampf((_depth - start) / maxf(_max_depth - start, 1.0), 0.0, 1.0)


func _on_depth(depth_m: float, max_depth_m: float) -> void:
	_depth = depth_m
	_max_depth = max_depth_m


func _process(delta: float) -> void:
	_t += delta
	_xp_shown = move_toward(_xp_shown, _xp_ratio, delta * 2.5)
	var bottom := size.y - GAUGE_BOTTOM_MARGIN
	var marker_y := lerpf(GAUGE_TOP, bottom, _frac())
	_depth_label.position = Vector2(size.x - 104, marker_y - 10)
	_time_label.position.x = size.x * 0.5 - 60.0
	_kills_label.position.x = size.x - 150.0
	_ff_button.position = Vector2(size.x - 132.0, 52.0)
	_boss_name.size.x = size.x
	_banner.size.x = size.x
	_boss_shown = move_toward(_boss_shown, _boss_ratio, delta * 1.5)
	_depth_label.text = "%d m" % int(_depth)
	queue_redraw()


func _draw() -> void:
	# XP bar
	draw_rect(Rect2(0, 0, size.x, 8), Color(0.02, 0.06, 0.1, 0.9))
	draw_rect(Rect2(0, 0, size.x * _xp_shown, 8), CYAN)
	draw_rect(Rect2(0, 8, size.x * _xp_shown, 2), Color(0.45, 0.95, 1.0, 0.35))
	# Boss bar, under the boss's name
	if _boss_visible:
		var bar := Rect2(60, 128, size.x - 180, 12)
		draw_rect(bar.grow(2), Color(0.1, 0.0, 0.02, 0.85))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * _boss_shown, bar.size.y)), Color("FF4D5A"))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * _boss_ratio, 3)), Color(1, 0.8, 0.8, 0.6))
	# Kill counter diamond, left of the number
	var k := Vector2(size.x - 154.0 + 90.0 - _kills_label.get_minimum_size().x - 12.0, 31.0)
	draw_polyline(PackedVector2Array([k + Vector2(-7, 0), k + Vector2(0, -7), k + Vector2(7, 0), k + Vector2(0, 7), k + Vector2(-7, 0)]), Color("E58CFF"), 2.0)
	_draw_grafts()
	_draw_elite_arrows()
	# Depth gauge
	var x := size.x - 18.0
	var bottom := size.y - GAUGE_BOTTOM_MARGIN
	draw_line(Vector2(x, GAUGE_TOP), Vector2(x, bottom), DIM, 3.0)
	var filled_y := lerpf(GAUGE_TOP, bottom, _frac())
	draw_line(Vector2(x, GAUGE_TOP), Vector2(x, filled_y), CYAN, 3.0)
	for i in 6:
		var y := lerpf(GAUGE_TOP, bottom, i / 5.0)
		draw_line(Vector2(x - 6, y), Vector2(x + 6, y), DIM if y > filled_y else CYAN, 1.0)
	# Marker
	draw_colored_polygon(PackedVector2Array([
		Vector2(x - 12, filled_y - 6), Vector2(x - 4, filled_y), Vector2(x - 12, filled_y + 6)]), CYAN)
	# The Leviathan sleeps at the bottom
	var eye := Vector2(x, bottom + 22)
	draw_circle(eye, 9.0, Color(0.9, 0.2, 0.3, 0.25 + 0.15 * sin(Time.get_ticks_msec() / 400.0)))
	draw_circle(eye, 3.5, Color(1.0, 0.45, 0.35))


## Graft slots under the level: empty rings, or the organ's colour with tier pips.
func _draw_grafts() -> void:
	for i in _grafts.size():
		var c := Vector2(26 + i * 34, 64)
		var s: Dictionary = _grafts[i]
		draw_circle(c, 13.0, Color(0.02, 0.06, 0.1, 0.85))
		if s.is_empty():
			draw_arc(c, 13.0, 0, TAU, 24, Color(CYAN, 0.25), 1.5)
			continue
		var col: Color = GraftCatalog.organ(s["id"])["color"]
		var pulse := 0.75 + 0.25 * sin(_t * 3.0 + i)
		draw_circle(c, 18.0, Color(col, 0.12 * pulse))
		draw_circle(c, 7.0, Color(col, 0.9))
		draw_arc(c, 13.0, 0, TAU, 24, col, 2.0)
		for k in int(s["tier"]):
			draw_circle(c + Vector2(-6 + k * 6, 17), 2.0, col)


## Elites off-screen get an arrow on the screen edge in their organ's colour.
func _draw_elite_arrows() -> void:
	var xf := get_viewport().get_canvas_transform()
	var rect := Rect2(Vector2.ZERO, size).grow(-26)
	for e in _elites.duplicate():
		if not is_instance_valid(e) or not e.get(&"elite"):
			_elites.erase(e)
			continue
		var p: Vector2 = xf * e.global_position
		if Rect2(Vector2.ZERO, size).has_point(p):
			continue
		var center := size * 0.5
		var dir := (p - center).normalized()
		var k := minf(absf(rect.size.x * 0.5 / maxf(absf(dir.x), 0.001)), absf(rect.size.y * 0.5 / maxf(absf(dir.y), 0.001)))
		var at := center + dir * k
		var col: Color = GraftCatalog.organ(e.get(&"organ"))["color"]
		var bob := 3.0 * sin(_t * 6.0)
		var tip := at + dir * bob
		draw_circle(tip, 16.0, Color(col, 0.15))
		draw_colored_polygon(PackedVector2Array([tip + dir * 12.0, tip + dir.orthogonal() * 8.0 - dir * 6.0,
			tip - dir.orthogonal() * 8.0 - dir * 6.0]), col)
