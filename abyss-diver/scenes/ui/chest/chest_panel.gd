# res://scenes/ui/chest/chest_panel.gd
# Boss-chest reveal: three reels spin through upgrade glyphs and stop left to right on
# the three offers. The centre reel (offers[0]) is the free prize; "Claim all 3" plays a
# rewarded ad (once per run) and takes the side reels too. Emits EventBus.chest_claimed.
extends Control

const REEL_SIZE := Vector2(120, 120)
const SPIN_IDS: Array[StringName] = [&"harpoon", &"ballast_core", &"pressure_valve", &"magnet_coil",
	&"hull_plating", &"fin_thrusters", &"abyss_lantern", &"sonar_ping", &"drone_blades", &"echo_chamber"]
const STOP_TIMES: Array[float] = [0.9, 1.35, 1.8]  ## wall-clock seconds, side reels first, prize last

var _offers: Array[Dictionary] = []
var _reels: Array[UpgradeIcon] = []
var _frames: Array[Panel] = []
var _names: Label
var _take: Button
var _all: Button
var _started_ms: int = 0
var _stopped: Array[bool] = [false, false, false]
var _spinning := false
var _done := false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	UiKit.dim(self, 0.8)
	var col := UiKit.column(self, 22)
	var title := UiKit.label("BOSS CHEST", 34, UiKit.GOLD)
	title.add_theme_color_override(&"font_outline_color", Color(1.0, 0.75, 0.3, 0.35))
	title.add_theme_constant_override(&"outline_size", 10)
	col.add_child(title)
	col.add_child(UiKit.label("the titan's hoard", 18, UiKit.MUTED, false))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", 18)
	col.add_child(row)
	for i in 3:
		var frame := Panel.new()
		frame.custom_minimum_size = REEL_SIZE + Vector2(16, 16)
		frame.clip_contents = true
		row.add_child(frame)
		var icon := UpgradeIcon.new()
		icon.position = Vector2(8, 8)
		icon.size = REEL_SIZE
		icon.custom_minimum_size = REEL_SIZE
		frame.add_child(icon)
		_frames.append(frame)
		_reels.append(icon)
	_names = UiKit.label("", 18, UiKit.INK, false)
	_names.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_names.custom_minimum_size = Vector2(470, 80)
	col.add_child(_names)
	_take = UiKit.button("TAKE PRIZE", UiKit.GOLD, true)
	_take.pressed.connect(_claim.bind(false))
	col.add_child(_take)
	_all = UiKit.button("%s CLAIM ALL 3" % UiKit.AD_MARK, UiKit.BRASS)
	_all.pressed.connect(_claim_all)
	col.add_child(_all)
	EventBus.chest_offered.connect(_show)


func _reel_offer(reel: int) -> Dictionary:
	# reel 1 (centre) shows offers[0]; reels 0 and 2 show offers[1], offers[2]
	var idx: int = [1, 0, 2][reel]
	return _offers[idx] if idx < _offers.size() else {}


func _show(offers: Array[Dictionary]) -> void:
	_offers = offers
	_started_ms = Time.get_ticks_msec()
	_stopped = [false, false, false]
	_spinning = true
	_done = false
	_names.text = ""
	_take.disabled = true
	_all.disabled = true
	_all.visible = offers.size() > 1
	for i in 3:
		_style_frame(i, false)
		_frames[i].visible = not _reel_offer(i).is_empty()
	visible = true


func _process(_delta: float) -> void:
	if not visible or not _spinning:
		return
	var t := (Time.get_ticks_msec() - _started_ms) / 1000.0
	for i in 3:
		if _stopped[i] or not _frames[i].visible:
			continue
		var order: int = [0, 2, 1][i]  # left, right, then the prize in the centre
		if t >= STOP_TIMES[order]:
			_stopped[i] = true
			_land(i)
		else:
			if Engine.get_process_frames() % 4 == 0:
				Sfx.play(&"tick", 1.0 + 0.1 * i)
			var icon := _reels[i]
			icon.upgrade_id = SPIN_IDS[int(t * 14.0 + i * 3) % SPIN_IDS.size()]
			icon.color = UiKit.MUTED
			icon.position.y = 8.0 + fmod(t * 900.0, REEL_SIZE.y) - REEL_SIZE.y * 0.5
			icon.queue_redraw()
	if t >= STOP_TIMES[2]:
		_spinning = false
		_reveal()


func _land(i: int) -> void:
	var o := _reel_offer(i)
	var icon := _reels[i]
	icon.upgrade_id = o.get("id", &"")
	icon.color = o.get("accent", UiKit.CYAN) if i != 1 else UiKit.GOLD
	icon.position.y = 8.0
	icon.queue_redraw()
	_style_frame(i, true)
	Sfx.play(&"ding" if i == 1 else &"tick", 1.0, 0.0 if i == 1 else 4.0)
	var f := _frames[i]
	f.pivot_offset = f.size * 0.5
	f.scale = Vector2(1.12, 1.12)
	f.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS) \
		.tween_property(f, ^"scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _style_frame(i: int, landed: bool) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = UiKit.CARD_BG
	var c := UiKit.GOLD if i == 1 else UiKit.BRASS
	box.border_color = c if landed else Color(c, 0.35)
	box.set_border_width_all(4 if i == 1 else 2)
	box.set_corner_radius_all(16)
	if landed and i == 1:
		box.shadow_color = Color(UiKit.GOLD, 0.4)
		box.shadow_size = 16
	_frames[i].add_theme_stylebox_override(&"panel", box)


func _reveal() -> void:
	var prize := _offers[0]
	var lines := "PRIZE: %s — %s" % [prize["name"], prize["text"]]
	for k in range(1, _offers.size()):
		lines += "\n%s" % _offers[k]["name"]
	_names.text = lines
	_take.text = "TAKE %s" % String(prize["name"]).to_upper()
	_take.disabled = false
	_all.disabled = not Monetization.can_show(&"claim_all")
	UiKit.pop_in(_take)


func _claim_all() -> void:
	if _done or _spinning:
		return
	_take.disabled = true
	_all.disabled = true
	if await Monetization.show_rewarded(&"claim_all"):
		_claim(true)
	else:
		_take.disabled = false


func _claim(all: bool) -> void:
	if _done or _spinning:
		return
	_done = true
	visible = false
	var ids: Array[StringName] = []
	for k in (_offers.size() if all else 1):
		ids.append(_offers[k]["id"])
	EventBus.chest_claimed.emit(ids)
