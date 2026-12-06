# res://scenes/ui/results/revive_panel.gd
# Shown once, when the diver first runs out of hull. Never auto-plays the ad: the
# player chooses. Emits EventBus.revive_answered(accepted) after the ad has paid out.
extends Control

var _depth_label: Label
var _revive: Button
var _surface: Button
var _busy := false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	UiKit.dim(self, 0.72)
	var col := UiKit.column(self, 20)
	col.add_child(UiKit.label("HULL BREACHED", 34, UiKit.CORAL))
	_depth_label = UiKit.label("", 20, UiKit.MUTED, false)
	col.add_child(_depth_label)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 20)
	col.add_child(spacer)
	_revive = UiKit.button("%s REVIVE" % UiKit.AD_MARK, UiKit.CYAN, true)
	_revive.pressed.connect(_answer.bind(true))
	col.add_child(_revive)
	col.add_child(UiKit.label("full hull · 2 s shield · clears the water", 15, UiKit.MUTED, false))
	_surface = UiKit.button("SURFACE", UiKit.MUTED)
	_surface.pressed.connect(_answer.bind(false))
	col.add_child(_surface)
	EventBus.revive_offered.connect(_show)
	EventBus.depth_changed.connect(func(d: float, m: float) -> void:
		_depth_label.text = "%d m down · %d m to the Leviathan" % [int(d), maxi(int(m - d), 0)] if d < m \
			else "%d m down · the Leviathan is here" % int(d))


func _show() -> void:
	_busy = false
	_revive.disabled = not Monetization.can_show(&"revive")
	visible = true
	UiKit.pop_in(_revive, 0.1)


func _answer(accept: bool) -> void:
	if _busy:
		return
	_busy = true
	var ok := false
	if accept:
		ok = await Monetization.show_rewarded(&"revive")
	visible = false
	EventBus.revive_answered.emit(ok)
