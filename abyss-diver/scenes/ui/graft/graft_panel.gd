# res://scenes/ui/graft/graft_panel.gd
# The graft draft. An organ was harvested: show it beating, say what it does and what it
# pairs with, then let the player sew it into a slot (graft / deepen / replace) or
# dissolve it for hull. Answers with EventBus.graft_answered(slot or -1).
extends Control

var _system: GraftSystem
var _organ: StringName
var _box: Control
var _t: float = 0.0
var _locked_until: int = 0  ## ignore taps for a moment so a stray thumb can't pick a slot


func setup(system: GraftSystem) -> void:
	_system = system


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	EventBus.graft_offered.connect(_show)


func _process(delta: float) -> void:
	_t += delta


func _show(id: StringName) -> void:
	_organ = id
	if _box:
		_box.queue_free()
	_box = Control.new()
	_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_box)
	var o := GraftCatalog.organ(id)
	var col: Color = o["color"]
	var w := size.x
	UiKit.dim(_box, 0.8)
	var view := _OrganView.new()
	view.color = col
	view.position = Vector2(w * 0.5 - 100, 86)
	view.size = Vector2(200, 200)
	_box.add_child(view)
	_text("ORGAN HARVESTED", Vector2(0, 96), w, 14, UiKit.MUTED)
	_text(String(o["name"]).to_upper(), Vector2(0, 262), w, 30, col)
	_text(o["trigger"], Vector2(0, 302), w, 12, Color(col, 0.7))
	for i in GraftCatalog.MAX_TIER:
		var cur := _system.tier(id)
		var c := col if i == cur else Color(UiKit.MUTED, 0.75 if i > cur else 0.4)
		_text("%s  %s" % ["I".repeat(i + 1), o["tiers"][i]], Vector2(0, 328 + i * 22), w, 14, c, false)
	var pairs := []
	for h in GraftCatalog.HYBRIDS:
		if h["a"] == id or h["b"] == id:
			var other: StringName = h["b"] if h["a"] == id else h["a"]
			pairs.append("%s = %s" % [GraftCatalog.organ(other)["name"], h["name"]])
	_text("PAIRS WITH:  " + "   ·   ".join(pairs), Vector2(20, 404), w - 40, 12, Color(UiKit.GOLD, 0.8), false)

	# slots
	var n := _system.slots.size()
	var cw := minf(150.0, (w - 40.0 - (n - 1) * 10.0) / n)
	var x0 := (w - (cw * n + (n - 1) * 10.0)) * 0.5
	for i in n:
		_slot_card(i, Rect2(x0 + i * (cw + 10.0), 456, cw, 230), col)
	if n < 4:
		_text("More slots: build the Bio Lab at the station", Vector2(0, 700), w, 12, Color(UiKit.MUTED, 0.6), false)
	var dissolve := UiKit.button("DISSOLVE  ·  HEAL 30%", UiKit.MUTED, false, 300.0)
	dissolve.custom_minimum_size.y = 48
	dissolve.add_theme_font_size_override(&"font_size", 15)
	dissolve.position = Vector2(w * 0.5 - 150, 740)
	dissolve.size = Vector2(300, 48)
	dissolve.pressed.connect(_answer.bind(-1))
	_box.add_child(dissolve)
	visible = true
	_locked_until = Time.get_ticks_msec() + 350
	_box.modulate.a = 0.0
	_box.create_tween().tween_property(_box, ^"modulate:a", 1.0, 0.2)
	Sfx.play(&"ding", 0.8)


func _slot_card(i: int, r: Rect2, col: Color) -> void:
	var s: Dictionary = _system.slots[i]
	var panel := Panel.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.02, 0.07, 0.12, 0.92)
	st.border_color = Color(UiKit.CYAN, 0.35) if s.is_empty() else Color(GraftCatalog.organ(s["id"])["color"], 0.6)
	st.set_border_width_all(2)
	st.set_corner_radius_all(14)
	panel.add_theme_stylebox_override(&"panel", st)
	panel.position = r.position
	panel.size = r.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(panel)
	_text("SLOT %d" % (i + 1), r.position + Vector2(0, 10), r.size.x, 11, UiKit.MUTED)
	if s.is_empty():
		_text("EMPTY", r.position + Vector2(0, 70), r.size.x, 14, Color(UiKit.CYAN, 0.5))
	else:
		var g := GraftCatalog.organ(s["id"])
		var dot := _Dot.new()
		dot.color = g["color"]
		dot.position = r.position + Vector2(r.size.x * 0.5 - 20, 34)
		dot.size = Vector2(40, 40)
		_box.add_child(dot)
		_text(String(g["name"]).to_upper(), r.position + Vector2(4, 80), r.size.x - 8, 11, g["color"])
		_text("TIER %s" % "I".repeat(int(s["tier"])), r.position + Vector2(0, 98), r.size.x, 11, UiKit.MUTED)
	var action := _system.action_for(_organ, i)
	var wakes := _system.hybrids_if(_organ, i)
	if not wakes.is_empty():
		_text("WAKES", r.position + Vector2(0, 126), r.size.x, 10, UiKit.GOLD)
		_text(String(wakes[0]["name"]).to_upper(), r.position + Vector2(0, 142), r.size.x, 13, UiKit.GOLD)
	var lost := _system.hybrids_lost_if(_organ, i)
	if not lost.is_empty():
		_text("LOSES " + String(lost[0]["name"]).to_upper(), r.position + Vector2(0, 162 if not wakes.is_empty() else 134), r.size.x, 10, UiKit.CORAL)
	var label: String = {"graft": "GRAFT", "deepen": "DEEPEN %s" % "I".repeat(_system.tier(_organ) + 1),
		"replace": "REPLACE", "maxed": "MAXED"}[action]
	var b := UiKit.button(label, col if action != "replace" else UiKit.CORAL, action != "replace", r.size.x - 16)
	b.custom_minimum_size = Vector2(r.size.x - 16, 44)
	b.add_theme_font_size_override(&"font_size", 13)
	b.position = r.position + Vector2(8, r.size.y - 56)
	b.size = Vector2(r.size.x - 16, 44)
	b.disabled = action == "maxed"
	b.pressed.connect(_answer.bind(i))
	_box.add_child(b)


func _text(t: String, pos: Vector2, width: float, font_size: int, color: Color, title := true) -> Label:
	var l := UiKit.label(t, font_size, color, title)
	l.position = pos
	l.size = Vector2(width, font_size + 8)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if not title else TextServer.AUTOWRAP_OFF
	l.add_theme_constant_override(&"outline_size", 6)
	l.add_theme_color_override(&"font_outline_color", Color(0, 0.02, 0.05, 0.9))
	_box.add_child(l)
	return l


func _answer(index: int) -> void:
	if not visible or Time.get_ticks_msec() < _locked_until:
		return
	visible = false
	_organ = &""
	EventBus.graft_answered.emit(index)


class _OrganView extends Control:
	var color := Color.WHITE
	var _t := 0.0
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()
	func _draw() -> void:
		OrganPickup.draw_organ(self, size * 0.5 + Vector2(0, 10), 2.4, color, _t)


class _Dot extends Control:
	var color := Color.WHITE
	func _draw() -> void:
		draw_circle(size * 0.5, 18.0, Color(color, 0.2))
		draw_circle(size * 0.5, 10.0, color)
