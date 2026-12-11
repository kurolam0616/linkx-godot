class_name Sfx
extends Node

## Tiny WebAudio-style synth: every effect is generated as a 16-bit PCM buffer
## at boot, so the build needs no audio assets.

const RATE := 44100
const BOOST := 1.35

var muted := false
var _players: Array[AudioStreamPlayer] = []
var _cache := {}
var _next := 0
var _seq_id := 0


func _ready() -> void:
	for _i in range(8):
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)


func _tone(f0: float, f1: float, dur: float, wave: String, vol: float) -> AudioStreamWAV:
	var key := "%f|%f|%f|%s|%f" % [f0, f1, dur, wave, vol]
	if _cache.has(key):
		return _cache[key]
	var n := int(RATE * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	var v := clampf(vol * BOOST, 0.0005, 1.0)
	var floor_gain := 0.001 / v
	for i in range(n):
		var t := float(i) / float(n)
		var f := f0 * pow(f1 / f0, t)
		phase += TAU * f / float(RATE)
		var frac := fposmod(phase / TAU, 1.0)
		var s := 0.0
		match wave:
			"sine":
				s = sin(phase)
			"tri":
				s = 4.0 * absf(frac - 0.5) - 1.0
			"saw":
				s = 2.0 * frac - 1.0
			_:
				s = sin(phase)
		var env := v * pow(floor_gain, t)
		var sample := int(clampf(s * env, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, sample)
	var st := AudioStreamWAV.new()
	st.format = AudioStreamWAV.FORMAT_16_BITS
	st.mix_rate = RATE
	st.stereo = false
	st.data = data
	_cache[key] = st
	return st


func _play(st: AudioStreamWAV) -> void:
	if muted or _players.is_empty():
		return
	var p: AudioStreamPlayer = _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = st
	p.play()


func move() -> void:
	_play(_tone(320, 320, 0.05, "sine", 0.06))


func rotate() -> void:
	_play(_tone(440, 620, 0.08, "tri", 0.09))


func drop() -> void:
	_play(_tone(190, 65, 0.16, "tri", 0.22))


func invalid() -> void:
	_play(_tone(130, 95, 0.14, "saw", 0.10))


func win() -> void:
	_arpeggio([523.25, 659.25, 783.99, 1046.50], "tri", 0.28, 0.14, 85.0)


func lose() -> void:
	_arpeggio([392.00, 349.23, 311.13, 261.63], "saw", 0.30, 0.09, 110.0)


func click() -> void:
	_play(_tone(520, 560, 0.06, "tri", 0.08))


func _arpeggio(notes: Array, wave: String, dur: float, vol: float, gap_ms: float) -> void:
	_seq_id += 1
	var id := _seq_id
	for i in range(notes.size()):
		if i > 0:
			await get_tree().create_timer(gap_ms / 1000.0).timeout
		if id != _seq_id or not is_inside_tree():
			return
		_play(_tone(notes[i], notes[i], dur, wave, vol))
