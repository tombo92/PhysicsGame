extends TestCase
## Music and sound: every chapter has a small, looping track that stays out
## of the web download, the toggles combine as promised, every effect the
## game asks for exists.

## Per-track budget. Tracks are fetched lazily, but they still cost data
## on a phone, so keep each loop short and compressed.
const MAX_TRACK_BYTES := 200 * 1024


func test_every_chapter_has_a_small_track() -> void:
	for ch in ChapterCatalog.load_default().chapters:
		var path := Music.DIR + str(ch.id) + ".ogg"
		check(FileAccess.file_exists(path), "%s has music at %s" % [ch.id, path])
		var size := FileAccess.get_file_as_bytes(path).size()
		check(size > 0 and size <= MAX_TRACK_BYTES, "%s: %d bytes (budget %d)" % [path, size, MAX_TRACK_BYTES])


func test_tracks_decode_from_raw_bytes() -> void:
	# The web build decodes fetched bytes exactly like this.
	var bytes := FileAccess.get_file_as_bytes(Music.DIR + "ch1_line.ogg")
	var stream := AudioStreamOggVorbis.load_from_buffer(bytes)
	check(stream != null, "ogg bytes decode")
	if stream != null:
		check(stream.get_length() > 10.0 and stream.get_length() < 60.0, "a loop of %.1f s" % stream.get_length())


func test_music_stays_out_of_the_godot_project() -> void:
	# .gdignore: never imported, never packed into bob.pck.
	check(FileAccess.file_exists(Music.DIR + ".gdignore"), "godot/music/.gdignore exists")
	check(not FileAccess.file_exists(Music.DIR + "ch1_line.ogg.import"), "tracks are not imported")


func test_music_needs_both_switches() -> void:
	var sound := Settings.sound_on
	var music := Settings.music_on
	Settings.sound_on = true
	Settings.music_on = true
	check(Music.enabled(), "both on")
	Settings.music_on = false
	check(not Music.enabled(), "music off")
	Settings.music_on = true
	Settings.sound_on = false
	check(not Music.enabled(), "sound off silences music too")
	Settings.sound_on = sound
	Settings.music_on = music


func test_track_file_names_match_the_export_script() -> void:
	check(Music.file_name("ch1_line") == "music_ch1_line.ogg", "web file name")
	var script := FileAccess.get_file_as_string("res://tools/export_web.sh")
	check("music_" in script and "/music/" in script, "export_web.sh copies the tracks next to the page")


func test_every_sound_exists() -> void:
	for name in ["tap", "back", "toggle", "blip", "bonk", "boing", "win", "fail", "whoosh", "sparkle",
			"tick", "sputter", "rise"]:
		check(Sfx._streams.has(name), "sound '%s'" % name)


func test_push_hiss_loops_without_a_click() -> void:
	var hiss: AudioStreamWAV = Sfx._push_player.stream
	check(hiss.loop_mode == AudioStreamWAV.LOOP_FORWARD, "hiss loops")
	var n := hiss.data.size() / 2
	var first := hiss.data.decode_s16(0)
	var last := hiss.data.decode_s16((n - 1) * 2)
	check(absi(first - last) < 6000, "seam jump %d" % absi(first - last))


func test_no_javascript_eval() -> void:
	# The live page's CSP has no 'unsafe-eval': JavaScriptBridge.eval throws
	# there (it broke music loading once). Use get_interface() instead.
	for dir in ["res://autoload/", "res://scenes/", "res://game/", "res://sim/"]:
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".gd"):
				check("JavaScriptBridge.eval" not in FileAccess.get_file_as_string(dir + f), "%s%s uses no eval" % [dir, f])


func test_failed_fetch_is_retried_then_given_up() -> void:
	Music._tries.erase("nope")
	Music._failed.erase("nope")
	for i in Music.MAX_TRIES - 1:
		Music._retry_later("nope")
		check(not Music._failed.has("nope"), "still retrying after %d failures" % (i + 1))
	Music._retry_later("nope")
	check(Music._failed.has("nope"), "gives up after %d tries" % Music.MAX_TRIES)
	Music._tries.erase("nope")
	Music._failed.erase("nope")
