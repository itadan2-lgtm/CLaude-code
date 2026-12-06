# res://scenes/ui/results/results_panel.gd
# End of a dive. The headline is the near miss: how close you came to the Leviathan (or
# how little HP it had left), because "so close" is what brings players back. Salvage
# counts up; Double Salvage is an optional rewarded ad, once per run.
extends Control

var _title: Label
var _near: Label
var _stats: Label
var _salvage: Label
var _total: Label
var _double: Button
var _again: Button
var _hub: Button
var _summary: Dictionary = {}
var _shown_salvage: float = 0.0
var _target_salvage: int = 0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	UiKit.dim(self, 0.88)
	var col := UiKit.column(self, 16)
	_title = UiKit.label("", 32, UiKit.INK)
	_title.add_theme_constant_override(&"outline_size", 10)
	col.add_child(_title)
	_near = UiKit.label("", 21, UiKit.CORAL, false)
	_near.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_near.custom_minimum_size = Vector2(470, 0)
	col.add_child(_near)
	_stats = UiKit.label("", 19, UiKit.MUTED, false)
	_stats.add_theme_constant_override(&"line_spacing", 6)
	col.add_child(_stats)
	col.add_child(UiKit.label("SALVAGE", 16, UiKit.BRASS))
	_salvage = UiKit.label("0", 48, UiKit.GOLD)
	col.add_child(_salvage)
	_total = UiKit.label("", 15, UiKit.MUTED, false)
	col.add_child(_total)
	_double = UiKit.button("%s DOUBLE SALVAGE" % UiKit.AD_MARK, UiKit.BRASS)
	_double.pressed.connect(_on_double)
	col.add_child(_double)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", 14)
	col.add_child(row)
	_hub = UiKit.button("HUB", UiKit.MUTED, false, 150.0)
	_hub.pressed.connect(_on_hub)
	row.add_child(_hub)
	_again = UiKit.button("DIVE AGAIN", UiKit.CYAN, true, 236.0)
	_again.pressed.connect(_on_again)
	row.add_child(_again)
	EventBus.run_ended.connect(_show)


func _show(summary: Dictionary) -> void:
	_summary = summary
	var won: bool = summary["victory"]
	_title.text = "TRENCH CLEARED" if won else "THE DEEP TOOK YOU"
	_title.add_theme_color_override(&"font_color", UiKit.GOLD if won else UiKit.INK)
	_title.add_theme_color_override(&"font_outline_color", Color(UiKit.GOLD if won else UiKit.CYAN, 0.3))
	_near.text = summary["near_miss"]
	_near.add_theme_color_override(&"font_color", UiKit.GOLD if won else UiKit.CORAL)
	var t: float = summary["time"]
	var titans: int = summary["titans"]
	var p: int = summary.get("pressure", 0)
	_stats.text = "%s%s  ·  %d m  ·  %02d:%02d\n%d kills  ·  level %d  ·  %d %s  ·  %d elites" % [
		summary.get("trench", "The Shelf"), "  P%d" % p if p > 0 else "", int(summary["depth"]),
		int(t) / 60, int(t) % 60, summary["kills"], summary["level"],
		titans, "titan" if titans == 1 else "titans", summary.get("elites", 0)]
	if int(summary.get("materials", 0)) > 0:
		_stats.text += "\n+%d %s" % [summary["materials"], summary["material_name"]]
	if summary.get("record", false):
		_stats.text += "\nNEW DEPTH RECORD"
	if summary.get("first_dive", false):
		_stats.text += "\nfirst dive today: +50% Salvage"
	_shown_salvage = 0.0
	_target_salvage = summary["salvage"]
	_double.disabled = not Monetization.can_show(&"double_salvage")
	_double.text = "%s DOUBLE SALVAGE" % UiKit.AD_MARK
	var energy := SaveData.get_energy()
	_again.disabled = energy <= 0
	_again.text = "DIVE  -1 ENERGY" if energy > 0 else "NO ENERGY"
	visible = true
	UiKit.pop_in(_double, 0.5)
	UiKit.pop_in(_again, 0.6)


func _process(delta: float) -> void:
	if not visible:
		return
	_shown_salvage = move_toward(_shown_salvage, _target_salvage, maxf(_target_salvage * 0.9, 40.0) * delta)
	_salvage.text = "+%d" % int(_shown_salvage)
	_total.text = "bank: %d" % SaveData.salvage


func _on_double() -> void:
	_double.disabled = true
	if await Monetization.show_rewarded(&"double_salvage"):
		SaveData.add_salvage(int(_summary["salvage"]))
		_target_salvage *= 2
		_double.text = "SALVAGE DOUBLED"


func _on_again() -> void:
	if not SaveData.spend_energy():
		return
	get_tree().paused = false
	get_tree().reload_current_scene()


func _on_hub() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/hub/hub.tscn")
