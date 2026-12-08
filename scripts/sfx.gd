extends Node
## Tiny procedural sound bank. Every effect is generated at load (no assets):
## short sine/noise blips, so pickup, level-ups, purchases and abilities have
## audible feedback without shipping audio files.

const RATE := 22050
const POOL := 14

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next: int = 0
var _last_chip_ms: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in POOL:
		var p := AudioStreamPlayer.new()
		p.volume_db = -7.0
		add_child(p)
		_players.append(p)

	_streams["chip"] = _tone(1560.0, 0.055, 0.35, 26.0, 0.20)
	_streams["chip2"] = _tone(1180.0, 0.060, 0.30, 22.0, 0.15)
	_streams["level"] = _chord([523.25, 659.25, 783.99], 0.42, 0.30, 3.2)
	_streams["buy"] = _tone(620.0, 0.14, 0.30, 14.0, 0.35)
	_streams["nova"] = _sweep(180.0, 900.0, 0.34, 0.35, 4.0)
	_streams["gold"] = _chord([659.25, 987.77, 1318.51], 0.50, 0.28, 3.0)
	_streams["prestige"] = _chord([130.81, 196.0, 261.63, 392.0], 1.10, 0.30, 1.8)
	_streams["bad"] = _tone(150.0, 0.16, 0.35, 12.0, 0.40)
	_streams["click"] = _tone(880.0, 0.035, 0.18, 40.0, 0.0)
	# Slot cabinet: a mechanical lever pull, reel ticks while spinning, a solid
	# reel-stop thunk, then a win chime (or a bigger jackpot fanfare).
	_streams["slot_lever"] = _chord([110.0, 165.0], 0.22, 0.46, 19.0)
	_streams["slot_tick"] = _tone(1500.0, 0.028, 0.16, 70.0, 0.25)
	_streams["reel_stop"] = _tone(190.0, 0.13, 0.38, 30.0, 0.55)
	_streams["slot_win"] = _chord([523.25, 659.25, 783.99, 1046.5], 0.60, 0.30, 2.4)
	_streams["jackpot"] = _chord([523.25, 659.25, 783.99, 1046.5, 1318.51], 0.95, 0.34, 1.6)
	_streams["roulette_spin"] = _sweep(760.0, 220.0, 1.60, 0.20, 1.0)
	_streams["ball_drop"] = _tone(260.0, 0.10, 0.35, 32.0, 0.40)

	GameState.chip_collected.connect(_on_chip)
	GameState.level_changed.connect(_on_level)
	GameState.node_level_changed.connect(_on_node)
	GameState.prestige_changed.connect(_on_prestige)
	GameState.tool_changed.connect(_on_tool)
	GameState.notice.connect(_on_notice)


func play(id: String, pitch: float = 1.0) -> void:
	var stream: AudioStream = _streams.get(id)
	if stream == null or _players.is_empty():
		return
	var p: AudioStreamPlayer = _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = stream
	p.pitch_scale = clampf(pitch, 0.5, 2.0)
	p.play()


## Stop every voice. Called before quitting so a still-playing WAV does not
## survive into engine teardown as a leaked AudioStreamPlayback.
func stop_all() -> void:
	for p in _players:
		if p != null and p.playing:
			p.stop()


func _exit_tree() -> void:
	stop_all()


# --- signal hooks ----------------------------------------------------------

func _on_chip(_value: float, _crit: bool) -> void:
	var now := Time.get_ticks_msec()
	if now - _last_chip_ms < 55:
		return
	_last_chip_ms = now
	play("chip" if randf() < 0.7 else "chip2", randf_range(0.9, 1.12))


func _on_level(_level: int) -> void:
	play("level")


func _on_node(id: String, level: int) -> void:
	if id == "" or level <= 0:
		return
	play("buy", randf_range(0.96, 1.05))


func _on_prestige(_marks: int) -> void:
	play("prestige")


func _on_tool(_tool: String) -> void:
	play("click", 0.8)


func _on_notice(_text: String, tone: int) -> void:
	if tone == 2:
		play("bad")


# --- synthesis -------------------------------------------------------------

func _new_wav(count: int, data: PackedByteArray) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	stream.data = data
	return stream


func _tone(freq: float, dur: float, vol: float, decay: float, harmonic: float) -> AudioStreamWAV:
	var count := maxi(1, int(dur * float(RATE)))
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var t := float(i) / float(RATE)
		var env := exp(-decay * t)
		var s := sin(TAU * freq * t) * (1.0 - harmonic) + sin(TAU * freq * 2.0 * t) * harmonic
		var v := int(clampf(s * env * vol, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, v)
	return _new_wav(count, data)


func _chord(freqs: Array, dur: float, vol: float, decay: float) -> AudioStreamWAV:
	var count := maxi(1, int(dur * float(RATE)))
	var data := PackedByteArray()
	data.resize(count * 2)
	var n := maxf(1.0, float(freqs.size()))
	for i in count:
		var t := float(i) / float(RATE)
		var env := exp(-decay * t)
		var s := 0.0
		for f in freqs:
			s += sin(TAU * float(f) * t)
		s /= n
		var v := int(clampf(s * env * vol, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, v)
	return _new_wav(count, data)


func _sweep(f0: float, f1: float, dur: float, vol: float, decay: float) -> AudioStreamWAV:
	var count := maxi(1, int(dur * float(RATE)))
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase := 0.0
	for i in count:
		var t := float(i) / float(RATE)
		var f := lerpf(f0, f1, clampf(t / dur, 0.0, 1.0))
		phase += TAU * f / float(RATE)
		var env := exp(-decay * t)
		var s := sin(phase) + 0.3 * sin(phase * 2.0)
		var v := int(clampf(s * env * vol, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, v)
	return _new_wav(count, data)
