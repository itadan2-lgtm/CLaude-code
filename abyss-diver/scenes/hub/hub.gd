# res://scenes/hub/hub.gd
# The surface station between dives. Top: Salvage and energy. Middle (scrolls): diver
# select, daily rewards (streak, AFK chest, free chest), permanent upgrades, gear.
# Bottom, always visible: the DIVE button. All state lives in SaveData; this only draws it
# and calls SaveData's buy/claim methods, then redraws on SaveData.changed.
extends Control

const RUN_SCENE := "res://scenes/main/run.tscn"
const DIVER_TEX := preload("res://assets/sprites/diver.png")
const PAD := 22

var _salvage_label: Label
var _energy_row: HBoxContainer
var _energy_eta: Label
var _scroll: ScrollContainer
var _content: VBoxContainer
var _dive: Button
var _refill: Button
var _toast: Label
var _shown_salvage: float = -1.0
var _diver_index: int = 0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	GameSpeed.set_speed(1.0)
	Sfx.play_ambient(-18.0)
	get_tree().paused = false
	_diver_index = maxi(MetaCatalog.DIVERS.find(MetaCatalog.diver(SaveData.diver)), 0)
	_build_frame()
	_rebuild()
	SaveData.changed.connect(_rebuild)


# --- Frame: backdrop, top bar, scroll area, dive bar ----------------------------

func _build_frame() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/water.gdshader")
	mat.set_shader_parameter(&"depth", 0.08)
	bg.material = mat
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.01, 0.04, 0.08, 0.55)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

	var top := HBoxContainer.new()
	top.position = Vector2(PAD, 18)
	top.size = Vector2(540 - PAD * 2, 44)
	top.add_theme_constant_override(&"separation", 10)
	add_child(top)
	var diamond := _Diamond.new()
	diamond.custom_minimum_size = Vector2(22, 44)
	top.add_child(diamond)
	_salvage_label = UiKit.label("0", 26, UiKit.GOLD)
	_salvage_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_salvage_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_salvage_label)
	var energy_col := VBoxContainer.new()
	energy_col.add_theme_constant_override(&"separation", 2)
	top.add_child(energy_col)
	_energy_row = HBoxContainer.new()
	_energy_row.add_theme_constant_override(&"separation", 5)
	_energy_row.alignment = BoxContainer.ALIGNMENT_END
	energy_col.add_child(_energy_row)
	_energy_eta = UiKit.label("", 12, UiKit.MUTED)
	_energy_eta.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	energy_col.add_child(_energy_eta)

	_scroll = ScrollContainer.new()
	_scroll.position = Vector2(0, 74)
	_scroll.size = Vector2(540, 960 - 74 - 150)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in [&"margin_left", &"margin_right"]:
		margin.add_theme_constant_override(side, PAD)
	margin.add_theme_constant_override(&"margin_bottom", 24)
	_scroll.add_child(margin)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override(&"separation", 14)
	margin.add_child(_content)

	var bar := ColorRect.new()
	bar.color = Color(0.01, 0.04, 0.08, 0.92)
	bar.position = Vector2(0, 960 - 150)
	bar.size = Vector2(540, 150)
	add_child(bar)
	var line := ColorRect.new()
	line.color = Color(UiKit.CYAN, 0.25)
	line.position = Vector2(0, 960 - 150)
	line.size = Vector2(540, 2)
	add_child(line)
	_dive = UiKit.button("DIVE", UiKit.CYAN, true, 496.0)
	_dive.custom_minimum_size.y = 76
	_dive.add_theme_font_size_override(&"font_size", 30)
	_dive.position = Vector2(PAD, 960 - 128)
	_dive.size = Vector2(496, 76)
	_dive.pressed.connect(_on_dive)
	add_child(_dive)
	_refill = UiKit.button("", UiKit.BRASS, false, 496.0)
	_refill.custom_minimum_size.y = 34
	_refill.add_theme_font_size_override(&"font_size", 14)
	_refill.position = Vector2(PAD, 960 - 44)
	_refill.size = Vector2(496, 34)
	_refill.pressed.connect(_on_refill)
	add_child(_refill)

	_toast = UiKit.label("", 22, UiKit.GOLD)
	_toast.position = Vector2(0, 420)
	_toast.size = Vector2(540, 40)
	_toast.add_theme_constant_override(&"outline_size", 8)
	_toast.add_theme_color_override(&"font_outline_color", Color(0, 0.02, 0.05))
	_toast.modulate.a = 0.0
	add_child(_toast)


func _process(delta: float) -> void:
	if _shown_salvage < 0.0:
		_shown_salvage = SaveData.salvage
	_shown_salvage = move_toward(_shown_salvage, SaveData.salvage, maxf(absf(SaveData.salvage - _shown_salvage) * 4.0, 30.0) * delta)
	_salvage_label.text = "%d" % int(_shown_salvage)
	var eta := SaveData.energy_eta()
	_energy_eta.text = "+1 in %d:%02d" % [int(eta) / 60, int(eta) % 60] if eta > 0.0 else "full"
	if Engine.get_process_frames() % 30 == 0:
		_refresh_energy()


# --- Content --------------------------------------------------------------------

func _rebuild() -> void:
	var scroll_y := _scroll.scroll_vertical
	for c in _content.get_children():
		c.queue_free()
	_section_diver()
	_section_daily()
	_section_upgrades()
	_section_gear()
	_section_settings()
	_refresh_energy()
	_scroll.set_deferred(&"scroll_vertical", scroll_y)


func _refresh_energy() -> void:
	var energy := SaveData.get_energy()
	for c in _energy_row.get_children():
		c.queue_free()
	for i in maxi(SaveData.ENERGY_CAP, energy):
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(14, 22)
		pip.color = UiKit.CYAN if i < energy else Color(UiKit.CYAN, 0.15)
		_energy_row.add_child(pip)
	_dive.disabled = energy <= 0
	_dive.text = "DIVE   -1 ENERGY" if energy > 0 else "OUT OF ENERGY"
	var ads := Monetization.uses_left(&"energy_refill")
	_refill.visible = energy < SaveData.ENERGY_CAP and ads > 0
	_refill.text = "%s +2 ENERGY  (%d left today)" % [UiKit.AD_MARK, ads]


func _heading(text: String, sub := "") -> void:
	var row := HBoxContainer.new()
	var h := UiKit.label(text, 18, UiKit.CYAN)
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(h)
	if sub != "":
		var s := UiKit.label(sub, 13, UiKit.MUTED)
		s.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(s)
	_content.add_child(row)


func _card(border: Color, height := 0.0) -> VBoxContainer:
	var panel := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color(UiKit.CARD_BG, 0.92)
	box.border_color = border
	box.set_border_width_all(2)
	box.set_corner_radius_all(14)
	box.content_margin_left = 16
	box.content_margin_right = 16
	box.content_margin_top = 12
	box.content_margin_bottom = 12
	panel.add_theme_stylebox_override(&"panel", box)
	panel.custom_minimum_size.y = height
	_content.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 8)
	panel.add_child(v)
	return v


func _small_button(text: String, color: Color, filled: bool, cb: Callable, width := 130.0) -> Button:
	var b := UiKit.button(text, color, filled, width)
	b.custom_minimum_size.y = 40
	b.add_theme_font_size_override(&"font_size", 15)
	b.pressed.connect(cb)
	return b


func _text(text: String, size: int, color: Color, title := false) -> Label:
	var l := UiKit.label(text, size, color, title)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return l


func _section_diver() -> void:
	var d: Dictionary = MetaCatalog.DIVERS[_diver_index]
	var owned: bool = d["id"] in SaveData.owned_divers
	var picked: bool = SaveData.diver == d["id"]
	var v := _card(UiKit.CYAN if picked else Color(UiKit.CYAN, 0.35))
	var title := UiKit.label("ABYSS DIVER", 28, UiKit.INK)
	title.add_theme_color_override(&"font_outline_color", Color(UiKit.CYAN, 0.3))
	title.add_theme_constant_override(&"outline_size", 8)
	v.add_child(title)
	v.add_child(UiKit.label("best %d m  ·  leviathan x%d" % [int(SaveData.best_depth), SaveData.leviathan_kills], 14, UiKit.MUTED))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", 18)
	v.add_child(row)
	var prev := _small_button("<", UiKit.CYAN, false, _cycle_diver.bind(-1), 56.0)
	prev.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(prev)
	var portrait := TextureRect.new()
	portrait.texture = DIVER_TEX
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.custom_minimum_size = Vector2(120, 132)
	portrait.self_modulate = d["tint"] if owned else Color(0.15, 0.2, 0.28)
	row.add_child(portrait)
	var next := _small_button(">", UiKit.CYAN, false, _cycle_diver.bind(1), 56.0)
	next.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(next)
	v.add_child(UiKit.label(d["name"], 20, d["tint"] if owned else UiKit.MUTED))
	v.add_child(UiKit.label(d["text"], 15, UiKit.MUTED, false))
	if picked:
		v.add_child(UiKit.label("SELECTED", 14, UiKit.CYAN))
	elif owned:
		var b := _small_button("SELECT", UiKit.CYAN, true, _pick_diver.bind(d["id"]), 200.0)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(b)
	else:
		var b := _small_button("UNLOCK  %d" % d["cost"], UiKit.GOLD, true, _pick_diver.bind(d["id"]), 240.0)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.disabled = SaveData.salvage < int(d["cost"])
		v.add_child(b)


func _section_daily() -> void:
	_heading("DAILY", "streak freezes: %d" % SaveData.streak_freezes)
	# Streak: 7 pips, claimed days filled
	var v := _card(UiKit.BRASS)
	var claim_day := SaveData.streak_claimable()
	var filled := SaveData.streak_day if claim_day == 0 else claim_day - 1
	var pips := HBoxContainer.new()
	pips.add_theme_constant_override(&"separation", 6)
	v.add_child(pips)
	for i in 7:
		var cell := VBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_constant_override(&"separation", 2)
		var box := Panel.new()
		box.custom_minimum_size = Vector2(0, 30)
		var st := StyleBoxFlat.new()
		var today_cell := claim_day > 0 and i == claim_day - 1
		st.bg_color = UiKit.BRASS if i < filled else (Color(UiKit.GOLD, 0.25) if today_cell else Color(UiKit.BRASS, 0.08))
		st.border_color = UiKit.GOLD if today_cell else Color(UiKit.BRASS, 0.4)
		st.set_border_width_all(2)
		st.set_corner_radius_all(6)
		box.add_theme_stylebox_override(&"panel", st)
		cell.add_child(box)
		cell.add_child(UiKit.label("%d" % MetaCatalog.STREAK_REWARDS[i], 11, UiKit.MUTED))
		pips.add_child(cell)
	var row := HBoxContainer.new()
	v.add_child(row)
	var t := _text("Day %d of 7" % (claim_day if claim_day > 0 else SaveData.streak_day), 16, UiKit.INK, false)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(t)
	if claim_day > 0:
		row.add_child(_small_button("CLAIM %d" % MetaCatalog.STREAK_REWARDS[claim_day - 1], UiKit.GOLD, true, _claim_streak, 160.0))
	else:
		row.add_child(_text("come back tomorrow", 14, UiKit.MUTED, false))

	# AFK chest and the free daily chest, side by side
	var pair := HBoxContainer.new()
	pair.add_theme_constant_override(&"separation", 12)
	_content.add_child(pair)
	var afk := _mini_card(pair, UiKit.CYAN)
	afk.add_child(_text("SALVAGE DRONE", 14, UiKit.CYAN, true))
	afk.add_child(_text("%d  (%.1f / 12 h)" % [SaveData.afk_amount(), SaveData.afk_hours()], 16, UiKit.INK, false))
	afk.add_child(_text("%d per hour" % int(SaveData.afk_rate_per_hour()), 13, UiKit.MUTED, false))
	var claim := _small_button("COLLECT", UiKit.CYAN, true, _claim_afk.bind(false), 200.0)
	claim.disabled = SaveData.afk_amount() <= 0
	afk.add_child(claim)
	var boost := _small_button("%s x2  (%d)" % [UiKit.AD_MARK, Monetization.uses_left(&"afk_boost")], UiKit.BRASS, false, _claim_afk.bind(true), 200.0)
	boost.disabled = SaveData.afk_amount() <= 0 or not Monetization.can_show(&"afk_boost")
	afk.add_child(boost)
	var chest := _mini_card(pair, UiKit.GOLD)
	chest.add_child(_text("DAILY CHEST", 14, UiKit.GOLD, true))
	chest.add_child(_text("80 to 200 Salvage" if SaveData.free_chest_ready() else "opened today", 16, UiKit.INK, false))
	chest.add_child(_text("free, once a day", 13, UiKit.MUTED, false))
	var open := _small_button("OPEN", UiKit.GOLD, true, _open_chest, 200.0)
	open.disabled = not SaveData.free_chest_ready()
	chest.add_child(open)


func _mini_card(parent: Control, border: Color) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box := StyleBoxFlat.new()
	box.bg_color = Color(UiKit.CARD_BG, 0.92)
	box.border_color = Color(border, 0.6)
	box.set_border_width_all(2)
	box.set_corner_radius_all(14)
	box.set_content_margin_all(12)
	panel.add_theme_stylebox_override(&"panel", box)
	parent.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 6)
	panel.add_child(v)
	return v


func _section_upgrades() -> void:
	_heading("UPGRADES", "permanent")
	var v := _card(Color(UiKit.CYAN, 0.35))
	for u in MetaCatalog.UPGRADES:
		var lvl := SaveData.upgrade_level(u["id"])
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 10)
		v.add_child(row)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override(&"separation", 2)
		row.add_child(col)
		var name_row := HBoxContainer.new()
		name_row.add_theme_constant_override(&"separation", 8)
		col.add_child(name_row)
		name_row.add_child(_text(String(u["name"]).to_upper(), 16, UiKit.INK, true))
		for i in int(u["max"]):
			var pip := ColorRect.new()
			pip.custom_minimum_size = Vector2(12, 12)
			pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			pip.color = UiKit.CYAN if i < lvl else Color(UiKit.CYAN, 0.15)
			name_row.add_child(pip)
		var per: float = u["per_level"]
		var total: float = per * lvl
		var shown := total if u["stat"] == &"hull" else total * 100.0
		col.add_child(_text(String(u["unit"]) % int(round(shown)), 13, UiKit.MUTED, false))
		if lvl >= int(u["max"]):
			row.add_child(_text("MAX", 15, UiKit.CYAN, true))
		else:
			var cost := MetaCatalog.upgrade_cost(u["id"], lvl)
			var b := _small_button("%d" % cost, UiKit.GOLD, true, _buy_upgrade.bind(u["id"]), 110.0)
			b.disabled = SaveData.salvage < cost
			row.add_child(b)


func _section_gear() -> void:
	_heading("GEAR", "tap to equip")
	for slot in [&"mod", &"suit"]:
		var v := _card(Color(UiKit.BRASS, 0.45))
		v.add_child(_text("WEAPON MOD" if slot == &"mod" else "SUIT", 14, UiKit.BRASS, true))
		for g in MetaCatalog.GEAR:
			if g["slot"] != slot:
				continue
			var owned: bool = g["id"] in SaveData.owned_gear
			var on: bool = SaveData.equipped.get(slot) == g["id"]
			var row := HBoxContainer.new()
			v.add_child(row)
			var col := VBoxContainer.new()
			col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			col.add_theme_constant_override(&"separation", 0)
			row.add_child(col)
			col.add_child(_text(g["name"], 17, UiKit.INK if owned else UiKit.MUTED, false))
			col.add_child(_text(g["text"], 13, UiKit.MUTED, false))
			var b: Button
			if on:
				b = _small_button("ON", UiKit.CYAN, true, _gear.bind(g["id"]), 110.0)
			elif owned:
				b = _small_button("EQUIP", UiKit.CYAN, false, _gear.bind(g["id"]), 110.0)
			else:
				b = _small_button("%d" % g["cost"], UiKit.GOLD, true, _gear.bind(g["id"]), 110.0)
				b.disabled = SaveData.salvage < int(g["cost"])
			row.add_child(b)


func _section_settings() -> void:
	var b := _small_button("SOUND: %s" % ("ON" if SaveData.sound_on else "OFF"), UiKit.MUTED, false,
		func() -> void: SaveData.set_sound(not SaveData.sound_on), 200.0)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_content.add_child(b)


# --- Actions ----------------------------------------------------------------------

func _toast_text(text: String, color := UiKit.GOLD) -> void:
	_toast.text = text
	_toast.add_theme_color_override(&"font_color", color)
	_toast.position.y = 440
	var tw := _toast.create_tween().set_parallel()
	_toast.modulate.a = 1.0
	tw.tween_property(_toast, ^"position:y", 380.0, 1.1).set_ease(Tween.EASE_OUT)
	tw.tween_property(_toast, ^"modulate:a", 0.0, 0.5).set_delay(0.7)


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
		_toast_text("+%d SALVAGE" % got)


func _claim_afk(boosted: bool) -> void:
	if boosted:
		if not await Monetization.show_rewarded(&"afk_boost"):
			return
	var got := SaveData.claim_afk(2 if boosted else 1)
	if got > 0:
		_toast_text("+%d SALVAGE" % got)


func _open_chest() -> void:
	var got := SaveData.open_free_chest()
	if got > 0:
		_toast_text("+%d SALVAGE" % got)


func _buy_upgrade(id: StringName) -> void:
	if SaveData.buy_upgrade(id):
		_toast_text("%s UP" % String(MetaCatalog.upgrade(id)["name"]).to_upper(), UiKit.CYAN)


func _gear(id: StringName) -> void:
	SaveData.buy_or_equip_gear(id)


func _on_refill() -> void:
	if await Monetization.show_rewarded(&"energy_refill"):
		SaveData.add_energy(2)
		_toast_text("+2 ENERGY", UiKit.CYAN)


func _on_dive() -> void:
	if SaveData.spend_energy():
		get_tree().change_scene_to_file(RUN_SCENE)


class _Diamond extends Control:
	func _draw() -> void:
		var c := Vector2(size.x * 0.5, size.y * 0.5)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-9, 0), c + Vector2(0, -11), c + Vector2(9, 0), c + Vector2(0, 11)]), UiKit.GOLD)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-4, 0), c + Vector2(0, -5), c + Vector2(4, 0), c + Vector2(0, 5)]), Color(1, 0.95, 0.8))
