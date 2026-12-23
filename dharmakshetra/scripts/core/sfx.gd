class_name Sfx
extends Node
## Sound effects and music by name from assets/audio, spoken lines from assets/voice/<language>.
## Missing files are ignored silently. play("vo_cast_karna") speaks a line: narrator lines queue, hero lines never talk over another.

const DIR := "res://assets/audio/"
const VOICES := 12
const MIN_GAP_MS := 50
const FADE := 0.8
const MUSIC_DB := -10.0
const SILENT_DB := -60.0
const VOICE_DIR := "res://assets/voice/"
const LANGS: Array[String] = ["hi", "en", ""]  # Hindi, English, no voices
const AMBIENCE_DB := -16.0
const TITLE_LOOP := 15.3                       # the quiet opening is heard once, then the full section repeats
const DUCK_DB := -8.0                          # everything but the voice steps back while someone speaks
const CAST_GAP_MS := 3500                      # pause between two battle cries
const CAST_REPEAT_MS := 14000                  # the same hero waits this long
## Frequent battle sounds sit lower and vary more in pitch.
const REPEATED: Array[String] = ["swing", "hit_blade", "hit_mace", "arrow", "astra", "fire", "stun", "heal", "shield", "coin", "defeat"]

var muted: bool = false:
	set(v):
		muted = v
		if v:
			for p in _voices: p.stop()
			hush()
		for p in _decks: p.stream_paused = v
		if _amb: _amb.stream_paused = v
var language: String = "hi":
	set(v):
		language = v if LANGS.has(v) else "hi"
		hush()

var _voices: Array[AudioStreamPlayer] = []
var _next := 0
var _decks: Array[AudioStreamPlayer] = []      # two music players, crossfaded
var _deck := 0
var _current := ""
var _tween: Tween
var _amb: AudioStreamPlayer
var _amb_name := ""
var _speaker: AudioStreamPlayer
var _queue: Array[String] = []
var _wait := 0.0                               # silence left before the next queued line
var _cry_at := -CAST_GAP_MS
var _duck := 0.0
var _streams: Dictionary = {}                  # name -> AudioStream or null
var _last: Dictionary = {}                     # name -> msec


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		_voices.append(p)
		add_child(p)
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.volume_db = SILENT_DB
		_decks.append(p)
		add_child(p)
	_amb = AudioStreamPlayer.new()
	_amb.volume_db = AMBIENCE_DB
	add_child(_amb)
	_speaker = AudioStreamPlayer.new()
	add_child(_speaker)
	if AudioServer.get_bus_index("Backdrop") < 0:   # music and ambience share a bus so that they can be ducked together
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, "Backdrop")
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Backdrop"), 0.0)
	for p: AudioStreamPlayer in [_decks[0], _decks[1], _amb]: p.bus = &"Backdrop"


func _process(dt: float) -> void:
	var real := dt / maxf(Engine.time_scale, 0.001)
	if not _queue.is_empty() and not _speaker.playing:
		_wait -= real
		if _wait <= 0.0: _speak(_queue.pop_front())
	var to := DUCK_DB if _speaker.playing else 0.0
	if _duck != to:
		_duck = move_toward(_duck, to, real * 30.0)
		var bus := AudioServer.get_bus_index("Backdrop")
		if bus >= 0: AudioServer.set_bus_volume_db(bus, _duck)


func play(name: String) -> void:
	if muted or not is_inside_tree(): return
	if name.begins_with("vo_"):
		_line(name.trim_prefix("vo_"))
		return
	var now := Time.get_ticks_msec()
	if now - int(_last.get(name, -1000)) < MIN_GAP_MS: return
	var s := _stream(name)
	if s == null: return
	_last[name] = now
	var p := _voices[_next]
	for i in VOICES:                           # first idle voice, else the oldest one
		var q := _voices[(_next + i) % VOICES]
		if not q.playing:
			p = q
			_next = (_next + i) % VOICES
			break
	_next = (_next + 1) % VOICES
	p.stream = s
	var rep := REPEATED.has(name)
	p.volume_db = -6.0 if rep else 0.0
	p.pitch_scale = randf_range(0.92, 1.08) if rep else 1.0
	p.play()


## Stops the current line and forgets the waiting ones.
func hush() -> void:
	_queue.clear()
	if _speaker: _speaker.stop()


## Adds narration after a pause. Lines keep their order.
func narrate(names: Array[String], delay := 0.0) -> void:
	if muted or language == "": return
	hush()
	_queue.assign(names)
	_wait = delay


func is_speaking() -> bool: return _speaker.playing or not _queue.is_empty()


func _line(id: String) -> void:
	if language == "": return
	if id.begins_with("cast_"):
		var now := Time.get_ticks_msec()
		if is_speaking() or now - _cry_at < CAST_GAP_MS or now - int(_last.get(id, -CAST_REPEAT_MS)) < CAST_REPEAT_MS: return
		_cry_at = now
		_last[id] = now
	elif id.begins_with("pick_") and not _queue.is_empty(): return   # narration goes first
	_speak(id)


func _speak(id: String) -> void:
	var path := VOICE_DIR + language + "/" + id + ".ogg"
	if muted or not ResourceLoader.exists(path): return
	_speaker.stream = load(path)
	_speaker.play()
	_wait = 0.25


## Quiet looping surroundings ("amb_act1"). "" stops them.
func ambience(name: String) -> void:
	if name == _amb_name or not is_inside_tree(): return
	_amb_name = name
	var s := _stream(name) if name != "" else null
	_amb.stop()
	if s == null: return
	_set_loop(s)
	_amb.stream = s
	_amb.play()
	_amb.stream_paused = muted


## Crossfades to a track ("music_title", "music_prep", "music_battle", "music_boss"). "" fades out.
func music(name: String) -> void:
	if name == _current or not is_inside_tree(): return
	var s := _stream(name) if name != "" else null
	if name != "" and s == null: return        # track not there: keep what is playing
	_current = name
	var old := _decks[_deck]
	if _tween: _tween.kill()
	_tween = create_tween().set_parallel()
	_tween.tween_property(old, "volume_db", SILENT_DB, FADE)
	if s:
		_deck = 1 - _deck
		var p := _decks[_deck]
		_set_loop(s)
		if name == "music_title" and s is AudioStreamOggVorbis: s.loop_offset = TITLE_LOOP
		p.stream = s
		p.volume_db = SILENT_DB
		p.play()
		p.stream_paused = muted
		_tween.tween_property(p, "volume_db", MUSIC_DB, FADE).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_tween.chain().tween_callback(old.stop)


func _stream(name: String) -> AudioStream:
	if not _streams.has(name):
		var found: AudioStream = null
		for ext: String in [".ogg", ".wav"]:
			if ResourceLoader.exists(DIR + name + ext):
				found = load(DIR + name + ext) as AudioStream
				if found: break
		_streams[name] = found
	return _streams[name]


static func _set_loop(s: AudioStream) -> void:
	if s is AudioStreamOggVorbis: s.loop = true
	elif s is AudioStreamWAV:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = int(s.get_length() * s.mix_rate)
