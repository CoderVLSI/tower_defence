class_name Sfx
extends Node
## Sound effects and music by name from assets/audio. Missing files are ignored silently.

const DIR := "res://assets/audio/"
const VOICES := 12
const MIN_GAP_MS := 50
const FADE := 0.8
const MUSIC_DB := -10.0
const SILENT_DB := -60.0
## Frequent battle sounds sit lower and vary more in pitch.
const REPEATED: Array[String] = ["swing", "hit_blade", "hit_mace", "arrow", "astra", "fire", "stun", "heal", "shield", "coin", "defeat"]

var muted: bool = false:
	set(v):
		muted = v
		if v:
			for p in _voices: p.stop()
		for p in _decks: p.stream_paused = v

var _voices: Array[AudioStreamPlayer] = []
var _next := 0
var _decks: Array[AudioStreamPlayer] = []      # two music players, crossfaded
var _deck := 0
var _current := ""
var _tween: Tween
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


func play(name: String) -> void:
	if muted or not is_inside_tree(): return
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


## Crossfades to a track ("music_prep", "music_battle", "music_boss"). "" fades out.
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
