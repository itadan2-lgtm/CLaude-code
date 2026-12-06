# res://scenes/hub/hub_widgets.gd
# Hand-drawn hub widgets. Each one is a small Control with its own _draw, so the hub
# reads as instruments and objects (dials, sockets, a string of pearls, a salvage sub)
# instead of rows of buttons.
class_name HubWidgets
extends RefCounted

const FONT := preload("res://assets/fonts/Silkscreen-Regular.ttf")
const CYAN := Color("73F2FF")
const BRASS := Color("F0C060")
const GOLD := Color("FFC95A")
const CORAL := Color("FF5A6E")
const INK := Color("F2FAFF")
const NAVY := Color("071628")


static func text_center(ci: CanvasItem, text: String, at: Vector2, size: int, color: Color) -> void:
	var w := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	ci.draw_string(FONT, at - Vector2(w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


## Brass pressure dial: 5 segments over a 270° sweep, needle at the current level.
class Dial extends Control:
	var level: int = 0
	var max_level: int = 5
	var color := CYAN
	var _shown: float = 0.0

	func _ready() -> void:
		custom_minimum_size = Vector2(84, 84)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_shown = move_toward(_shown, float(level), delta * 4.0)
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 4.0
		draw_circle(c, r + 3.0, Color("0A1A28"))
		draw_arc(c, r + 3.0, 0, TAU, 40, Color(BRASS, 0.75), 2.5, true)
		var a0 := PI * 0.75
		var span := PI * 1.5
		var seg := span / max_level
		for i in max_level:
			var on := i < level
			draw_arc(c, r - 6.0, a0 + seg * i + 0.06, a0 + seg * (i + 1) - 0.06, 10,
				Color(color, 0.95) if on else Color(color, 0.14), 7.0, true)
		var a := a0 + span * (_shown / max_level)
		draw_line(c, c + Vector2.from_angle(a) * (r - 14.0), CORAL, 2.5, true)
		draw_circle(c, 5.0, BRASS)
		HubWidgets.text_center(self, "%d/%d" % [level, max_level], c + Vector2(0, r - 2.0), 11, Color(INK, 0.8))


## Round brass socket for a gear slot. Shows the equipped item's initials or a "+".
class Socket extends Button:
	var label := "MOD"
	var item_name := ""
	var selected := false
	var _t: float = 0.0

	func _ready() -> void:
		custom_minimum_size = Vector2(92, 112)
		flat = true
		focus_mode = Control.FOCUS_NONE

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var c := Vector2(size.x * 0.5, 44)
		var glow := 0.5 + 0.5 * sin(_t * 3.0)
		if selected:
			draw_circle(c, 46.0, Color(CYAN, 0.08 + 0.06 * glow))
		draw_circle(c, 38.0, Color("0A1A28"))
		draw_arc(c, 38.0, 0, TAU, 40, BRASS if item_name != "" else Color(BRASS, 0.5), 3.0, true)
		draw_arc(c, 31.0, 0, TAU, 40, Color(BRASS, 0.25), 1.0, true)
		for i in 6:  # bolts
			draw_circle(c + Vector2.from_angle(TAU * i / 6.0) * 34.5, 1.6, Color(BRASS, 0.7))
		if item_name == "":
			draw_line(c + Vector2(-9, 0), c + Vector2(9, 0), Color(INK, 0.5), 2.0)
			draw_line(c + Vector2(0, -9), c + Vector2(0, 9), Color(INK, 0.5), 2.0)
		else:
			var initials := ""
			for word in item_name.split(" "):
				initials += word.substr(0, 1)
			HubWidgets.text_center(self, initials, c + Vector2(0, 7), 20, CYAN)
		HubWidgets.text_center(self, label, Vector2(size.x * 0.5, 100), 12, CYAN if selected else Color(INK, 0.6))


## The 7-day streak as pearls on a sagging string. Claimed pearls glow, today's pulses,
## day 7 is a big gold one.
class PearlString extends Control:
	var claimed: int = 0  ## pearls already lit
	var today_index: int = -1  ## pearl that can be claimed now, -1 if none
	var rewards: Array[int] = []
	var _t: float = 0.0

	func _ready() -> void:
		custom_minimum_size = Vector2(0, 150)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _point(k: float) -> Vector2:
		var x := lerpf(30.0, size.x - 30.0, k)
		return Vector2(x, 34.0 + 64.0 * (1.0 - pow(2.0 * k - 1.0, 2.0)))

	func _draw() -> void:
		var pts := PackedVector2Array()
		for i in 41:
			pts.append(_point(i / 40.0))
		draw_polyline(pts, Color(0.8, 0.85, 0.9, 0.35), 1.5, true)
		draw_circle(_point(0.0), 4.0, Color(BRASS, 0.8))
		draw_circle(_point(1.0), 4.0, Color(BRASS, 0.8))
		for i in 7:
			var p := _point((i + 0.5) / 7.0)
			var big := i == 6
			var r := 15.0 if big else 11.0
			var lit := i < claimed
			var now := i == today_index
			var base := GOLD if big else Color(0.88, 0.95, 1.0)
			if lit or now:
				var pulse := 0.6 + 0.4 * sin(_t * 4.0) if now else 1.0
				draw_circle(p, r * 2.4, Color(base, 0.10 * pulse))
				draw_circle(p, r * 1.5, Color(base, 0.16 * pulse))
			draw_circle(p, r, base if lit else (Color(base, 0.55) if now else Color(base, 0.12)))
			if lit or now:
				draw_circle(p + Vector2(-r * 0.35, -r * 0.35), r * 0.3, Color(1, 1, 1, 0.8))  # shine
			draw_arc(p, r, 0, TAU, 24, Color(base, 0.9 if (lit or now) else 0.3), 1.5, true)
			var label := "%d" % rewards[i] if i < rewards.size() else ""
			HubWidgets.text_center(self, label, p + Vector2(0, r + 18.0), 11, Color(INK, 0.85 if now else 0.45))
			HubWidgets.text_center(self, "D%d" % (i + 1), p + Vector2(0, -r - 8.0), 9, Color(INK, 0.35))


## The salvage drone: a little yellow sub with a spinning prop, and a glass tank that
## fills with gold as the hours pass (12 h cap).
class Drone extends Control:
	var fill: float = 0.0  ## 0..1
	var _t: float = 0.0

	func _ready() -> void:
		custom_minimum_size = Vector2(190, 150)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var bob := sin(_t * 1.5) * 3.0
		var c := Vector2(70, 70 + bob)
		# light cone ahead
		draw_colored_polygon(PackedVector2Array([c + Vector2(-44, -4), c + Vector2(-120, -40), c + Vector2(-120, 36)]),
			Color(1.0, 0.9, 0.6, 0.06))
		# hull
		draw_circle(c + Vector2(-20, 0), 22.0, Color("E0A22E"))
		draw_circle(c + Vector2(20, 0), 22.0, Color("E0A22E"))
		draw_rect(Rect2(c + Vector2(-20, -22), Vector2(40, 44)), Color("E0A22E"))
		draw_rect(Rect2(c + Vector2(-8, -34), Vector2(22, 14)), Color("C88A1E"))  # tower
		draw_line(c + Vector2(4, -34), c + Vector2(4, -46), Color("8A6A2A"), 2.0)  # periscope
		draw_line(c + Vector2(4, -46), c + Vector2(-4, -46), Color("8A6A2A"), 2.0)
		draw_circle(c + Vector2(-16, -2), 9.0, Color("0A1A28"))  # porthole
		draw_circle(c + Vector2(-16, -2), 6.0, Color(0.6, 0.95, 1.0, 0.85))
		draw_arc(c + Vector2(-16, -2), 9.0, 0, TAU, 20, Color("8A6A2A"), 2.0)
		draw_circle(c + Vector2(14, 4), 3.0, Color("8A6A2A"))
		# prop
		var prop := c + Vector2(44, 0)
		var blade := absf(sin(_t * 20.0)) * 12.0 + 2.0
		draw_rect(Rect2(prop + Vector2(-2, -blade), Vector2(4, blade * 2.0)), Color(0.75, 0.75, 0.7, 0.8))
		# tank
		var tank := Rect2(Vector2(140, 14), Vector2(36, 112))
		draw_rect(tank, Color("0A1A28"))
		var h := tank.size.y * clampf(fill, 0.0, 1.0)
		var liquid := Rect2(tank.position + Vector2(0, tank.size.y - h), Vector2(tank.size.x, h))
		draw_rect(liquid, Color(GOLD, 0.75))
		if h > 4.0:
			var top := liquid.position.y
			var wave := PackedVector2Array()
			for i in 9:
				var x := tank.position.x + tank.size.x * i / 8.0
				wave.append(Vector2(x, top + sin(_t * 3.0 + i) * 1.5))
			draw_polyline(wave, Color(1, 0.95, 0.75, 0.9), 2.0)
		draw_rect(tank, Color(0.7, 0.85, 0.95, 0.6), false, 2.0)
		for i in range(1, 4):
			var y := tank.position.y + tank.size.y * i / 4.0
			draw_line(Vector2(tank.position.x, y), Vector2(tank.position.x + 8, y), Color(INK, 0.35), 1.0)
		HubWidgets.text_center(self, "12h", Vector2(158, 10), 10, Color(INK, 0.4))
		draw_line(c + Vector2(42, 10), Vector2(140, 110), Color(0.5, 0.6, 0.7, 0.5), 2.0)  # hose


## Treasure chest: glows and its lid rattles when ready, sits open and empty when not.
class Chest extends Control:
	var is_open := true
	var _t: float = 0.0

	func _ready() -> void:
		custom_minimum_size = Vector2(150, 130)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var c := Vector2(size.x * 0.5, 78)
		var brass := Color("C8923A")
		var dark := Color("6B4320")
		if is_open:
			var p := 0.7 + 0.3 * sin(_t * 3.0)
			draw_circle(c, 64.0, Color(GOLD, 0.08 * p))
			draw_circle(c, 40.0, Color(GOLD, 0.12 * p))
			for i in 6:
				var a := _t * 0.4 + TAU * i / 6.0
				draw_line(c, c + Vector2.from_angle(a) * 70.0, Color(GOLD, 0.08 * p), 5.0)
		draw_rect(Rect2(c + Vector2(-34, -6), Vector2(68, 38)), dark)
		draw_rect(Rect2(c + Vector2(-30, -2), Vector2(60, 30)), brass)
		draw_rect(Rect2(c + Vector2(-24, -2), Vector2(4, 30)), dark)
		draw_rect(Rect2(c + Vector2(20, -2), Vector2(4, 30)), dark)
		if is_open:
			var rattle := sin(_t * 18.0) * 1.5 if fmod(_t, 2.4) < 0.4 else 0.0
			draw_set_transform(c + Vector2(0, -6), rattle * 0.03)
			draw_rect(Rect2(Vector2(-36, -20), Vector2(72, 20)), dark)
			draw_rect(Rect2(Vector2(-32, -16), Vector2(64, 13)), brass.lightened(0.15))
			draw_rect(Rect2(Vector2(-5, -8), Vector2(10, 14)), GOLD)
			draw_set_transform(Vector2.ZERO)
		else:
			draw_colored_polygon(PackedVector2Array([c + Vector2(-36, -6), c + Vector2(36, -6), c + Vector2(30, -40), c + Vector2(-30, -40)]), dark)
			draw_rect(Rect2(c + Vector2(-26, -4), Vector2(52, 4)), Color(0, 0, 0, 0.6))


## Tab glyphs: helmet (home), wrench (workshop), sun-pearl (daily).
class TabIcon extends Control:
	var kind := "home"
	var color := CYAN

	func _ready() -> void:
		custom_minimum_size = Vector2(32, 30)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		match kind:
			"home":
				draw_arc(c, 11.0, 0, TAU, 24, color, 2.5, true)
				draw_circle(c + Vector2(0, -1), 5.0, Color(color, 0.5))
				draw_line(c + Vector2(-11, 9), c + Vector2(11, 9), color, 2.5)
			"workshop":
				draw_line(c + Vector2(-9, 9), c + Vector2(5, -5), color, 3.5)
				draw_arc(c + Vector2(7, -7), 6.0, PI * 0.1, PI * 1.6, 12, color, 3.0)
			"chart":
				draw_arc(c, 12.0, 0, TAU, 24, color, 2.0, true)
				draw_arc(c, 6.0, 0, TAU, 16, Color(color, 0.6), 1.5, true)
				draw_line(c, c + Vector2.from_angle(-0.7) * 12.0, color, 2.0)
				draw_circle(c + Vector2(5, 5), 2.5, color)
			"station":
				draw_line(c + Vector2(-13, 8), c + Vector2(13, 8), color, 3.0)
				draw_rect(Rect2(c + Vector2(-9, -2), Vector2(10, 10)), color)
				draw_line(c + Vector2(7, 8), c + Vector2(7, -12), color, 2.0)
				draw_line(c + Vector2(7, -12), c + Vector2(-6, -8), color, 2.0)
			"daily":
				draw_circle(c, 7.0, Color(color, 0.85))
				for i in 8:
					var d := Vector2.from_angle(TAU * i / 8.0)
					draw_line(c + d * 10.0, c + d * 14.0, color, 2.0)


## A small material gem (station costs, the materials row).
class Gem extends Control:
	var color := Color.WHITE
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.45
		draw_circle(c, r * 1.6, Color(color, 0.12))
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.8, 0), c + Vector2(0, r), c + Vector2(-r * 0.8, 0)]), color)
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r * 0.6), c + Vector2(r * 0.3, 0), c + Vector2(0, r * 0.2), c + Vector2(-r * 0.3, 0)]), Color(1, 1, 1, 0.5))


## The sonar chart: a seabed profile falling away to the right, one pin per trench.
class ChartMap extends Control:
	var pins: Array[Dictionary] = []  ## {pos, color, locked, selected, course, cleared}
	var _t := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(0.01, 0.05, 0.08, 0.85))
		for x in range(0, int(size.x), 32):
			draw_line(Vector2(x, 0), Vector2(x, size.y), Color(CYAN, 0.05), 1.0)
		for y in range(0, int(size.y), 32):
			draw_line(Vector2(0, y), Vector2(size.x, y), Color(CYAN, 0.05), 1.0)
		# sonar sweep from the station at top-left
		var origin := Vector2(18, 14)
		var a := fmod(_t * 0.6, 1.0) * PI * 0.5
		draw_colored_polygon(PackedVector2Array([origin, origin + Vector2.from_angle(a - 0.12) * 900.0,
			origin + Vector2.from_angle(a) * 900.0]), Color(CYAN, 0.05))
		draw_circle(origin, 4.0, BRASS)
		# seabed: a jagged profile through the pins, filled below
		var pts := PackedVector2Array([Vector2(0, 24)])
		for p in pins:
			pts.append(p["pos"] + Vector2(-30, 14))
			pts.append(p["pos"] + Vector2(28, 18))
		pts.append(Vector2(size.x, size.y - 6))
		var fill := pts.duplicate()
		fill.append(Vector2(size.x, size.y))
		fill.append(Vector2(0, size.y))
		draw_colored_polygon(fill, Color(0.02, 0.09, 0.13, 0.9))
		draw_polyline(pts, Color(CYAN, 0.55), 2.0)
		# course line from the station down to the chosen pin
		for p in pins:
			if p["course"]:
				var segs := 18
				for i in segs:
					if i % 2 == 0:
						draw_line(origin.lerp(p["pos"], float(i) / segs), origin.lerp(p["pos"], float(i + 1) / segs), Color(GOLD, 0.6), 1.5)
		for p in pins:
			var c: Vector2 = p["pos"]
			var col: Color = Color(0.4, 0.5, 0.6) if p["locked"] else p["color"]
			if p["selected"]:
				draw_circle(c, 22.0 + 3.0 * sin(_t * 4.0), Color(col, 0.15))
				draw_arc(c, 18.0, 0, TAU, 32, col, 2.0)
			draw_circle(c, 9.0, Color(0.01, 0.05, 0.08))
			draw_circle(c, 6.0, Color(col, 0.35 if p["locked"] else 0.95))
			if p["locked"]:
				draw_rect(Rect2(c + Vector2(-4, -2), Vector2(8, 7)), Color(0.6, 0.7, 0.8))
				draw_arc(c + Vector2(0, -3), 3.0, PI, TAU, 8, Color(0.6, 0.7, 0.8), 1.5)
			if p["cleared"]:
				draw_circle(c + Vector2(9, -9), 4.0, GOLD)
			if p["course"]:
				draw_line(c + Vector2(0, -10), c + Vector2(0, -30), GOLD, 2.0)
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -30), c + Vector2(12, -26), c + Vector2(0, -22)]), GOLD)
