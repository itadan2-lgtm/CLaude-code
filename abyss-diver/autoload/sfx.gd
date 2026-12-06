# res://autoload/sfx.gd
# All sound goes through here: `Sfx.play(&"kill")`. A small pool of players, a minimum
# gap per sound so a crowd dying doesn't become a wall of noise, slight random pitch so
# repeats don't sound robotic, and the pearl "combo" pitch that climbs while you collect.
# Sounds are synthesised by tools/sfx_synth.py.
extends Node

const VOICES := 20
## name: [volume_db, min_gap_seconds, pitch_jitter]
const SOUNDS := {
	&"shot": [-14.0, 0.06, 0.08], &"rail": [-8.0, 0.1, 0.04], &"sonar": [-13.0, 0.12, 0.03],
	&"hit": [-20.0, 0.035, 0.15], &"crit": [-10.0, 0.08, 0.05], &"kill": [-14.0, 0.03, 0.12],
	&"pearl": [-15.0, 0.025, 0.0], &"hurt": [-4.0, 0.1, 0.05], &"levelup": [-6.0, 0.2, 0.0],
	&"warning": [-3.0, 1.0, 0.0], &"slam": [-4.0, 0.15, 0.06], &"orb": [-17.0, 0.07, 0.1],
	&"tick": [-12.0, 0.03, 0.1], &"ding": [-5.0, 0.2, 0.0], &"click": [-10.0, 0.04, 0.05],
	&"revive": [-4.0, 0.5, 0.0], &"victory": [-3.0, 1.0, 0.0], &"boom": [-3.0, 0.2, 0.0],
}
const PEARL_STEP := 0.045  ## pitch added per pearl in a chain
const PEARL_MAX := 1.9
const PEARL_RESET := 0.6  ## seconds without a pearl before the chain resets

var enabled := true:
	set(v):
		enabled = v
		if _ambient:
			_ambient.stream_paused = not v

var _streams: Dictionary = {}
var _voices: Array[AudioStreamPlayer] = []
var _next_voice: int = 0
var _last_played: Dictionary = {}
var _pearl_chain: int = 0
var _pearl_last: float = -10.0
var _ambient: AudioStreamPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for id in SOUNDS:
		var path := "res://assets/sfx/%s.wav" % id
		if ResourceLoader.exists(path):
			_streams[id] = load(path)
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_voices.append(p)
	_ambient = AudioStreamPlayer.new()
	_ambient.stream = load("res://assets/sfx/ambient.wav")
	_ambient.volume_db = -14.0
	add_child(_ambient)


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func play(id: StringName, pitch: float = 1.0, volume_offset: float = 0.0) -> void:
	if not enabled or not _streams.has(id):
		return
	var cfg: Array = SOUNDS[id]
	var now := _now()
	if now - float(_last_played.get(id, -10.0)) < float(cfg[1]):
		return
	_last_played[id] = now
	var p := _voices[_next_voice]
	_next_voice = (_next_voice + 1) % VOICES
	p.stream = _streams[id]
	p.volume_db = float(cfg[0]) + volume_offset
	p.pitch_scale = pitch * (1.0 + randf_range(-1.0, 1.0) * float(cfg[2]))
	p.play()


## Pearl pickups climb in pitch while they keep coming: the "slot machine" feel.
func play_pearl() -> void:
	var now := _now()
	_pearl_chain = _pearl_chain + 1 if now - _pearl_last < PEARL_RESET else 0
	_pearl_last = now
	play(&"pearl", minf(1.0 + _pearl_chain * PEARL_STEP, PEARL_MAX))


func play_ambient(volume_db: float = -14.0) -> void:
	_ambient.volume_db = volume_db
	if not _ambient.playing:
		_ambient.play()
	_ambient.stream_paused = not enabled
