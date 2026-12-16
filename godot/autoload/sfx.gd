extends Node
## Sound effects and haptics. Every sound is synthesised at startup (a few
## KB of samples, no audio files in the download) so the web build stays
## small. Browsers only start audio after the first tap; until then play()
## is silently ignored by the engine.

const RATE := 22050
const VOICES := 6

var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0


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
	randomize()


func play(name: String, pitch := 1.0) -> void:
	if not Settings.sound_on or not _streams.has(name):
		return
	var p := _players[_next]
	_next = (_next + 1) % VOICES
	p.stream = _streams[name]
	p.pitch_scale = pitch
	p.play()


## A short buzz on phones that support it (Android browsers and apps;
## iOS Safari has no vibration API and ignores it).
func haptic(ms: int) -> void:
	if Settings.sound_on and (OS.has_feature("mobile") or OS.has_feature("web_android")):
		Input.vibrate_handheld(ms)


static func _tone(f: float, t: float) -> float:
	# A soft, slightly hollow tone: a sine with a little third harmonic.
	return sin(TAU * f * t) + 0.25 * sin(TAU * 3.0 * f * t)


func _make(seconds: float, wave: Callable) -> AudioStreamWAV:
	var n := int(seconds * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	seed(1234)  # deterministic noise
	for i in n:
		var t := float(i) / RATE
		var fade := minf(1.0, float(n - i) / (RATE * 0.01))
		var v := clampf(float(wave.call(t)) * fade, -1.0, 1.0)
		data.encode_s16(i * 2, int(v * 32767.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = data
	return s
