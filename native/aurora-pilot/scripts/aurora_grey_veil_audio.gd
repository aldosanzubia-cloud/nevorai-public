extends Node3D
## Original procedural non-musical SFX for the Velo Gris encounter.
## Generates short mono 16-bit PCM WAV cues in memory (22050 Hz, amplitude <= 0.28).
## Zero external assets, zero real-weapon audio, strict mute/focus/pause/output guards.

const MIX_RATE: int = 22050
const GAINS: Array[float] = [0.0, 0.44, 0.78] # 0=Silencio, 1=Suave, 2=Normal
const BASE_DB: float = -10.0
const LABELS := ["Silencio", "Suave", "Normal"]

var sound_mode: int = 2
var audible_output: bool = true
var audio_paused: bool = false
var last_cue: String = ""
var cue_counts: Dictionary = {}

var _players: Dictionary = {}
var _window_unfocused: bool = false
var _app_paused: bool = false
var _tree_paused: bool = false
var _built: bool = false


func _ready() -> void:
	name = "GreyVeilAudio"
	if not _built:
		setup()


func setup() -> void:
	if _built:
		return
	_built = true
	audible_output = _driver_has_real_output()
	var specs := {
		"pulse": _synth_pulse(),
		"shield": _synth_shield(),
		"dash": _synth_dash(),
		"alert": _synth_alert(),
		"victory": _synth_victory(),
		"defeat": _synth_defeat(),
	}
	for cue_name: String in specs.keys():
		var p := AudioStreamPlayer3D.new()
		p.name = "Cue_" + cue_name
		p.stream = specs[cue_name]
		p.unit_size = 6.0
		p.max_distance = 36.0
		p.max_polyphony = 1
		p.max_db = -4.0
		p.volume_db = -80.0
		add_child(p)
		_players[cue_name] = p
		cue_counts[cue_name] = 0


static func _driver_has_real_output() -> bool:
	return DisplayServer.get_name() != "headless" and AudioServer.get_driver_name().to_lower() != "dummy"


func _has_audio_output() -> bool:
	if not audible_output:
		return false
	if AudioServer.get_bus_count() > 0 and AudioServer.is_bus_mute(0):
		return false
	return true


func _sync_pause_state() -> bool:
	var tree_p: bool = _tree_paused or (is_inside_tree() and get_tree() != null and get_tree().paused)
	audio_paused = _window_unfocused or _app_paused or tree_p
	return audio_paused


func set_sound_mode(mode: int) -> void:
	if mode < 0 or mode >= GAINS.size():
		sound_mode = 0
		stop_all()
		return
	sound_mode = mode
	if sound_mode == 0:
		stop_all()


func cycle_sound_mode() -> int:
	set_sound_mode((sound_mode + 2) % GAINS.size()) # Normal -> Suave -> Silencio
	return sound_mode


func mode_label() -> String:
	return "Sonido: " + LABELS[clampi(sound_mode, 0, LABELS.size() - 1)]


func set_audible_output(available: bool) -> void:
	audible_output = available
	if not _has_audio_output():
		stop_all()


func stop_all() -> void:
	for p: AudioStreamPlayer3D in _players.values():
		if is_instance_valid(p):
			p.stop()
			p.volume_db = -80.0


func play_cue(cue_name: String, world_pos: Vector3 = Vector3.ZERO) -> bool:
	if not _built:
		setup()
	if not _players.has(cue_name):
		return false
	if sound_mode <= 0 or sound_mode >= GAINS.size() or _sync_pause_state() or not _has_audio_output():
		stop_all()
		return false
	var p: AudioStreamPlayer3D = _players[cue_name]
	if not is_instance_valid(p):
		return false
	if world_pos.is_finite():
		p.global_position = world_pos
	var db: float = clampf(BASE_DB + linear_to_db(GAINS[sound_mode]), -60.0, -4.0)
	p.volume_db = db
	last_cue = cue_name
	cue_counts[cue_name] = int(cue_counts.get(cue_name, 0)) + 1
	if _driver_has_real_output():
		p.stop()
		p.play()
	return true


func is_any_playing() -> bool:
	for p: AudioStreamPlayer3D in _players.values():
		if is_instance_valid(p) and p.playing:
			return true
	return false


func _make_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var pcm := PackedByteArray()
	pcm.resize(samples.size() * 2)
	for i in range(samples.size()):
		pcm.encode_s16(i * 2, roundi(clampf(samples[i], -0.28, 0.28) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	wav.data = pcm
	return wav


func _synth_pulse() -> AudioStreamWAV:
	var n: int = roundi(float(MIX_RATE) * 0.20)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	for i in range(n):
		var u: float = float(i) / float(n)
		var freq: float = lerpf(420.0, 820.0, pow(u, 0.65))
		ph = fposmod(ph + TAU * freq / float(MIX_RATE), TAU)
		var env: float = sin(minf(u / 0.08, 1.0) * PI * 0.5) * pow(1.0 - u, 1.6)
		out[i] = env * (0.21 * sin(ph) + 0.05 * sin(ph * 2.0))
	return _make_wav(out)


func _synth_shield() -> AudioStreamWAV:
	var n: int = roundi(float(MIX_RATE) * 0.30)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in range(n):
		var t: float = float(i) / float(MIX_RATE)
		var u: float = float(i) / float(n)
		var env: float = sin(minf(u / 0.14, 1.0) * PI * 0.5) * pow(1.0 - u, 1.25)
		out[i] = env * (0.14 * sin(TAU * 330.0 * t) + 0.10 * sin(TAU * 495.0 * t) + 0.03 * sin(TAU * 660.0 * t))
	return _make_wav(out)


func _synth_dash() -> AudioStreamWAV:
	var n: int = roundi(float(MIX_RATE) * 0.18)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	for i in range(n):
		var u: float = float(i) / float(n)
		var freq: float = lerpf(640.0, 220.0, u)
		ph = fposmod(ph + TAU * freq / float(MIX_RATE), TAU)
		var env: float = sin(u * PI)
		out[i] = env * (0.18 * sin(ph) + 0.05 * sin(ph * 1.5))
	return _make_wav(out)


func _synth_alert() -> AudioStreamWAV:
	var n: int = roundi(float(MIX_RATE) * 0.28)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	for i in range(n):
		var u: float = float(i) / float(n)
		var freq: float = 220.0 if u < 0.48 else 295.0
		ph = fposmod(ph + TAU * freq / float(MIX_RATE), TAU)
		var local_u: float = (u / 0.48) if u < 0.48 else ((u - 0.48) / 0.52)
		var env: float = sin(clampf(local_u, 0.0, 1.0) * PI)
		out[i] = env * (0.20 * sin(ph) + 0.05 * sin(ph * 2.0))
	return _make_wav(out)


func _synth_victory() -> AudioStreamWAV:
	var n: int = roundi(float(MIX_RATE) * 0.38)
	var out := PackedFloat32Array()
	out.resize(n)
	var notes: Array[float] = [392.0, 493.88, 587.33]
	var ph := 0.0
	for i in range(n):
		var u: float = float(i) / float(n)
		var idx: int = clampi(int(u * 3.0), 0, 2)
		var lu: float = fposmod(u * 3.0, 1.0)
		ph = fposmod(ph + TAU * notes[idx] / float(MIX_RATE), TAU)
		var env: float = sin(minf(lu / 0.12, 1.0) * PI * 0.5) * pow(1.0 - lu * 0.72, 1.4)
		out[i] = env * (0.19 * sin(ph) + 0.05 * sin(ph * 2.0))
	return _make_wav(out)


func _synth_defeat() -> AudioStreamWAV:
	var n: int = roundi(float(MIX_RATE) * 0.38)
	var out := PackedFloat32Array()
	out.resize(n)
	var notes: Array[float] = [293.66, 246.94, 196.0]
	var ph := 0.0
	for i in range(n):
		var u: float = float(i) / float(n)
		var idx: int = clampi(int(u * 3.0), 0, 2)
		var lu: float = fposmod(u * 3.0, 1.0)
		ph = fposmod(ph + TAU * notes[idx] / float(MIX_RATE), TAU)
		var env: float = sin(minf(lu / 0.10, 1.0) * PI * 0.5) * pow(1.0 - lu * 0.65, 1.2)
		out[i] = env * (0.18 * sin(ph) + 0.04 * sin(ph * 2.0))
	return _make_wav(out)


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		_window_unfocused = true
		_sync_pause_state()
		stop_all()
	elif what == NOTIFICATION_APPLICATION_PAUSED:
		_app_paused = true
		_sync_pause_state()
		stop_all()
	elif what == NOTIFICATION_PAUSED:
		_tree_paused = true
		_sync_pause_state()
		stop_all()
	elif what == NOTIFICATION_EXIT_TREE:
		stop_all()
	elif what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_WM_WINDOW_FOCUS_IN]:
		_window_unfocused = false
		_sync_pause_state()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		_app_paused = false
		_sync_pause_state()
	elif what == NOTIFICATION_UNPAUSED:
		_tree_paused = false
		_sync_pause_state()
