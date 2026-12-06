# res://scenes/ui/level_up/level_up_panel.gd
# Shows the LevelSystem's offers as three cards while the tree is paused.
# Look follows the "Level-up draft" board: border in the card's kind colour
# (brass = weapon, sonar cyan = passive), outer glow only for Rare (cyan) and
# Abyssal (gold). Emits EventBus.upgrade_chosen; never touches gameplay nodes.
extends Control

const INPUT_LOCK := 0.35  ## ignore taps right after opening, so a swipe can't pick by accident
const KIND_COLORS := {"WEAPON": Color("F0C060"), "PASSIVE": Color("73F2FF"), "EVOLUTION": Color("FFC95A")}
const CARD_BG := Color("071628")
const TEXT_MUTED := Color("A9C0CC")

@export var title_font: Font = preload("res://assets/fonts/Silkscreen-Regular.ttf")
@export var body_font: Font = preload("res://assets/fonts/SpaceGrotesk-Medium.ttf")

var _cards: VBoxContainer
var _level_label: Label
var _locked_until: int = 0
var _reroll: Button


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.004, 0.02, 0.047, 0.74)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var column := VBoxContainer.new()
	column.set_anchors_preset(Control.PRESET_FULL_RECT)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override(&"separation", 16)
	add_child(column)
	_level_label = _label("LEVEL 2", 16, Color("73F2FF"), title_font)
	_level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_level_label)
	var title := _label("THE DEEP OFFERS", 32, Color("F2FAFF"), title_font)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override(&"font_outline_color", Color(0.45, 0.95, 1.0, 0.35))
	title.add_theme_constant_override(&"outline_size", 8)
	column.add_child(title)
	var center := CenterContainer.new()
	column.add_child(center)
	_cards = VBoxContainer.new()
	_cards.add_theme_constant_override(&"separation", 18)
	center.add_child(_cards)
	_reroll = UiKit.button("", UiKit.BRASS, false, 280.0)
	_reroll.pressed.connect(_on_reroll)
	column.add_child(_reroll)
	EventBus.level_up_offered.connect(_show_offers)
	EventBus.player_leveled_up.connect(func(level: int) -> void: _level_label.text = "LEVEL %d" % level)


func _label(text: String, font_size: int, color: Color, font: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override(&"font_size", font_size)
	l.add_theme_color_override(&"font_color", color)
	if font:
		l.add_theme_font_override(&"font", font)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _show_offers(offers: Array[Dictionary]) -> void:
	for c in _cards.get_children():
		c.queue_free()
	for i in offers.size():
		var card := _make_card(offers[i])
		_cards.add_child(card)
		card.modulate.a = 0.0
		card.pivot_offset = card.custom_minimum_size * 0.5
		card.scale = Vector2(0.9, 0.9)
		var tw := card.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel()
		tw.tween_property(card, ^"modulate:a", 1.0, 0.18).set_delay(0.07 * i)
		tw.tween_property(card, ^"scale", Vector2.ONE, 0.28).set_delay(0.07 * i) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_locked_until = Time.get_ticks_msec() + int(INPUT_LOCK * 1000.0)
	var left := Monetization.uses_left(&"reroll")
	_reroll.visible = left > 0
	_reroll.disabled = false
	_reroll.text = "%s REROLL  (%d)" % [UiKit.AD_MARK, left]
	visible = true


func _on_reroll() -> void:
	if Time.get_ticks_msec() < _locked_until or _reroll.disabled:
		return
	_reroll.disabled = true
	if await Monetization.show_rewarded(&"reroll"):
		EventBus.reroll_requested.emit()
	else:
		_reroll.disabled = false


func _make_card(offer: Dictionary) -> Button:
	var kind: String = offer.get("kind", "PASSIVE")
	var kind_color: Color = KIND_COLORS[kind]
	var rarity: String = offer["rarity"]
	var glow: Color = offer["rarity_color"]
	var border := glow if rarity in ["Abyssal", "Evolution"] else kind_color
	var b := Button.new()
	b.custom_minimum_size = Vector2(486, 124)
	b.focus_mode = Control.FOCUS_NONE
	for state in [&"normal", &"hover", &"pressed"]:
		var box := StyleBoxFlat.new()
		box.bg_color = CARD_BG if state != &"pressed" else CARD_BG.lightened(0.08)
		box.border_color = border
		box.set_border_width_all(3)
		box.set_corner_radius_all(16)
		if glow.a > 0.0:
			box.shadow_color = Color(glow, 0.35)
			box.shadow_size = 14
		b.add_theme_stylebox_override(state, box)
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 20
	row.offset_right = -16
	row.add_theme_constant_override(&"separation", 18)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	var icon := UpgradeIcon.new()
	icon.upgrade_id = offer["id"]
	icon.color = border
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var text := VBoxContainer.new()
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override(&"separation", 2)
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(text)
	var tag := kind if rarity in ["Common", "Evolution"] else "%s · %s" % [kind, rarity.to_upper()]
	if offer.get("new", false):
		tag = "NEW " + kind
	text.add_child(_label(tag, 13, border, title_font))
	var head := String(offer["name"]) if kind == "EVOLUTION" else "%s · Lv %d" % [offer["name"], offer["level"]]
	text.add_child(_label(head, 24, offer["accent"], body_font))
	var desc := _label(offer["text"], 17, TEXT_MUTED, body_font)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_child(desc)
	b.pressed.connect(_choose.bind(offer["id"]))
	return b


func _choose(upgrade_id: StringName) -> void:
	if Time.get_ticks_msec() < _locked_until:
		return
	visible = false
	Sfx.play(&"click")
	EventBus.upgrade_chosen.emit(upgrade_id)
