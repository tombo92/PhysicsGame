extends Node
## Sound effects and haptics. Every sound is synthesised at startup (a few
## KB of samples, no audio files in the download) so the web build stays
## small. Browsers only start audio after the first tap; until then play()
## is silently ignored by the engine.
##
## Besides one-shots there is one continuous sound, the push hiss: it loops
## all the time a level is open and set_push() rides its volume and pitch.

const RATE := 22050
const VOICES := 6

var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _push_player: AudioStreamPlayer
var _push_level := 0.0


func _ready() -> void:
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.volume_db = -6.0
		add_child(p)
		_players.append(p)
	_streams["tap"] = _make(0.05, func(t: float) -> float:
		return sin(TAU * lerpf(1250.0, 850.0, t / 0.05) * t) * exp(-t * 70.0) * 0.5)
	_streams["blip"] = _make(0.12, func(t: float) -> float:
		return _tone(660.0 + 220.0 * minf(t * 20.0, 1.0), t) * exp(-t * 28.0) * 0.4)
	_streams["bonk"] = _make(0.12, func(t: float) -> float:
		return (sin(TAU * 150.0 * t) + randf_range(-0.3, 0.3)) * exp(-t * 40.0) * 0.55)
	_streams["win"] = _make(0.9, func(t: float) -> float:
		var s := 0.0
		var notes := [523.25, 659.25, 783.99, 1046.5]
		for i in notes.size():
			var start := i * 0.09
			if t >= start:
				var u := t - start
				s += _tone(notes[i], u) * exp(-u * (5.0 if i == 3 else 9.0)) * 0.3
		return s)
	_streams["fail"] = _make(0.4, func(t: float) -> float:
		var noise := randf_range(-1.0, 1.0) * exp(-t * 45.0) * 0.5
		var f := lerpf(520.0, 110.0, minf(t / 0.35, 1.0))
		return noise + sin(TAU * f * t) * exp(-t * 7.0) * 0.4)
	_streams["whoosh"] = _make(0.25, func(t: float) -> float:
		return randf_range(-1.0, 1.0) * sin(PI * t / 0.25) * 0.18)
	_streams["sparkle"] = _make(0.6, func(t: float) -> float:
		var s := 0.0
		for f in [1567.98, 2093.0, 2637.0]:
			s += sin(TAU * f * t + f) * 0.12
		return s * exp(-t * 6.0) * (0.6 + 0.4 * sin(TAU * 18.0 * t)))
	# A sleeping lamp wakes up (chapter 7): a glassy bell, pitched per lamp
	# so several lamps build a chord.
	_streams["chime"] = _make(0.9, func(t: float) -> float:
		var s := sin(TAU * 784.0 * t) * 0.32 + sin(TAU * 1568.0 * t) * 0.12 + sin(TAU * 2352.0 * t + 0.5) * 0.05
		return s * exp(-t * 4.5) * minf(t * 400.0, 1.0))
	# Chapter 8. Two pool balls: a hard click with a glassy ring.
	_streams["clack"] = _make(0.14, func(t: float) -> float:
		var click := randf_range(-1.0, 1.0) * exp(-t * 400.0) * 0.6
		var ring := sin(TAU * 2350.0 * t) * 0.35 + sin(TAU * 3720.0 * t + 1.0) * 0.18
		return click + ring * exp(-t * 55.0))
	# Bob gets stuck to the blob: a low, wobbly squish.
	_streams["squelch"] = _make(0.3, func(t: float) -> float:
		var f := 120.0 + 60.0 * sin(TAU * 18.0 * t) * exp(-t * 8.0)
		return (_tone_phase(f, t) * 0.5 + _brown() * 0.3) * exp(-t * 11.0))
	# A pebble flicked away: a short airy tick.
	_streams["toss"] = _make(0.1, func(t: float) -> float:
		return (randf_range(-1.0, 1.0) * 0.4 + sin(TAU * 1400.0 * t) * 0.3) * exp(-t * 45.0))
	# A pressure plate locks down: a heavy thud and a latch click.
	_streams["clunk"] = _make(0.35, func(t: float) -> float:
		var thud := sin(TAU * lerpf(110.0, 60.0, minf(t / 0.2, 1.0)) * t) * exp(-t * 14.0) * 0.6
		var latch := randf_range(-1.0, 1.0) * exp(-maxf(t - 0.08, 0.0) * 300.0) * 0.3 if t > 0.08 else 0.0
		return thud + latch)
	# Chapter 9: ice gives up, a crackle that hisses away.
	_streams["fizz"] = _make(0.6, func(t: float) -> float:
		var crack := randf_range(-1.0, 1.0) * (1.0 if randf() < 0.08 else 0.25) * exp(-t * 10.0)
		return crack * 0.5 + sin(TAU * lerpf(900.0, 300.0, t / 0.6) * t) * 0.08 * exp(-t * 5.0))
	# Chapters 5-7: a static zap (charge), a wire hum (loop lights up), a
	# Geiger click and a crumbling rumble.
	_streams["zap"] = _make(0.25, func(t: float) -> float:
		return randf_range(-1.0, 1.0) * exp(-t * 18.0) * 0.5 + sin(TAU * 1800.0 * t) * exp(-t * 30.0) * 0.2)
	_streams["hum"] = _make(0.7, func(t: float) -> float:
		var env := minf(t / 0.05, 1.0) * exp(-t * 3.0)
		return (sin(TAU * 100.0 * t) + 0.5 * sin(TAU * 200.0 * t) + 0.25 * sin(TAU * 300.0 * t)) * env * 0.3)
	_streams["geiger"] = _make(0.03, func(t: float) -> float:
		return randf_range(-1.0, 1.0) * exp(-t * 250.0) * 0.6)
	_streams["rumble"] = _make(0.8, func(t: float) -> float:
		return randf_range(-1.0, 1.0) * exp(-t * 4.0) * 0.4 * (0.6 + 0.4 * sin(TAU * 30.0 * t)))
	# Bounce pad: a springy "boing" that bends up and wobbles.
	_streams["boing"] = _make(0.45, func(t: float) -> float:
		var f := 180.0 + 260.0 * (1.0 - exp(-t * 14.0)) + 25.0 * sin(TAU * 11.0 * t) * exp(-t * 6.0)
		return _tone_phase(f, t) * exp(-t * 6.5) * 0.45)
	# Back / close: a softer, lower tap than "tap".
	_streams["back"] = _make(0.06, func(t: float) -> float:
		return sin(TAU * lerpf(700.0, 480.0, t / 0.06) * t) * exp(-t * 60.0) * 0.45)
	# Toggle on: two quick rising notes.
	_streams["toggle"] = _make(0.16, func(t: float) -> float:
		var f := 880.0 if t < 0.07 else 1175.0
		var u := fmod(t, 0.07)
		return sin(TAU * f * t) * exp(-u * 40.0) * 0.3)
	# Last seconds of the time limit: a woody tick.
	_streams["tick"] = _make(0.05, func(t: float) -> float:
		return (sin(TAU * 1900.0 * t) * 0.6 + randf_range(-0.4, 0.4)) * exp(-t * 110.0) * 0.4)
	# Out of juice: a sputter that runs down.
	_streams["sputter"] = _make(0.45, func(t: float) -> float:
		var gate := 1.0 if fmod(t, lerpf(0.04, 0.11, t / 0.45)) < 0.02 else 0.15
		var hum := sin(TAU * lerpf(160.0, 70.0, t / 0.45) * t) * 0.15 * exp(-t * 4.0)
		return randf_range(-1.0, 1.0) * gate * exp(-t * 5.0) * 0.35 + hum)
	# Story page turn / level start: a soft airy rise.
	_streams["rise"] = _make(0.35, func(t: float) -> float:
		var env := sin(PI * t / 0.35)
		return randf_range(-1.0, 1.0) * env * 0.12 + sin(TAU * lerpf(300.0, 600.0, t / 0.35) * t) * env * 0.1)
	# The push hiss: soft filtered noise with a low hum, a seamless 0.5 s loop.
	var hiss := _make(0.5, func(t: float) -> float:
		return _brown() * 0.5 + sin(TAU * 110.0 * t) * 0.08 + sin(TAU * 220.0 * t) * 0.04, false)
	_make_seamless(hiss, int(RATE * 0.05))
	_push_player = AudioStreamPlayer.new()
	_push_player.stream = hiss
	_push_player.volume_db = -80.0
	add_child(_push_player)
	randomize()


func play(name: String, pitch := 1.0) -> void:
	if not Settings.sound_on or not _streams.has(name):
		return
	var p := _players[_next]
	_next = (_next + 1) % VOICES
	p.stream = _streams[name]
	p.pitch_scale = pitch
	p.play()


## How hard Bob is pushing right now (0..1); the hiss follows it. Call with
## 0 when leaving a level.
func set_push(amount: float) -> void:
	var want := amount if Settings.sound_on else 0.0
	_push_level = lerpf(_push_level, want, 0.35)
	if _push_level < 0.02:
		if _push_player.playing:
			_push_player.stop()
		return
	if not _push_player.playing:
		_push_player.play()
	_push_player.volume_db = linear_to_db(_push_level * 0.55)
	_push_player.pitch_scale = 0.85 + 0.3 * _push_level


func stop_push() -> void:
	_push_level = 0.0
	if _push_player != null and _push_player.playing:
		_push_player.stop()


## A short buzz on phones that support it (Android browsers and apps;
## iOS Safari has no vibration API and ignores it).
func haptic(ms: int) -> void:
	if Settings.sound_on and (OS.has_feature("mobile") or OS.has_feature("web_android")):
		Input.vibrate_handheld(ms)


var _brown_state := 0.0


## Brown-ish noise: a random walk, softer and rounder than white noise.
func _brown() -> float:
	_brown_state = clampf(_brown_state * 0.98 + randf_range(-0.2, 0.2), -1.0, 1.0)
	return _brown_state


## A tone whose frequency changes over time needs its phase integrated;
## this keeps a running phase per sound being made.
var _phase := 0.0
var _phase_t := 0.0


func _tone_phase(f: float, t: float) -> float:
	if t < _phase_t:
		_phase = 0.0
	_phase += TAU * f * (t - _phase_t) if t > _phase_t else 0.0
	_phase_t = t
	return sin(_phase) + 0.2 * sin(2.0 * _phase)


## Crossfade the last `overlap` samples into the first ones and loop the
## rest, so a noisy loop has no click at the seam.
static func _make_seamless(s: AudioStreamWAV, overlap: int) -> void:
	var data := s.data
	var n := data.size() / 2
	for i in overlap:
		var k := float(i) / overlap
		var head := data.decode_s16(i * 2)
		var tail := data.decode_s16((n - overlap + i) * 2)
		data.encode_s16(i * 2, int(head * k + tail * (1.0 - k)))
	data.resize((n - overlap) * 2)
	s.data = data
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = n - overlap


static func _tone(f: float, t: float) -> float:
	# A soft, slightly hollow tone: a sine with a little third harmonic.
	return sin(TAU * f * t) + 0.25 * sin(TAU * 3.0 * f * t)


func _make(seconds: float, wave: Callable, fade_out := true) -> AudioStreamWAV:
	var n := int(seconds * RATE)
	_phase = 0.0
	_phase_t = 0.0
	var data := PackedByteArray()
	data.resize(n * 2)
	seed(1234)  # deterministic noise
	for i in n:
		var t := float(i) / RATE
		var fade := minf(1.0, float(n - i) / (RATE * 0.01)) if fade_out else 1.0
		var v := clampf(float(wave.call(t)) * fade, -1.0, 1.0)
		data.encode_s16(i * 2, int(v * 32767.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = data
	return s
