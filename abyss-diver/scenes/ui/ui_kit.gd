# res://scenes/ui/ui_kit.gd
# Shared builders for the overlay panels, so they all speak the same visual language:
# Silkscreen headings, Space Grotesk body, dark navy cards, cyan / brass / gold accents.
class_name UiKit
extends RefCounted

const TITLE_FONT := preload("res://assets/fonts/Silkscreen-Regular.ttf")
const BODY_FONT := preload("res://assets/fonts/SpaceGrotesk-Medium.ttf")
const CYAN := Color("73F2FF")
const BRASS := Color("F0C060")
const GOLD := Color("FFC95A")
const CORAL := Color("FF5A6E")
const INK := Color("F2FAFF")
const MUTED := Color("A9C0CC")
const CARD_BG := Color("071628")
const AD_MARK := "AD"  ## shown on every button that plays a rewarded ad (plain text: web builds have no glyph fallback)


static func label(text: String, font_size: int, color: Color, title := true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override(&"font", TITLE_FONT if title else BODY_FONT)
	l.add_theme_font_size_override(&"font_size", font_size)
	l.add_theme_color_override(&"font_color", color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func dim(parent: Control, alpha := 0.78) -> ColorRect:
	var d := ColorRect.new()
	d.color = Color(0.004, 0.02, 0.047, alpha)
	d.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(d)
	return d


static func column(parent: Control, gap := 18) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	c.add_theme_constant_override(&"separation", gap)
	parent.add_child(c)
	return c


## filled = primary action. Ad buttons are brass-outlined and carry AD_MARK.
static func button(text: String, color: Color, filled := false, width := 360.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(width, 64)
	b.clip_text = true
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override(&"font", TITLE_FONT)
	b.add_theme_font_size_override(&"font_size", 20)
	for state in [&"normal", &"hover", &"pressed", &"disabled"]:
		var box := StyleBoxFlat.new()
		box.bg_color = color if filled else Color(CARD_BG, 0.92)
		if state == &"pressed":
			box.bg_color = box.bg_color.lightened(0.1)
		box.border_color = color
		box.set_border_width_all(3)
		box.set_corner_radius_all(14)
		if filled:
			box.shadow_color = Color(color, 0.35)
			box.shadow_size = 12
		if state == &"disabled":
			box.bg_color = Color(CARD_BG, 0.6)
			box.border_color = Color(color, 0.25)
			box.shadow_size = 0
		b.add_theme_stylebox_override(state, box)
	var text_color := Color("03141C") if filled else color
	for c in [&"font_color", &"font_hover_color", &"font_pressed_color"]:
		b.add_theme_color_override(c, text_color)
	b.add_theme_color_override(&"font_disabled_color", Color(color, 0.3))
	b.pressed.connect(Sfx.play.bind(&"click"))
	return b


## Pop-in used by every panel: fade + slight overshoot scale.
static func pop_in(node: Control, delay := 0.0) -> void:
	node.modulate.a = 0.0
	node.pivot_offset = node.size * 0.5 if node.size != Vector2.ZERO else node.custom_minimum_size * 0.5
	node.scale = Vector2(0.88, 0.88)
	var tw := node.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel()
	tw.tween_property(node, ^"modulate:a", 1.0, 0.2).set_delay(delay)
	tw.tween_property(node, ^"scale", Vector2.ONE, 0.3).set_delay(delay) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
