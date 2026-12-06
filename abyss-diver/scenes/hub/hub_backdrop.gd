# res://scenes/hub/hub_backdrop.gd
# The hub's living cross-section of the ocean. Surface station and the diver on a cable
# at the top, the water darkening through the zones, the depth scale with the titans'
# depths, your record and last dive marked, and the Leviathan's eye at 500 m.
# `dim` (0..1) fades it behind the Workshop and Daily pages. All drawn in code.
class_name HubBackdrop
extends Control

const DIVER := preload("res://assets/sprites/diver.png")
const JELLY := preload("res://assets/sprites/jelly_sheet.png")
const EEL := preload("res://assets/sprites/eel_sheet.png")
const FONT := preload("res://assets/fonts/Silkscreen-Regular.ttf")
const BODY_FONT := preload("res://assets/fonts/SpaceGrotesk-Medium.ttf")
const CYAN := Color("73F2FF")
const CORAL := Color("FF5A6E")
const GOLD := Color("FFC95A")
const BRASS := Color("F0C060")

var dim: float = 0.0
var target_dim: float = 0.0
var waterline: float = 168.0
var floor_margin: float = 236.0  ## space under 500 m for the lair and the bottom bar
var diver_tint := Color.WHITE
var best_depth: float = 0.0
var last_depth: float = -1.0
var leviathan_kills: int = 0
var start_m: float = 0.0  ## the chosen trench's depth band
var end_m: float = 500.0
var accent := Color(0.45, 0.95, 1.0)  ## the trench Leviathan's glow
var boss_name := "THE LEVIATHAN"
var abyss := Color("010309")  ## deepest water colour for this trench
var modules: Dictionary = {}  ## station module id -> level; the rig grows with them
var dive_progress: float = 0.0  ## 0..1 while the diver drops down the cable into a run

var _t: float = 0.0
var _snow: Array[Vector3] = []  # x, y, size
var _jellies: Array[Dictionary] = []
var _eels: Array[Dictionary] = []
var _bubbles: Array[Vector3] = []
var _gradient: GradientTexture2D


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.16, 0.42, 0.72, 1.0])
	g.colors = PackedColorArray([Color("1F7F98"), Color("11536E"), Color("08203A"), Color("040A16"), Color("010309")])
	_gradient = GradientTexture2D.new()
	_gradient.gradient = g
	_gradient.fill_from = Vector2(0, 0)
	_gradient.fill_to = Vector2(0, 1)
	_gradient.width = 4
	_gradient.height = 256
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 90:
		_snow.append(Vector3(rng.randf() * 540.0, rng.randf() * 1000.0, 1.0 + float(rng.randf() < 0.3)))
	for i in 5:
		_jellies.append({"x": rng.randf_range(60, 480), "d": rng.randf_range(60, 300), "ph": rng.randf() * TAU, "s": rng.randf_range(2.0, 3.0)})
	for i in 2:
		_eels.append({"x": rng.randf() * 540.0, "d": rng.randf_range(260, 420), "v": rng.randf_range(14, 26) * (1.0 if i == 0 else -1.0)})
	for i in 14:
		_bubbles.append(Vector3(rng.randf_range(230, 330), rng.randf() * 400.0, rng.randf_range(1.5, 3.0)))


func depth_to_y(depth_m: float) -> float:
	return lerpf(waterline + 40.0, size.y - floor_margin, clampf((depth_m - start_m) / maxf(end_m - start_m, 1.0), 0.0, 1.0))


func _span(k: float) -> float:
	return start_m + (end_m - start_m) * k


func set_trench(t: Dictionary) -> void:
	start_m = t["start"]
	end_m = t["end"]
	accent = t["boss"]["accent"]
	boss_name = String(t["boss"]["name"]).to_upper()
	var surf: Color = t["surface"]
	var deep: Color = t["abyss"]
	var g := _gradient.gradient
	g.colors = PackedColorArray([Color("1F7F98").lerp(surf.darkened(0.45), 0.35), Color("11536E").lerp(surf.darkened(0.6), 0.4),
		Color("08203A").lerp(deep.lightened(0.1), 0.55), deep.darkened(0.2), Color("010309")])


func _process(delta: float) -> void:
	_t += delta
	dim = move_toward(dim, target_dim, delta * 3.0)
	for i in _snow.size():
		var s := _snow[i]
		s.y += delta * (6.0 + s.z * 4.0)
		s.x += sin(_t * 0.5 + i) * delta * 3.0
		if s.y > size.y:
			s.y = waterline
		_snow[i] = s
	for e in _eels:
		e["x"] = fposmod(float(e["x"]) + float(e["v"]) * delta, 640.0)
	for i in _bubbles.size():
		var b := _bubbles[i]
		b.y -= delta * (30.0 + b.z * 10.0)
		if b.y < 0.0:
			b.y = 400.0
		_bubbles[i] = b
	queue_redraw()


func _draw() -> void:
	var w := size.x
	_draw_sky(w)
	draw_texture_rect(_gradient, Rect2(0, waterline, w, size.y - waterline), false)
	_draw_shafts(w)
	_draw_life(w)
	_draw_lair(w)
	_draw_scale(w)
	_draw_station(w)
	if dim > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.004, 0.016, 0.035, 0.9 * dim))
	if dive_progress > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.0, 0.01, 0.02, smoothstep(0.35, 1.0, dive_progress)))


func _draw_sky(w: float) -> void:
	draw_rect(Rect2(0, 0, w, waterline + 6), Color("06111F"))
	draw_rect(Rect2(0, waterline - 46, w, 52), Color("0C2236"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 26:  # stars
		var p := Vector2(rng.randf() * w, rng.randf() * (waterline - 60))
		var tw := 0.35 + 0.35 * sin(_t * rng.randf_range(0.8, 2.0) + i)
		draw_rect(Rect2(p, Vector2(2, 2)), Color(0.8, 0.9, 1.0, tw))
	draw_circle(Vector2(w * 0.47, 34), 15.0, Color(0.85, 0.93, 1.0, 0.9))  # moon
	draw_circle(Vector2(w * 0.47 + 6, 29), 13.0, Color("06111F"))
	# Waves: two sines and a foam line
	var pts := PackedVector2Array()
	for i in 37:
		var x := w * i / 36.0
		pts.append(Vector2(x, waterline + sin(x * 0.035 + _t * 1.4) * 3.0 + sin(x * 0.011 - _t * 0.7) * 2.0))
	var poly := pts.duplicate()
	poly.append(Vector2(w, waterline + 30))
	poly.append(Vector2(0, waterline + 30))
	draw_colored_polygon(poly, Color("1F7F98"))
	draw_polyline(pts, Color(0.75, 0.97, 1.0, 0.7), 2.0)
	# Moon glitter on the water
	for i in 6:
		var gx := w * 0.47 + sin(_t * 2.0 + i * 1.7) * 18.0
		draw_rect(Rect2(gx - 8, waterline + 6 + i * 5, 16 - i * 2, 2), Color(0.85, 0.95, 1.0, 0.35 - i * 0.05))


func _draw_station(w: float) -> void:
	# Rig on the right: pontoon, deck, crane, blinking lights, cable down to the diver.
	var base := Vector2(w - 150, waterline - 8)
	var steel := Color("0E1B29")
	var edge := Color("2B4A5C")
	draw_rect(Rect2(base + Vector2(-10, 0), Vector2(150, 16)), steel)
	draw_rect(Rect2(base + Vector2(-10, 0), Vector2(150, 3)), edge)
	draw_rect(Rect2(base + Vector2(20, -34), Vector2(70, 34)), steel)  # cabin
	draw_rect(Rect2(base + Vector2(30, -26), Vector2(12, 9)), Color(1.0, 0.82, 0.45, 0.85))  # lit window
	draw_rect(Rect2(base + Vector2(50, -26), Vector2(12, 9)), Color(1.0, 0.82, 0.45, 0.6))
	draw_rect(Rect2(base + Vector2(100, -70), Vector2(6, 70)), steel)  # mast
	var tip := base + Vector2(-60, -88)
	draw_line(base + Vector2(103, -70), tip, edge, 4.0)  # crane arm
	draw_line(base + Vector2(103, -40), tip + Vector2(10, 6), steel, 2.0)
	var blink := 0.5 + 0.5 * sin(_t * 3.0)
	draw_circle(base + Vector2(103, -74), 3.0, Color(1.0, 0.3, 0.3, 0.4 + 0.6 * blink))
	draw_circle(base + Vector2(103, -74), 9.0, Color(1.0, 0.3, 0.3, 0.12 * blink))
	_draw_modules(w, base, steel, edge)
	# Diver on the cable, just under the surface, swaying
	var sway := sin(_t * 0.9) * 6.0
	var diver_pos := Vector2(tip.x + sway * (1.0 - dive_progress), waterline + 70 + sin(_t * 1.3) * 4.0 + dive_progress * dive_progress * 560.0)
	draw_line(tip, diver_pos + Vector2(0, -30), Color(0.6, 0.75, 0.85, 0.7), 1.5)
	# lamp glow, then the diver at 4x
	draw_circle(diver_pos, 70.0, Color(0.55, 0.9, 1.0, 0.06))
	draw_circle(diver_pos, 40.0, Color(0.55, 0.9, 1.0, 0.08))
	var tex_size := Vector2(DIVER.get_width(), DIVER.get_height()) * 4.0
	draw_texture_rect(DIVER, Rect2(diver_pos - tex_size * 0.5, tex_size), false, diver_tint)
	# rising bubbles from the helmet
	for b in _bubbles:
		var bp := Vector2(diver_pos.x + (b.x - 280.0) * 0.12 + sin(_t * 3.0 + b.y) * 3.0, diver_pos.y - 30 - (400.0 - b.y) * 0.18)
		if bp.y > waterline + 6:
			draw_arc(bp, b.z, 0, TAU, 8, Color(0.8, 0.97, 1.0, 0.55), 1.0)


## Station modules bolted onto the rig as they're built (see MetaCatalog.MODULES).
func _draw_modules(w: float, base: Vector2, steel: Color, edge: Color) -> void:
	var lv := func(id: StringName) -> int: return int(modules.get(id, 0))
	var deck := base.y
	var left := base.x - 10.0
	for id in [&"lab", &"drone_bay", &"sonar"]:
		if lv.call(id) > 0:
			left = minf(left, {&"lab": 214.0, &"drone_bay": 296.0, &"sonar": 350.0}[id])
	if left < base.x - 10.0:  # pontoon extension with floats
		draw_rect(Rect2(left, deck, base.x - 10.0 - left, 12), steel)
		draw_rect(Rect2(left, deck, base.x - 10.0 - left, 3), edge)
		for x in range(int(left) + 12, int(base.x) - 10, 36):
			draw_rect(Rect2(x, deck + 12, 18, 6), Color("0A1520"))
	var pulse := 0.5 + 0.5 * sin(_t * 2.0)
	if lv.call(&"lab") > 0:  # glass dome, green glow, a specimen inside
		var c := Vector2(246, deck)
		draw_circle(c, 40.0, Color(0.5, 1.0, 0.6, 0.05 + 0.03 * pulse))
		draw_arc(c, 26.0, PI, TAU, 24, Color(0.7, 1.0, 0.8, 0.8), 2.0)
		draw_colored_polygon(_half_disc(c, 25.0), Color(0.35, 0.9, 0.55, 0.16))
		draw_circle(c + Vector2(0, -9), 6.0 + pulse, Color(0.6, 1.0, 0.5, 0.7))
		if lv.call(&"lab") > 1:
			draw_arc(c + Vector2(-30, 0), 14.0, PI, TAU, 16, Color(0.7, 1.0, 0.8, 0.7), 2.0)
			draw_circle(c + Vector2(-30, -5), 4.0, Color(0.8, 0.6, 1.0, 0.7))
	if lv.call(&"drone_bay") > 0:  # hangar and a drone puttering above it
		draw_rect(Rect2(300, deck - 26, 40, 26), steel)
		draw_rect(Rect2(306, deck - 18, 28, 18), Color(1.0, 0.82, 0.45, 0.35))
		var d := Vector2(320 + sin(_t * 0.8) * 30.0, deck - 52 + sin(_t * 2.2) * 4.0)
		draw_rect(Rect2(d - Vector2(9, 4), Vector2(18, 8)), Color("E0A22E"))
		draw_line(d + Vector2(-12, -6), d + Vector2(12, -6), Color(0.8, 0.8, 0.8, 0.6 + 0.4 * absf(sin(_t * 30.0))), 1.5)
		if lv.call(&"drone_bay") > 1:
			var d2 := Vector2(320 - sin(_t * 0.6) * 26.0, deck - 70 + cos(_t * 1.8) * 4.0)
			draw_rect(Rect2(d2 - Vector2(7, 3), Vector2(14, 6)), Color("E0A22E"))
	if lv.call(&"sonar") > 0:  # lattice mast with sonar rings rolling off the dish
		var top := Vector2(364, deck - 96 - 20 * (int(lv.call(&"sonar")) - 1))
		draw_line(Vector2(358, deck), top, edge, 2.0)
		draw_line(Vector2(370, deck), top, edge, 2.0)
		for k in range(1, 5):
			var y := lerpf(deck, top.y, k / 5.0)
			draw_line(Vector2(lerpf(358, 364, k / 5.0), y), Vector2(lerpf(370, 364, k / 5.0), y), edge, 1.0)
		draw_arc(top, 9.0, PI * 0.1, PI * 0.9, 10, Color(CYAN, 0.9), 2.0)
		for k in 3:
			var r := fposmod(_t * 30.0 + k * 22.0, 66.0)
			draw_arc(top, r, 0, TAU, 32, Color(CYAN, 0.35 * (1.0 - r / 66.0)), 1.5)
	if lv.call(&"beacon") > 0:  # lighthouse light sweeping the sea
		var lamp := Vector2(w - 24, deck - 60 - 14 * int(lv.call(&"beacon")))
		draw_rect(Rect2(lamp.x - 5, lamp.y, 10, deck - lamp.y), steel)
		draw_rect(Rect2(lamp.x - 7, lamp.y - 8, 14, 8), Color(1.0, 0.9, 0.6, 0.9))
		var a := sin(_t * 0.7) * 0.9 + PI
		var beam: float = 260.0 + 60.0 * int(lv.call(&"beacon"))
		draw_colored_polygon(PackedVector2Array([lamp + Vector2(0, -4), lamp + Vector2.from_angle(a - 0.08) * beam,
			lamp + Vector2.from_angle(a + 0.08) * beam]), Color(1.0, 0.92, 0.6, 0.07))
		draw_circle(lamp + Vector2(0, -4), 14.0, Color(1.0, 0.9, 0.6, 0.18))
	if lv.call(&"workshop") > 0:  # welding sparks on the cabin roof, a gear sign
		var roof := base + Vector2(55, -38)
		for k in 4:
			if fmod(_t * 3.0 + k * 0.37, 1.0) < 0.5:
				draw_line(roof, roof + Vector2.from_angle(-PI * 0.5 + (k - 1.5) * 0.5) * (6.0 + k * 2.0), Color(1.0, 0.85, 0.4, 0.9), 1.5)
		draw_circle(base + Vector2(80, -24), 6.0, Color(BRASS, 0.8))
		draw_circle(base + Vector2(80, -24), 2.5, steel)
	var pen: int = lv.call(&"sub_pen")
	if pen > 0:  # a docked sub under the pontoon, bigger with each level
		var sc := 0.8 + 0.2 * pen
		var c := Vector2(base.x + 70, deck + 44 + sin(_t * 1.1) * 2.0)
		draw_line(Vector2(c.x, deck + 14), c + Vector2(0, -12 * sc), Color(0.6, 0.75, 0.85, 0.5), 1.5)
		draw_circle(c + Vector2(-14 * sc, 0), 12 * sc, Color("D99A2B"))
		draw_circle(c + Vector2(14 * sc, 0), 12 * sc, Color("D99A2B"))
		draw_rect(Rect2(c + Vector2(-14, -12) * sc, Vector2(28, 24) * sc), Color("D99A2B"))
		draw_rect(Rect2(c + Vector2(-5, -19) * sc, Vector2(12, 8) * sc), Color("B07A1E"))
		for k in pen:
			draw_circle(c + Vector2(-12 + k * 9, -1) * sc, 3.0 * sc, Color(0.6, 0.95, 1.0, 0.9))


func _half_disc(c: Vector2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 17:
		pts.append(c + Vector2.from_angle(PI + PI * i / 16.0) * r)
	return pts


func _draw_shafts(w: float) -> void:
	for i in 5:
		var x := w * (0.1 + i * 0.22) + sin(_t * 0.3 + i) * 20.0
		var a := 0.05 + 0.025 * sin(_t * 0.6 + i * 2.0)
		draw_colored_polygon(PackedVector2Array([
			Vector2(x, waterline), Vector2(x + 34, waterline),
			Vector2(x + 150, depth_to_y(_span(0.34))), Vector2(x + 40, depth_to_y(_span(0.34)))]),
			Color(0.6, 0.95, 1.0, a))


func _draw_life(w: float) -> void:
	for s in _snow:
		if s.y > waterline + 4:
			var depth_k := clampf((s.y - waterline) / (size.y - waterline), 0.0, 1.0)
			draw_rect(Rect2(Vector2(s.x, s.y), Vector2(s.z, s.z)), Color(0.75, 0.9, 1.0, 0.25 + 0.25 * depth_k))
	# jellies in the twilight, eels in the midnight (silhouettes with glow)
	for j in _jellies:
		var p := Vector2(float(j["x"]) + sin(_t * 0.4 + float(j["ph"])) * 20.0,
			depth_to_y(_span(float(j["d"]) / 500.0)) + sin(_t * 0.8 + float(j["ph"])) * 10.0)
		var frame := int(_t * 3.0 + float(j["ph"])) % 2
		var sc: float = j["s"]
		draw_circle(p, 18.0 * sc * 0.6, Color(0.7, 0.3, 1.0, 0.12))
		draw_texture_rect_region(JELLY, Rect2(p - Vector2(13, 14) * sc * 0.5, Vector2(13, 14) * sc),
			Rect2(frame * 13, 0, 13, 14), Color(1, 1, 1, 0.75))
	for e in _eels:
		var p := Vector2(float(e["x"]) - 50.0, depth_to_y(_span(float(e["d"]) / 500.0)) + sin(_t + float(e["d"])) * 6.0)
		var frame := int(_t * 4.0) % 2
		var flip := float(e["v"]) < 0.0
		var rect := Rect2(p, Vector2(22 * 2.5 * (-1.0 if flip else 1.0), 7 * 2.5))
		draw_circle(p + Vector2(10, 8), 26.0, Color(0.3, 1.0, 0.7, 0.06))
		draw_texture_rect_region(EEL, rect, Rect2(frame * 22, 0, 22, 7), Color(0.55, 0.7, 0.8, 0.55))


func _draw_lair(w: float) -> void:
	var y := depth_to_y(end_m)
	# seabed ridge silhouette
	var ridge := PackedVector2Array([Vector2(0, size.y)])
	for i in 13:
		var x := w * i / 12.0
		ridge.append(Vector2(x, y + 50 + sin(i * 1.7) * 14.0 + (24.0 if i % 3 == 0 else 0.0)))
	ridge.append(Vector2(w, size.y))
	draw_colored_polygon(ridge, Color("01040A"))
	# The coiled body, barely visible
	for k in 3:
		draw_arc(Vector2(w * 0.5, y + 34), 120.0 - k * 26.0, PI * (1.1 + k * 0.1), PI * (1.9 - k * 0.05), 32,
			Color(accent.darkened(0.2), 0.05 + 0.02 * k), 14.0 - k * 3.0)
	var slain := leviathan_kills > 0
	var c := Vector2(w * 0.5, y + 6)
	if slain:
		draw_line(c + Vector2(-22, 0), c + Vector2(-6, 0), Color(GOLD, 0.6), 3.0)
		draw_line(c + Vector2(6, 0), c + Vector2(22, 0), Color(GOLD, 0.6), 3.0)
		_text_center("%s SLAIN x%d" % [boss_name.trim_prefix("THE "), leviathan_kills], c + Vector2(0, 40), 12, Color(GOLD, 0.85))
		return
	# Eyes: slow breathing glow, blink every ~5 s
	var blink := fposmod(_t, 5.2)
	var open := 1.0 if blink > 0.25 else absf(blink - 0.125) / 0.125
	var breathe := 0.6 + 0.4 * sin(_t * 1.3)
	for s in [-1.0, 1.0]:
		var e: Vector2 = c + Vector2(s * 26.0, 0)
		draw_circle(e, 34.0, Color(1.0, 0.25, 0.3, 0.07 * breathe))
		draw_circle(e, 16.0, Color(1.0, 0.3, 0.35, 0.16 * breathe))
		draw_set_transform(e, 0.0, Vector2(1.0, maxf(open, 0.08)))
		draw_circle(Vector2.ZERO, 7.0, Color(1.0, 0.45, 0.4))
		draw_rect(Rect2(-1.2, -6, 2.4, 12), Color(0.15, 0.0, 0.02))
		draw_set_transform(Vector2.ZERO)
	_text_center("%s WAITS" % boss_name, c + Vector2(0, 46), 12, Color(CORAL, 0.75))


func _draw_scale(w: float) -> void:
	var x := 28.0
	var top := depth_to_y(start_m)
	var bottom := depth_to_y(end_m)
	draw_line(Vector2(x, top), Vector2(x, bottom), Color(CYAN, 0.25), 2.0)
	for i in 11:
		var d := _span(i / 10.0)
		var y := depth_to_y(d)
		var major := i % 2 == 0
		draw_line(Vector2(x - (6 if major else 3), y), Vector2(x + (6 if major else 3), y), Color(CYAN, 0.5 if major else 0.25), 1.5)
		if major and i > 0:
			draw_string(FONT, Vector2(x + 10, y + 4), _metres(d), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(CYAN, 0.55))
	if start_m > 0.0:
		_text_center("%s OF WATER ABOVE" % _metres(start_m), Vector2(w * 0.5, top - 12), 10, Color(CYAN, 0.45))
	# zone names on the right edge
	for z in [[_span(0.0), _span(0.3), "UPPER"], [_span(0.3), _span(0.7), "MIDDLE"], [_span(0.7), _span(1.0), "FLOOR"]]:
		var y: float = (depth_to_y(z[0]) + depth_to_y(z[1])) * 0.5
		draw_string(FONT, Vector2(w - 16 - FONT.get_string_size(z[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x, y),
			z[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.75, 0.9, 1.0, 0.28))
	# titans along the way
	for d in [_span(0.25), _span(0.5), _span(0.75)]:
		var y := depth_to_y(d)
		var reached: bool = best_depth >= d
		var c := Vector2(x, y)
		draw_circle(c, 7.0, Color("06111F"))
		draw_arc(c, 7.0, 0, TAU, 16, Color(BRASS, 0.9 if reached else 0.35), 2.0)
		draw_circle(c, 2.5, Color(BRASS, 0.9 if reached else 0.3))
	# last dive and record markers
	var near := (end_m - start_m) * 0.012
	if last_depth >= start_m and last_depth <= end_m and absf(last_depth - best_depth) > near:
		_marker(last_depth, Color(CORAL, 0.8), "LAST %s" % _metres(last_depth), 0.0)
	if best_depth > start_m:
		var to_go := int(end_m - best_depth)
		var label := "RECORD %s" % _metres(best_depth) + ("  ·  %d m to go" % to_go if to_go > 0 else "")
		_marker(best_depth, CYAN, label, 1.0)


func _marker(depth: float, color: Color, label: String, pulse: float) -> void:
	var y := depth_to_y(depth)
	var x := 28.0
	var dash := 10.0
	var p := x + 10.0
	while p < size.x - 20.0:
		draw_line(Vector2(p, y), Vector2(minf(p + dash, size.x - 20.0), y), Color(color, 0.35), 1.0)
		p += dash * 2.0
	var k := 0.7 + 0.3 * sin(_t * 2.5) * pulse
	draw_colored_polygon(PackedVector2Array([Vector2(x - 12, y - 7), Vector2(x - 2, y), Vector2(x - 12, y + 7)]), Color(color, k))
	var tw := FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	var box := Rect2(Vector2(size.x * 0.5 - tw * 0.5 - 10, y - 11), Vector2(tw + 20, 22))
	draw_rect(box, Color(0.01, 0.04, 0.08, 0.85))
	draw_rect(box, Color(color, 0.6), false, 1.0)
	draw_string(FONT, box.position + Vector2(10, 15), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, color)


func _metres(d: float) -> String:
	var n := int(d)
	return ("%d,%03d m" % [n / 1000, n % 1000]) if n >= 1000 else "%d m" % n


func _text_center(text: String, at: Vector2, font_size: int, color: Color) -> void:
	var tw := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(FONT, at - Vector2(tw * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
