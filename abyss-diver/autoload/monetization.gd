# res://autoload/monetization.gd
# Rewarded ads behind one call: `await Monetization.show_rewarded(&"revive")`.
# Mock provider for now: a full-screen "ad" card that counts down in real time and
# always pays out. AdMob test ads replace _play_mock() later, nothing else changes.
# Rules from the design doc: ads only on paused screens, never auto-played, capped per run.
extends Node

const CAPS := {&"revive": 1, &"reroll": 2, &"claim_all": 1, &"double_salvage": 1}
const MOCK_SECONDS := 1.6

var _used: Dictionary[StringName, int] = {}
var _showing := false


func reset_run() -> void:
	_used.clear()


func uses_left(placement: StringName) -> int:
	if SaveData.DAILY_AD_CAPS.has(placement):
		return SaveData.daily_ads_left(placement)  # hub placements are capped per day
	return int(CAPS.get(placement, 0)) - _used.get(placement, 0)


func can_show(placement: StringName) -> bool:
	return not _showing and uses_left(placement) > 0


## Returns true when the player earned the reward.
func show_rewarded(placement: StringName) -> bool:
	if not can_show(placement):
		return false
	_showing = true
	if SaveData.DAILY_AD_CAPS.has(placement):
		SaveData.note_daily_ad(placement)
	else:
		_used[placement] = _used.get(placement, 0) + 1
	var rewarded := await _play_mock(placement)
	_showing = false
	return rewarded


func _play_mock(placement: StringName) -> bool:
	var layer := CanvasLayer.new()
	layer.layer = 100
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	var bg := ColorRect.new()
	bg.color = Color(0.01, 0.02, 0.04, 0.96)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	var label := Label.new()
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override(&"font", preload("res://assets/fonts/Silkscreen-Regular.ttf"))
	label.add_theme_font_size_override(&"font_size", 22)
	label.add_theme_color_override(&"font_color", Color("73F2FF"))
	bg.add_child(label)
	var end := Time.get_ticks_msec() + int(MOCK_SECONDS * 1000.0)
	while Time.get_ticks_msec() < end:
		label.text = "MOCK AD · %s\n\nreward in %.1f s" % [String(placement).to_upper(), (end - Time.get_ticks_msec()) / 1000.0]
		await get_tree().process_frame
	layer.queue_free()
	return true
