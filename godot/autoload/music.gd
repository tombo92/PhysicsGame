extends Node
## Background music: one looping track per chapter, crossfaded.
##
## Keeping the first load small matters more than music, so the tracks are
## not part of the Godot project at all: godot/music/ has a .gdignore, so
## they are never imported or packed. On the web they are fetched from
## next to the page (web/music_<id>.ogg) only once the player has tapped
## something: browsers keep audio locked until then anyway, and someone
## who leaves on the first screen never downloads a note. The editor reads
## the same files from disk. Native exports have no music yet (they would
## need the files bundled, e.g. via the preset's include filter).
##
## Music only plays while both Settings.sound_on (the main sound toggle,
## which also covers vibration) and Settings.music_on are set; with either
## off nothing is downloaded.

const DIR := "res://music/"
const VOLUME_DB := -13.0
const SILENT_DB := -60.0
const FADE := 1.2

## Track wanted now ("" = silence) and what is loaded so far.
var wanted := ""
var _streams := {}  # id -> AudioStream
var _loading := {}  # id -> HTTPRequest
var _failed := {}  # id -> true; gave up after MAX_TRIES
var _tries := {}  # id -> failed attempts so far
## A fetch can fail for passing reasons (a busy server answers 429, a
## phone switches networks), so try a few times with growing pauses.
const MAX_TRIES := 4
const RETRY_SECONDS := [2.0, 6.0, 15.0]
var _players: Array[AudioStreamPlayer] = []
var _active := 0
var _playing_id := ""
var _unlocked := false
var _duck_tween: Tween
var _visibility_cb: JavaScriptObject


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.volume_db = SILENT_DB
		add_child(p)
		_players.append(p)
	Settings.changed.connect(_refresh)
	# Native builds have no autoplay lock.
	_unlocked = not OS.has_feature("web")
	if OS.has_feature("web"):
		# Web Audio keeps playing in a background tab; pause with the page.
		_visibility_cb = JavaScriptBridge.create_callback(_on_visibility)
		JavaScriptBridge.get_interface("document").addEventListener("visibilitychange", _visibility_cb)
		_ios_play_through_silent_switch()


func _input(event: InputEvent) -> void:
	if _unlocked:
		return
	if (event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventKey) and event.is_pressed():
		_unlocked = true
		_refresh()


## Ask for a chapter's track. Safe to call every time a screen opens: the
## same track keeps playing, a new one crossfades in once it is loaded.
func play(track_id: String) -> void:
	wanted = track_id
	_refresh()


func stop() -> void:
	play("")


func enabled() -> bool:
	return Settings.sound_on and Settings.music_on


## Dip the music under a jingle (win, evolve) and bring it back.
func duck(seconds: float) -> void:
	if _playing_id == "":
		return
	if _duck_tween != null:
		_duck_tween.kill()
	var p := _players[_active]
	_duck_tween = create_tween()
	_duck_tween.tween_property(p, "volume_db", VOLUME_DB - 12.0, 0.15)
	_duck_tween.tween_interval(seconds)
	_duck_tween.tween_property(p, "volume_db", VOLUME_DB, 0.8)


func is_loaded(track_id: String) -> bool:
	return _streams.has(track_id)


func _refresh() -> void:
	var target := wanted if enabled() else ""
	if target == _playing_id:
		return
	if target == "":
		_fade_to(null, "")
		return
	if _streams.has(target):
		_fade_to(_streams[target], target)
	elif _unlocked:
		_load(target)


func _fade_to(stream: AudioStream, id: String) -> void:
	if _duck_tween != null:
		_duck_tween.kill()
	var old := _players[_active]
	if old.playing:
		var out := create_tween()
		out.tween_property(old, "volume_db", SILENT_DB, FADE)
		out.tween_callback(old.stop)
	_playing_id = id
	if stream == null:
		return
	_active = 1 - _active
	var p := _players[_active]
	p.stream = stream
	p.volume_db = SILENT_DB
	p.play()
	create_tween().tween_property(p, "volume_db", VOLUME_DB, FADE).set_ease(Tween.EASE_OUT)


func _load(id: String) -> void:
	if _loading.has(id) or _failed.has(id):
		return
	if DisplayServer.get_name() == "headless":
		return  # tests and exports: no audio device, nothing to load
	if not OS.has_feature("web"):
		var path := DIR + id + ".ogg"
		if FileAccess.file_exists(path):
			_loaded(id, AudioStreamOggVorbis.load_from_file(path))
		else:
			_failed[id] = true
		return
	var req := HTTPRequest.new()
	add_child(req)
	_loading[id] = req
	req.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, body: PackedByteArray):
		_loading.erase(id)
		req.queue_free()
		if result != HTTPRequest.RESULT_SUCCESS or code != 200:
			push_warning("Music: could not fetch %s (%d/%d)" % [id, result, code])
			_retry_later(id)
			return
		_loaded(id, AudioStreamOggVorbis.load_from_buffer(body)))
	var err := req.request(web_url(id))
	if err != OK:
		_loading.erase(id)
		req.queue_free()
		_retry_later(id)


func _retry_later(id: String) -> void:
	var n: int = _tries.get(id, 0) + 1
	_tries[id] = n
	if n >= MAX_TRIES:
		_failed[id] = true
		return
	get_tree().create_timer(RETRY_SECONDS[n - 1]).timeout.connect(func():
		if wanted == id:
			_refresh())


## iPhones mute Web Audio while the ring/silent switch is on silent, so
## the game seemed to have no sound at all. Safari 16.4+ lets a page say
## it plays media like a video does, which the switch does not mute. The
## in-game speaker and note buttons still turn everything off.
func _ios_play_through_silent_switch() -> void:
	var nav := JavaScriptBridge.get_interface("navigator")
	if nav == null:
		return
	var session = nav.audioSession
	if session != null:
		session.type = "playback"


## The track's URL, relative to the page's base (the homeserver serves
## the export's files from there). Read through get_interface, not the
## bridge's eval: that needs 'unsafe-eval', which the homeserver's
## CSP rightly does not grant.
static func web_url(id: String) -> String:
	var base := str(JavaScriptBridge.get_interface("document").baseURI)
	return base.get_base_dir() + "/" + file_name(id)


## Name of a track next to the web export, e.g. music_ch1_line.ogg.
static func file_name(id: String) -> String:
	return "music_%s.ogg" % id


func _loaded(id: String, stream: AudioStream) -> void:
	if stream == null:
		_failed[id] = true
		return
	if stream is AudioStreamOggVorbis:
		stream.loop = true
	_streams[id] = stream
	_refresh()


func _on_visibility(_args: Array) -> void:
	var hidden := bool(JavaScriptBridge.get_interface("document").hidden)
	for p in _players:
		p.stream_paused = hidden
