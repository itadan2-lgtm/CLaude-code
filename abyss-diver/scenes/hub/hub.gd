# res://scenes/hub/hub.gd
# The surface station between dives, in three tabs over one living backdrop:
#   HOME      the ocean cross-section: your station, your diver on the cable, the depth
#             scale with your record and last dive, the Leviathan's eyes at 500 m. DESCEND.
#   WORKSHOP  your diver on a lit pedestal, gear sockets either side, upgrades as dials.
#   DAILY     the streak as a string of pearls, the salvage drone's tank, the daily chest.
# All state lives in SaveData; this draws it and calls SaveData's buy/claim methods, then
# rebuilds the open page on SaveData.changed.
extends Control

const RUN_SCENE := "res://scenes/main/run.tscn"
const DIVER_TEX := preload("res://assets/sprites/diver.png")
const PAD := 22.0
const TAB_H := 88.0
const TABS := [["home", "HOME"], ["chart", "CHART"], ["station", "STATION"], ["workshop", "GEAR"], ["daily", "DAILY"]]

var _backdrop: HubBackdrop
var _pages: Dictionary = {}  # tab id -> Control
var _tab := "home"
var _tab_buttons: Dictionary = {}  # tab id -> {button, icon, label, badge}
var _salvage_label: Label
var _energy_pips: Array[ColorRect] = []
var _energy_eta: Label
var _refill: Button
var _dive: Button
var _toast: Label
var _shown_salvage: float = -1.0
var _diver_index: int = 0
var _slot: StringName = &"mod"
var _chart_pick: StringName = &""  ## trench shown on the chart page


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	GameSpeed.set_speed(1.0)
	Sfx.play_ambient(-18.0)
	get_tree().paused = false
	_diver_index = maxi(MetaCatalog.DIVERS.find(MetaCatalog.diver(SaveData.diver)), 0)
	_backdrop = HubBackdrop.new()
	_backdrop.floor_margin = 322.0
	add_child(_backdrop)
	for t in TABS:
		var page := Control.new()
		page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		page.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(page)
		_pages[t[0]] = page
	_build_top_bar()
	_build_tab_bar()
	_toast = UiKit.label("", 24, UiKit.GOLD)
	_toast.size = Vector2(540, 40)
	_toast.add_theme_constant_override(&"outline_size", 10)
	_toast.add_theme_color_override(&"font_outline_color", Color(0, 0.02, 0.05))
	_toast.modulate.a = 0.0
	add_child(_toast)
	_rebuild()
	_show_tab("home", false)
	SaveData.changed.connect(_rebuild)


func _process(delta: float) -> void:
	if _shown_salvage < 0.0:
		_shown_salvage = SaveData.salvage
	_shown_salvage = move_toward(_shown_salvage, SaveData.salvage,
		maxf(absf(SaveData.salvage - _shown_salvage) * 4.0, 30.0) * delta)
	_salvage_label.text = "%d" % int(_shown_salvage)
	var eta := SaveData.energy_eta()
	_energy_eta.text = "+1 in %d:%02d" % [int(eta) / 60, int(eta) % 60] if eta > 0.0 else "FULL"
	if Engine.get_process_frames() % 30 == 0:
		_refresh_energy()
		_refresh_badges()


# --- Chrome: top pills, tab bar ------------------------------------------------------

func _pill(rect: Rect2, color: Color) -> Panel:
	var p := Panel.new()
	p.position = rect.position
	p.size = rect.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.01, 0.04, 0.08, 0.72)
	st.border_color = Color(color, 0.45)
	st.set_border_width_all(2)
	st.set_corner_radius_all(int(rect.size.y * 0.5))
	p.add_theme_stylebox_override(&"panel", st)
	add_child(p)
	return p


func _build_top_bar() -> void:
	var sal := _pill(Rect2(PAD - 6, 14, 168, 42), UiKit.GOLD)
	var diamond := _Diamond.new()
	diamond.position = Vector2(10, 0)
	diamond.size = Vector2(22, 42)
	sal.add_child(diamond)
	_salvage_label = UiKit.label("0", 22, UiKit.GOLD)
	_salvage_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_salvage_label.position = Vector2(40, 7)
	_salvage_label.size = Vector2(120, 28)
	sal.add_child(_salvage_label)

	var en := _pill(Rect2(540 - PAD + 6 - 176, 14, 176, 42), UiKit.CYAN)
	for i in SaveData.ENERGY_CAP:
		var pip := ColorRect.new()
		pip.position = Vector2(16 + i * 15, 10)
		pip.size = Vector2(10, 22)
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		en.add_child(pip)
		_energy_pips.append(pip)
	_energy_eta = UiKit.label("", 11, UiKit.MUTED)
	_energy_eta.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_energy_eta.position = Vector2(88, 13)
	_energy_eta.size = Vector2(76, 16)
	en.add_child(_energy_eta)
	_refill = UiKit.button("", UiKit.BRASS, false, 176.0)
	_refill.custom_minimum_size = Vector2(176, 30)
	_refill.add_theme_font_size_override(&"font_size", 12)
	_refill.position = Vector2(540 - PAD + 6 - 176, 62)
	_refill.size = Vector2(176, 30)
	_refill.pressed.connect(_on_refill)
	add_child(_refill)


func _build_tab_bar() -> void:
	var bar := _TabBarBg.new()
	bar.position = Vector2(0, 960 - TAB_H)
	bar.size = Vector2(540, TAB_H)
	add_child(bar)
	var w := 540.0 / TABS.size()
	for i in TABS.size():
		var id: String = TABS[i][0]
		var b := Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.position = Vector2(i * w, 960 - TAB_H)
		b.size = Vector2(w, TAB_H)
		b.pressed.connect(_on_tab.bind(id))
		add_child(b)
		var icon := HubWidgets.TabIcon.new()
		icon.kind = id
		icon.position = Vector2(w * 0.5 - 16, 14)
		icon.size = Vector2(32, 30)
		b.add_child(icon)
		var l := UiKit.label(TABS[i][1], 11, UiKit.MUTED)
		l.position = Vector2(0, 50)
		l.size = Vector2(w, 18)
		b.add_child(l)
		var badge := _Badge.new()
		badge.position = Vector2(w * 0.5 + 12, 10)
		badge.size = Vector2(12, 12)
		b.add_child(badge)
		_tab_buttons[id] = {"button": b, "icon": icon, "label": l, "badge": badge}


func _on_tab(id: String) -> void:
	if id == _tab:
		return
	Sfx.play(&"click")
	_show_tab(id, true)


func _show_tab(id: String, animate: bool) -> void:
	var order: Array = TABS.map(func(t: Array) -> String: return t[0])
	var dir: float = signf(order.find(id) - order.find(_tab))
	_tab = id
	for key in _pages:
		var page: Control = _pages[key]
		var on: bool = key == id
		page.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if on:
			page.show()
			if animate:
				page.modulate.a = 0.0
				page.position.x = 40.0 * dir
				var tw := page.create_tween().set_parallel()
				tw.tween_property(page, ^"modulate:a", 1.0, 0.22)
				tw.tween_property(page, ^"position:x", 0.0, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			else:
				page.modulate.a = 1.0
				page.position.x = 0.0
		else:
			page.hide()
	_backdrop.target_dim = 0.0 if id == "home" else 1.0
	if not animate:
		_backdrop.dim = _backdrop.target_dim
	for key in _tab_buttons:
		var t: Dictionary = _tab_buttons[key]
		var on: bool = key == id
		(t["icon"] as HubWidgets.TabIcon).color = UiKit.CYAN if on else Color(UiKit.MUTED, 0.6)
		(t["icon"] as Control).queue_redraw()
		(t["label"] as Label).add_theme_color_override(&"font_color", UiKit.CYAN if on else Color(UiKit.MUTED, 0.6))
	_refresh_badges()


func _refresh_badges() -> void:
	var daily: bool = SaveData.streak_claimable() > 0 or SaveData.free_chest_ready() or SaveData.afk_hours() >= 1.0
	var shop := false
	for u in MetaCatalog.UPGRADES:
		var lvl := SaveData.upgrade_level(u["id"])
		if lvl < SaveData.upgrade_max(u["id"]) and SaveData.salvage >= MetaCatalog.upgrade_cost(u["id"], lvl):
			shop = true
	(_tab_buttons["daily"]["badge"] as Control).visible = daily and _tab != "daily"
	(_tab_buttons["workshop"]["badge"] as Control).visible = shop and _tab != "workshop"
	(_tab_buttons["home"]["badge"] as Control).visible = false
	var build := false
	for m in MetaCatalog.MODULES:
		build = build or SaveData.can_build(m["id"])
	(_tab_buttons["station"]["badge"] as Control).visible = build and _tab != "station"
	var fresh := false
	for t in TrenchCatalog.TRENCHES:
		fresh = fresh or (SaveData.trench_unlocked(t["id"]) and SaveData.trench_best_depth(t["id"]) <= 0.0 and t["id"] != &"shelf")
	(_tab_buttons["chart"]["badge"] as Control).visible = fresh and _tab != "chart"


func _refresh_energy() -> void:
	var energy := SaveData.get_energy()
	for i in _energy_pips.size():
		_energy_pips[i].color = UiKit.CYAN if i < energy else Color(UiKit.CYAN, 0.15)
	var ads := Monetization.uses_left(&"energy_refill")
	_refill.visible = energy < SaveData.ENERGY_CAP and ads > 0
	_refill.text = "%s  +2 ENERGY (%d)" % [UiKit.AD_MARK, ads]
	if _dive:
		_dive.disabled = energy <= 0
		_dive.text = "DESCEND" if energy > 0 else "OUT OF ENERGY"


# --- Pages -------------------------------------------------------------------------

func _rebuild() -> void:
	var trench := TrenchCatalog.get_trench(SaveData.trench)
	_backdrop.set_trench(trench)
	_backdrop.modules = SaveData.modules
	_backdrop.best_depth = SaveData.trench_best_depth(trench["id"])
	_backdrop.last_depth = SaveData.last_depth
	_backdrop.leviathan_kills = SaveData.trench_kills_of(trench["id"])
	_backdrop.diver_tint = MetaCatalog.diver(SaveData.diver)["tint"]
	for key in _pages:
		for c in (_pages[key] as Control).get_children():
			c.queue_free()
	_dive = null
	_build_home(_pages["home"])
	_build_chart(_pages["chart"])
	_build_station(_pages["station"])
	_build_workshop(_pages["workshop"])
	_build_daily(_pages["daily"])
	_refresh_energy()
	_refresh_badges()


func _put(parent: Control, node: Control, pos: Vector2, sz := Vector2.ZERO) -> Control:
	parent.add_child(node)
	node.position = pos
	if sz != Vector2.ZERO:
		node.size = sz
	return node


func _text(parent: Control, text: String, pos: Vector2, width: float, font_size: int, color: Color,
		title := true, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := UiKit.label(text, font_size, color, title)
	l.horizontal_alignment = align
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if not title else TextServer.AUTOWRAP_OFF
	l.add_theme_constant_override(&"outline_size", 6)
	l.add_theme_color_override(&"font_outline_color", Color(0.004, 0.02, 0.045, 0.85))
	_put(parent, l, pos, Vector2(width, font_size + 8))
	return l


func _glass(parent: Control, rect: Rect2, color: Color) -> Panel:
	var p := Panel.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.02, 0.07, 0.12, 0.78)
	st.border_color = Color(color, 0.4)
	st.set_border_width_all(2)
	st.set_corner_radius_all(16)
	st.shadow_color = Color(0, 0, 0, 0.35)
	st.shadow_size = 10
	p.add_theme_stylebox_override(&"panel", st)
	_put(parent, p, rect.position, rect.size)
	return p


func _button(parent: Control, text: String, rect: Rect2, color: Color, filled: bool, cb: Callable, font := 15) -> Button:
	var b := UiKit.button(text, color, filled, rect.size.x)
	b.custom_minimum_size = rect.size
	b.add_theme_font_size_override(&"font_size", font)
	b.pressed.connect(cb)
	_put(parent, b, rect.position, rect.size)
	return b


func _heading(page: Control, title: String, sub: String) -> void:
	_text(page, title, Vector2(PAD, 104), 400, 30, UiKit.INK)
	_text(page, sub, Vector2(PAD, 142), 496, 14, UiKit.MUTED, false)


## The next thing worth diving for, in words.
func _next_goal() -> String:
	var t := TrenchCatalog.get_trench(SaveData.trench)
	var best := int(SaveData.trench_best_depth(t["id"]))
	var start := float(t["start"])
	var span := float(t["end"]) - start
	if SaveData.dives == 0 and best == 0:
		return "The cable is ready. Nobody has been below the surface yet."
	if best <= int(start):
		return "%s: %s" % [t["name"], t["blurb"]]
	for k in [0.25, 0.5, 0.75]:
		var d := int(start + span * k)
		if best < d:
			return "Record %d m. A titan guards %d m, %d m below your best." % [best, d, d - best]
	var kills := SaveData.trench_kills_of(t["id"])
	if kills == 0:
		return "Record %d m. %s waits at %d m." % [best, t["boss"]["name"], int(t["end"])]
	var i := TrenchCatalog.index_of(t["id"])
	if i + 1 < TrenchCatalog.TRENCHES.size() and not SaveData.trench_unlocked(TrenchCatalog.TRENCHES[i + 1]["id"]):
		return "%s has fallen. Build the Sub Pen to go deeper." % t["boss"]["name"]
	return "%s has fallen %d time%s. Raise the pressure on the chart." % [t["boss"]["name"], kills, "" if kills == 1 else "s"]


func _build_home(page: Control) -> void:
	var title := _text(page, "ABYSS DIVER", Vector2(PAD, 66), 360, 34, UiKit.INK)
	title.add_theme_color_override(&"font_outline_color", Color(UiKit.CYAN, 0.25))
	title.add_theme_constant_override(&"outline_size", 10)
	var tr := TrenchCatalog.get_trench(SaveData.trench)
	var p := SaveData.pressure_for(tr["id"])
	_text(page, "%s%s  ·  DIVE NO. %d" % [String(tr["name"]).to_upper(), "  ·  PRESSURE %d" % p if p > 0 else "",
		SaveData.dives + 1], Vector2(PAD, 106), 420, 11, Color(UiKit.CYAN, 0.7))
	var goal := _text(page, _next_goal(), Vector2(PAD, 960 - TAB_H - 154), 496, 15, UiKit.INK, false, HORIZONTAL_ALIGNMENT_CENTER)
	goal.size.y = 40
	_dive = _button(page, "DESCEND", Rect2(PAD, 960 - TAB_H - 104, 540 - PAD * 2, 74), UiKit.CYAN, true, _on_dive, 30)
	var cost := _text(_dive, "-1 ENERGY", Vector2(0, 50), 540 - PAD * 2, 11, Color("03141C"), true, HORIZONTAL_ALIGNMENT_CENTER)
	cost.add_theme_constant_override(&"outline_size", 0)
	_dive.add_theme_constant_override(&"content_margin_bottom", 10)
	if SaveData.first_dive_day != SaveData.today():
		var b := _text(page, "FIRST DIVE TODAY: SALVAGE x1.5", Vector2(PAD, 960 - TAB_H - 124), 496, 11, UiKit.GOLD, true, HORIZONTAL_ALIGNMENT_CENTER)
		b.size.y = 18


func _metres(d: float) -> String:
	var n := int(d)
	return ("%d,%03d" % [n / 1000, n % 1000]) if n >= 1000 else "%d" % n


func _build_chart(page: Control) -> void:
	_heading(page, "CHART", "Four trenches. Clear one to open the next.")
	if _chart_pick == &"":
		_chart_pick = SaveData.trench
	var map := HubWidgets.ChartMap.new()
	var map_rect := Rect2(PAD - 6, 170, 508, 220)
	var spots := [Vector2(70, 60), Vector2(190, 104), Vector2(320, 146), Vector2(450, 188)]
	for i in TrenchCatalog.TRENCHES.size():
		var t: Dictionary = TrenchCatalog.TRENCHES[i]
		map.pins.append({"pos": spots[i], "color": t["boss"]["accent"], "locked": not SaveData.trench_unlocked(t["id"]),
			"selected": t["id"] == _chart_pick, "course": t["id"] == SaveData.trench,
			"cleared": SaveData.trench_kills_of(t["id"]) > 0})
	_put(page, map, map_rect.position, map_rect.size)
	for i in TrenchCatalog.TRENCHES.size():
		var t: Dictionary = TrenchCatalog.TRENCHES[i]
		var pin := Button.new()
		pin.flat = true
		pin.focus_mode = Control.FOCUS_NONE
		pin.pressed.connect(_on_pin.bind(t["id"]))
		_put(page, pin, map_rect.position + spots[i] - Vector2(40, 30), Vector2(80, 70))
		var lab := _text(page, String(t["name"]).to_upper(), map_rect.position + spots[i] + Vector2(-60, 16), 120, 9,
			Color(UiKit.INK, 0.85 if SaveData.trench_unlocked(t["id"]) else 0.4), true, HORIZONTAL_ALIGNMENT_CENTER)
		lab.add_theme_constant_override(&"outline_size", 4)

	var t := TrenchCatalog.get_trench(_chart_pick)
	var id: StringName = t["id"]
	var acc: Color = t["boss"]["accent"]
	var open := SaveData.trench_unlocked(id)
	var card := _glass(page, Rect2(PAD - 6, 402, 508, 456), acc)
	_text(card, String(t["name"]).to_upper(), Vector2(18, 14), 330, 22, acc)
	_text(card, "%s - %s m" % [_metres(t["start"]), _metres(t["end"])], Vector2(300, 20), 190, 12, UiKit.MUTED, true, HORIZONTAL_ALIGNMENT_RIGHT)
	var blurb := _text(card, t["blurb"], Vector2(18, 46), 472, 14, UiKit.INK, false)
	blurb.size.y = 40
	var mat: Dictionary = MetaCatalog.MATERIALS[t["material"]]
	var lines := [
		["HAZARD", t["hazard_text"]],
		["BOSS", "%s  ·  %s HP" % [t["boss"]["name"], _metres(t["boss"]["hp"])]],
		["RECORD", "%s m  ·  cleared %d time%s" % [_metres(SaveData.trench_best_depth(id)), SaveData.trench_kills_of(id), "" if SaveData.trench_kills_of(id) == 1 else "s"]],
		["DROPS", "%s  ·  Salvage x%.1f" % [mat["name"], float(t["reward_mult"])]],
	]
	for k in lines.size():
		_text(card, lines[k][0], Vector2(18, 92 + k * 24), 90, 10, Color(acc, 0.75))
		_text(card, lines[k][1], Vector2(100, 89 + k * 24), 392, 13, UiKit.INK, false)
	if not open:
		var i := TrenchCatalog.index_of(id)
		var above: Dictionary = TrenchCatalog.TRENCHES[i - 1]
		var need := []
		if SaveData.trench_kills_of(above["id"]) == 0:
			need.append("defeat %s" % above["boss"]["name"])
		if SaveData.module_level(&"sub_pen") < i:
			need.append("build Sub Pen level %d at the station" % i)
		var lock := _text(card, "LOCKED: " + " and ".join(need) + ".", Vector2(18, 200), 472, 14, UiKit.CORAL, false)
		lock.size.y = 60
		return
	# pressure selector
	var p := SaveData.pressure_for(id)
	var maxp := SaveData.max_pressure(id)
	_text(card, "PRESSURE", Vector2(18, 200), 200, 13, UiKit.GOLD)
	var minus := _button(card, "-", Rect2(300, 194, 44, 36), UiKit.GOLD, false, _on_pressure.bind(id, -1), 18)
	minus.disabled = p <= 0
	_text(card, "%d" % p, Vector2(344, 198), 60, 22, UiKit.GOLD, true, HORIZONTAL_ALIGNMENT_CENTER)
	var plus := _button(card, "+", Rect2(404, 194, 44, 36), UiKit.GOLD, false, _on_pressure.bind(id, 1), 18)
	plus.disabled = p >= maxp
	var ptxt := ""
	if maxp == 0:
		ptxt = "Clear this trench to unlock pressure. Each level stacks a new danger and pays more."
	elif p == 0:
		ptxt = "Up to pressure %d unlocked. Each level stacks a new danger and pays 30%% more Salvage." % maxp
	else:
		var mods := []
		for k in p:
			mods.append(TrenchCatalog.PRESSURE[k]["text"])
		ptxt = "Salvage x%.1f.  %s." % [TrenchCatalog.pressure_reward(p), ".  ".join(mods)]
	var pl := _text(card, ptxt, Vector2(18, 238), 472, 12, UiKit.MUTED, false)
	pl.size.y = 110
	if SaveData.trench == id:
		_text(card, "COURSE SET  ·  DESCEND FROM HOME", Vector2(0, 404), 508, 12, UiKit.GOLD, true, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		_button(card, "SET COURSE", Rect2(104, 392, 300, 46), acc, true, _on_set_course.bind(id), 16)


func _on_pin(id: StringName) -> void:
	Sfx.play(&"click")
	_chart_pick = id
	_rebuild()


func _on_pressure(id: StringName, step: int) -> void:
	SaveData.set_pressure(id, SaveData.pressure_for(id) + step)


func _on_set_course(id: StringName) -> void:
	SaveData.set_trench(id)
	_toast_text("COURSE: %s" % String(TrenchCatalog.get_trench(id)["name"]).to_upper(), UiKit.CYAN)


func _build_station(page: Control) -> void:
	_heading(page, "STATION", "Build onto the rig. Each module changes your dives.")
	var mx := PAD - 6
	for mid in MetaCatalog.MATERIALS:
		var m: Dictionary = MetaCatalog.MATERIALS[mid]
		var gem := HubWidgets.Gem.new()
		gem.color = m["color"]
		_put(page, gem, Vector2(mx, 170), Vector2(18, 22))
		_text(page, "%d" % SaveData.material_count(mid), Vector2(mx + 22, 172), 40, 14, m["color"])
		mx += 127
	var cw := 250.0
	var ch := 206.0
	for i in MetaCatalog.MODULES.size():
		var m: Dictionary = MetaCatalog.MODULES[i]
		var id: StringName = m["id"]
		var lvl := SaveData.module_level(id)
		var levels: Array = m["levels"]
		var r := Rect2(PAD - 6 + (i % 2) * (cw + 8), 204 + (i / 2) * (ch + 8), cw, ch)
		var card := _glass(page, r, UiKit.BRASS if lvl > 0 else UiKit.CYAN)
		_text(card, String(m["name"]).to_upper(), Vector2(14, 12), cw - 28, 14, UiKit.INK if lvl > 0 else UiKit.MUTED)
		for k in levels.size():
			var pip := ColorRect.new()
			pip.color = UiKit.BRASS if k < lvl else Color(UiKit.BRASS, 0.18)
			_put(card, pip, Vector2(14 + k * 18, 36), Vector2(14, 6))
		var now := _text(card, (levels[lvl - 1]["text"] if lvl > 0 else m["text"]), Vector2(14, 48), cw - 28, 12,
			UiKit.CYAN if lvl > 0 else UiKit.MUTED, false)
		now.size.y = 34
		var next := SaveData.module_next(id)
		if next.is_empty():
			_text(card, "COMPLETE", Vector2(0, ch - 46), cw, 13, UiKit.BRASS, true, HORIZONTAL_ALIGNMENT_CENTER)
			continue
		_text(card, "NEXT", Vector2(14, 88), 60, 10, Color(UiKit.GOLD, 0.8))
		var nt := _text(card, next["text"], Vector2(14, 102), cw - 28, 13, UiKit.INK, false)
		nt.size.y = 34
		var mat: Dictionary = MetaCatalog.MATERIALS[next["material"]]
		var enough_s: bool = SaveData.salvage >= int(next["salvage"])
		var enough_m: bool = SaveData.material_count(next["material"]) >= int(next["count"])
		_text(card, "%s" % _metres(next["salvage"]), Vector2(14, 140), 100, 13, UiKit.GOLD if enough_s else UiKit.CORAL)
		var gem := HubWidgets.Gem.new()
		gem.color = mat["color"]
		_put(card, gem, Vector2(120, 140), Vector2(14, 18))
		_text(card, "%d/%d" % [SaveData.material_count(next["material"]), next["count"]], Vector2(138, 140), 90, 13,
			mat["color"] if enough_m else UiKit.CORAL)
		var b := _button(card, "BUILD" if lvl == 0 else "UPGRADE", Rect2(14, ch - 44, cw - 28, 34), UiKit.BRASS, true, _on_build.bind(id), 13)
		b.disabled = not SaveData.can_build(id)


func _on_build(id: StringName) -> void:
	if SaveData.build_module(id):
		Sfx.play(&"victory")
		_toast_text("%s BUILT" % String(MetaCatalog.module(id)["name"]).to_upper(), UiKit.BRASS)


func _build_workshop(page: Control) -> void:
	_heading(page, "WORKSHOP", "Tune the diver. Everything here is permanent.")
	var d: Dictionary = MetaCatalog.DIVERS[_diver_index]
	var owned: bool = d["id"] in SaveData.owned_divers
	var picked: bool = SaveData.diver == d["id"]
	# pedestal in the middle, a gear socket either side
	var ped := _Pedestal.new()
	ped.tint = d["tint"] if owned else Color(0.08, 0.12, 0.18)
	ped.locked = not owned
	_put(page, ped, Vector2(150, 170), Vector2(240, 230))
	for s in [[&"mod", "WEAPON MOD", 20.0], [&"suit", "SUIT", 428.0]]:
		var sock := HubWidgets.Socket.new()
		sock.label = s[1]
		var eq: StringName = SaveData.equipped.get(s[0], &"")
		sock.item_name = String(MetaCatalog.gear(eq)["name"]) if eq != &"" else ""
		sock.selected = _slot == s[0]
		sock.pressed.connect(_on_socket.bind(s[0]))
		_put(page, sock, Vector2(s[2], 210), Vector2(92, 112))
	_button(page, "<", Rect2(118, 270, 44, 44), UiKit.CYAN, false, _cycle_diver.bind(-1), 18)
	_button(page, ">", Rect2(378, 270, 44, 44), UiKit.CYAN, false, _cycle_diver.bind(1), 18)
	_text(page, String(d["name"]).to_upper(), Vector2(0, 396), 540, 18, d["tint"] if owned else UiKit.MUTED, true, HORIZONTAL_ALIGNMENT_CENTER)
	_text(page, d["text"], Vector2(0, 420), 540, 13, UiKit.MUTED, false, HORIZONTAL_ALIGNMENT_CENTER)
	if picked:
		_text(page, "DIVING", Vector2(0, 446), 540, 12, UiKit.CYAN, true, HORIZONTAL_ALIGNMENT_CENTER)
	elif owned:
		_button(page, "TAKE THIS DIVER", Rect2(170, 444, 200, 34), UiKit.CYAN, true, _pick_diver.bind(d["id"]), 12)
	else:
		var b := _button(page, "UNLOCK  %d" % d["cost"], Rect2(170, 444, 200, 34), UiKit.GOLD, true, _pick_diver.bind(d["id"]), 12)
		b.disabled = SaveData.salvage < int(d["cost"])

	# gear drawer for the selected socket
	var drawer := _glass(page, Rect2(PAD - 6, 490, 508, 128), UiKit.BRASS)
	var items: Array = MetaCatalog.GEAR.filter(func(g: Dictionary) -> bool: return g["slot"] == _slot)
	var cw := 508.0 / items.size()
	for i in items.size():
		var g: Dictionary = items[i]
		var own: bool = g["id"] in SaveData.owned_gear
		var on: bool = SaveData.equipped.get(_slot) == g["id"]
		var x := i * cw
		_text(drawer, String(g["name"]).to_upper(), Vector2(x + 6, 14), cw - 12, 11, UiKit.INK if own else UiKit.MUTED, true, HORIZONTAL_ALIGNMENT_CENTER)
		var t := _text(drawer, g["text"], Vector2(x + 6, 34), cw - 12, 12, UiKit.MUTED, false, HORIZONTAL_ALIGNMENT_CENTER)
		t.size.y = 36
		var r := Rect2(x + 14, 78, cw - 28, 34)
		if on:
			_button(drawer, "FITTED", r, UiKit.CYAN, true, _gear.bind(g["id"]), 12)
		elif own:
			_button(drawer, "FIT", r, UiKit.CYAN, false, _gear.bind(g["id"]), 12)
		else:
			var b := _button(drawer, "%d" % g["cost"], r, UiKit.GOLD, true, _gear.bind(g["id"]), 13)
			b.disabled = SaveData.salvage < int(g["cost"])
		if i > 0:
			var sep := ColorRect.new()
			sep.color = Color(UiKit.BRASS, 0.18)
			_put(drawer, sep, Vector2(x, 14), Vector2(1, 100))

	# upgrade dials
	_text(page, "PRESSURE UPGRADES", Vector2(PAD, 630), 300, 12, Color(UiKit.CYAN, 0.75))
	var uw := (540.0 - PAD * 2) / MetaCatalog.UPGRADES.size()
	for i in MetaCatalog.UPGRADES.size():
		var u: Dictionary = MetaCatalog.UPGRADES[i]
		var lvl := SaveData.upgrade_level(u["id"])
		var x := PAD + i * uw
		var dial := HubWidgets.Dial.new()
		dial.level = lvl
		dial.max_level = SaveData.upgrade_max(u["id"])
		dial._shown = lvl
		_put(page, dial, Vector2(x + uw * 0.5 - 40, 654), Vector2(80, 80))
		_text(page, String(u["name"]).to_upper(), Vector2(x, 736), uw, 12, UiKit.INK, true, HORIZONTAL_ALIGNMENT_CENTER)
		var per: float = u["per_level"]
		var shown := per * lvl if u["stat"] == &"hull" else per * lvl * 100.0
		_text(page, String(u["unit"]) % int(round(shown)), Vector2(x, 754), uw, 12, UiKit.MUTED, false, HORIZONTAL_ALIGNMENT_CENTER)
		var r := Rect2(x + 8, 780, uw - 16, 34)
		if lvl >= SaveData.upgrade_max(u["id"]):
			_text(page, "MAX", Vector2(x, 786), uw, 13, UiKit.CYAN, true, HORIZONTAL_ALIGNMENT_CENTER)
		else:
			var cost := MetaCatalog.upgrade_cost(u["id"], lvl)
			var b := _button(page, "%d" % cost, r, UiKit.GOLD, true, _buy_upgrade.bind(u["id"]), 13)
			b.disabled = SaveData.salvage < cost


func _build_daily(page: Control) -> void:
	_heading(page, "DAILY", "Come back each day. The sea keeps paying.")
	# streak
	var claim_day := SaveData.streak_claimable()
	var filled := SaveData.streak_day if claim_day == 0 else claim_day - 1
	var card := _glass(page, Rect2(PAD - 6, 172, 508, 250), UiKit.GOLD)
	_text(card, "PEARL STREAK", Vector2(18, 14), 240, 13, UiKit.GOLD)
	_text(card, "freezes: %d" % SaveData.streak_freezes, Vector2(260, 14), 230, 12, UiKit.MUTED, false, HORIZONTAL_ALIGNMENT_RIGHT)
	var pearls := HubWidgets.PearlString.new()
	pearls.claimed = filled
	pearls.today_index = claim_day - 1 if claim_day > 0 else -1
	pearls.rewards.assign(MetaCatalog.STREAK_REWARDS)
	_put(card, pearls, Vector2(0, 34), Vector2(508, 150))
	if claim_day > 0:
		_button(card, "CLAIM DAY %d  ·  +%d" % [claim_day, MetaCatalog.STREAK_REWARDS[claim_day - 1]],
			Rect2(104, 196, 300, 40), UiKit.GOLD, true, _claim_streak, 14)
	else:
		_text(card, "Today's pearl is yours. Next one tomorrow.", Vector2(0, 206), 508, 14, UiKit.MUTED, false, HORIZONTAL_ALIGNMENT_CENTER)

	# drone (left) and chest (right)
	var hw := 248.0
	var drone_card := _glass(page, Rect2(PAD - 6, 436, hw, 330), UiKit.CYAN)
	_text(drone_card, "SALVAGE DRONE", Vector2(0, 14), hw, 13, UiKit.CYAN, true, HORIZONTAL_ALIGNMENT_CENTER)
	var drone := HubWidgets.Drone.new()
	drone.fill = SaveData.afk_hours() / 12.0
	_put(drone_card, drone, Vector2(30, 40), Vector2(190, 150))
	var amount := SaveData.afk_amount()
	_text(drone_card, "%d" % amount, Vector2(0, 194), hw, 24, UiKit.GOLD, true, HORIZONTAL_ALIGNMENT_CENTER)
	_text(drone_card, "%d / hour  ·  %.1f of 12 h" % [int(SaveData.afk_rate_per_hour()), SaveData.afk_hours()],
		Vector2(0, 224), hw, 12, UiKit.MUTED, false, HORIZONTAL_ALIGNMENT_CENTER)
	var c := _button(drone_card, "COLLECT", Rect2(16, 248, hw - 32, 34), UiKit.CYAN, true, _claim_afk.bind(false), 13)
	c.disabled = amount <= 0
	var boost := _button(drone_card, "%s  x2  (%d)" % [UiKit.AD_MARK, Monetization.uses_left(&"afk_boost")],
		Rect2(16, 288, hw - 32, 30), UiKit.BRASS, false, _claim_afk.bind(true), 12)
	boost.disabled = amount <= 0 or not Monetization.can_show(&"afk_boost")

	var chest_card := _glass(page, Rect2(540 - PAD + 6 - hw, 436, hw, 330), UiKit.GOLD)
	_text(chest_card, "DAILY CHEST", Vector2(0, 14), hw, 13, UiKit.GOLD, true, HORIZONTAL_ALIGNMENT_CENTER)
	var chest := HubWidgets.Chest.new()
	chest.is_open = SaveData.free_chest_ready()
	_put(chest_card, chest, Vector2(hw * 0.5 - 75, 50), Vector2(150, 130))
	if chest.is_open:
		_text(chest_card, "80 - 200", Vector2(0, 194), hw, 24, UiKit.GOLD, true, HORIZONTAL_ALIGNMENT_CENTER)
		_text(chest_card, "free, once a day", Vector2(0, 224), hw, 12, UiKit.MUTED, false, HORIZONTAL_ALIGNMENT_CENTER)
		_button(chest_card, "OPEN", Rect2(16, 248, hw - 32, 34), UiKit.GOLD, true, _open_chest, 13)
	else:
		var left := int(86400.0 - fposmod(SaveData.now(), 86400.0))
		_text(chest_card, "%d:%02d" % [left / 3600, (left % 3600) / 60], Vector2(0, 194), hw, 24, UiKit.MUTED, true, HORIZONTAL_ALIGNMENT_CENTER)
		_text(chest_card, "until it refills", Vector2(0, 224), hw, 12, UiKit.MUTED, false, HORIZONTAL_ALIGNMENT_CENTER)
	_button(page, "SOUND: %s" % ("ON" if SaveData.sound_on else "OFF"), Rect2(190, 778, 160, 30), UiKit.MUTED, false,
		func() -> void: SaveData.set_sound(not SaveData.sound_on), 11)


# --- Actions ------------------------------------------------------------------------

func _toast_text(text: String, color := UiKit.GOLD) -> void:
	_toast.text = text
	_toast.add_theme_color_override(&"font_color", color)
	_toast.position.y = 470
	var tw := _toast.create_tween().set_parallel()
	_toast.modulate.a = 1.0
	tw.tween_property(_toast, ^"position:y", 400.0, 1.1).set_ease(Tween.EASE_OUT)
	tw.tween_property(_toast, ^"modulate:a", 0.0, 0.5).set_delay(0.7)


func _on_socket(slot: StringName) -> void:
	Sfx.play(&"click")
	_slot = slot
	_rebuild()


func _cycle_diver(step: int) -> void:
	_diver_index = posmod(_diver_index + step, MetaCatalog.DIVERS.size())
	_rebuild()


func _pick_diver(id: StringName) -> void:
	var was_owned: bool = id in SaveData.owned_divers
	if SaveData.buy_or_pick_diver(id) and not was_owned:
		_toast_text("%s UNLOCKED" % String(MetaCatalog.diver(id)["name"]).to_upper(), UiKit.CYAN)


func _claim_streak() -> void:
	var got := SaveData.claim_streak()
	if got > 0:
		Sfx.play(&"ding")
		_toast_text("+%d SALVAGE" % got)


func _claim_afk(boosted: bool) -> void:
	if boosted and not await Monetization.show_rewarded(&"afk_boost"):
		return
	var got := SaveData.claim_afk(2 if boosted else 1)
	if got > 0:
		Sfx.play(&"ding")
		_toast_text("+%d SALVAGE" % got)


func _open_chest() -> void:
	var got := SaveData.open_free_chest()
	if got > 0:
		Sfx.play(&"victory")
		_toast_text("+%d SALVAGE" % got)


func _buy_upgrade(id: StringName) -> void:
	if SaveData.buy_upgrade(id):
		Sfx.play(&"levelup")
		_toast_text("%s UP" % String(MetaCatalog.upgrade(id)["name"]).to_upper(), UiKit.CYAN)


func _gear(id: StringName) -> void:
	SaveData.buy_or_equip_gear(id)


func _on_refill() -> void:
	if await Monetization.show_rewarded(&"energy_refill"):
		SaveData.add_energy(2)
		_toast_text("+2 ENERGY", UiKit.CYAN)


func _on_dive() -> void:
	if not SaveData.spend_energy():
		return
	# the diver drops down the cable before the run loads
	set_process_input(false)
	for key in _pages:
		(_pages[key] as Control).create_tween().tween_property(_pages[key], ^"modulate:a", 0.0, 0.25)
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void: _backdrop.dive_progress = k, 0.0, 1.0, 0.9) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(get_tree().change_scene_to_file.bind(RUN_SCENE))


# --- Small drawn pieces ---------------------------------------------------------------

class _Diamond extends Control:
	func _draw() -> void:
		var c := size * 0.5
		draw_colored_polygon(PackedVector2Array([c + Vector2(-9, 0), c + Vector2(0, -11), c + Vector2(9, 0), c + Vector2(0, 11)]), UiKit.GOLD)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-4, 0), c + Vector2(0, -5), c + Vector2(4, 0), c + Vector2(0, 5)]), Color(1, 0.95, 0.8))


class _Badge extends Control:
	var _t := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		draw_circle(c, 9.0 + 2.0 * sin(_t * 4.0), Color(UiKit.CORAL, 0.2))
		draw_circle(c, 5.0, UiKit.CORAL)


class _TabBarBg extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.008, 0.025, 0.05, 0.94))
		draw_line(Vector2(0, 0), Vector2(size.x, 0), Color(UiKit.CYAN, 0.22), 2.0)
		for i in range(1, TABS.size()):
			var x := size.x * i / TABS.size()
			draw_line(Vector2(x, 18), Vector2(x, size.y - 18), Color(UiKit.CYAN, 0.08), 1.0)


## The diver on a lit pedestal: spotlight from above, a brass plinth, slow bob, dust motes.
class _Pedestal extends Control:
	const TEX := preload("res://assets/sprites/diver.png")
	var tint := Color.WHITE
	var locked := false
	var _t := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var cx := size.x * 0.5
		var floor_y := size.y - 34.0
		# spotlight cone
		for k in 4:
			var spread := 34.0 + k * 16.0
			draw_colored_polygon(PackedVector2Array([Vector2(cx - 10, 0), Vector2(cx + 10, 0),
				Vector2(cx + spread + 30, floor_y), Vector2(cx - spread - 30, floor_y)]),
				Color(0.6, 0.95, 1.0, 0.035))
		# motes in the light
		for i in 10:
			var y := fposmod(i * 23.0 - _t * 9.0, floor_y)
			var x := cx + sin(i * 2.3 + _t * 0.6) * (10.0 + y * 0.3)
			draw_rect(Rect2(x, y, 2, 2), Color(0.8, 0.95, 1.0, 0.35))
		# plinth: ellipse top, brass rim, dark body
		draw_rect(Rect2(cx - 70, floor_y, 140, 26), Color("0B1824"))
		draw_set_transform(Vector2(cx, floor_y), 0.0, Vector2(1.0, 0.24))
		draw_circle(Vector2.ZERO, 70.0, Color("132C3C"))
		draw_arc(Vector2.ZERO, 70.0, 0, TAU, 48, Color(UiKit.BRASS, 0.8), 6.0)
		draw_circle(Vector2.ZERO, 52.0, Color(0.6, 0.95, 1.0, 0.12 + 0.04 * sin(_t * 2.0)))
		draw_set_transform(Vector2.ZERO)
		draw_line(Vector2(cx - 70, floor_y + 26), Vector2(cx + 70, floor_y + 26), Color(UiKit.BRASS, 0.5), 2.0)
		# diver
		var scale := 6.0
		var ts := Vector2(TEX.get_width(), TEX.get_height()) * scale
		var bob := sin(_t * 1.4) * 4.0
		var pos := Vector2(cx - ts.x * 0.5, floor_y - ts.y - 8.0 + bob)
		if not locked:
			draw_circle(pos + ts * 0.5, ts.x * 0.7, Color(tint, 0.06))
		draw_texture_rect(TEX, Rect2(pos, ts), false, tint)
		if locked:
			HubWidgets.text_center(self, "?", pos + ts * 0.5 + Vector2(0, 14), 40, Color(UiKit.MUTED, 0.6))
