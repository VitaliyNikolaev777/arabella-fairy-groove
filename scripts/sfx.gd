extends Node
## Music, atmosphere and effects by name, the Phaser game's names. "hoe" plays one of hoe-a, hoe-b, hoe-c. (Game/src/core/audio.ts)

var volume := {"music": 0.7, "sfx": 0.9}
## For tests: what has been asked for.
var heard := {"music": "", "amb": "", "sfx": {}}

var _files: Dictionary = {}
var _variants: Dictionary = {}
var _streams: Dictionary = {}
var _last: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _base := ""
var _mood := ""
var _mood_idle := 0.0
var _duck := 0.0
var _tune: Channel
var _air: Channel

## One looping layer that cross-fades when asked for something else.
class Channel:
	var owner: Node
	var kind: String
	var level: float
	var ducks: bool
	var want := ""
	var slow := false
	var voices: Array = []   # { id, p, gain, to }

	func _init(o: Node, k: String, l: float, d: bool) -> void:
		owner = o
		kind = k
		level = l
		ducks = d

	func set_to(id: String) -> void:
		if id == want:
			return
		# The Empress's stages are recordings of one piece: they are blended over a few seconds, not swapped.
		slow = id.contains("empress") and want.contains("empress")
		want = id
		for v in voices:
			v["to"] = 0.0
		var st: AudioStream = owner._stream(id) if id != "" else null
		if st == null:
			return
		var p := AudioStreamPlayer.new()
		p.stream = st
		p.volume_db = -80.0
		owner.add_child(p)
		p.play()
		voices.append({"id": id, "p": p, "gain": 0.0, "to": 1.0})

	func tick(dt: float, duck: float) -> void:
		var mix: float = owner.volume[kind] * level * ((1.0 - duck * 0.75) if ducks else 1.0)
		for v in voices:
			v["gain"] = move_toward(v["gain"], v["to"], dt / ((2.4 if slow else 0.8) if v["to"] > v["gain"] else (3.0 if slow else 0.6)))
			v["p"].volume_db = linear_to_db(maxf(0.0001, v["gain"] * mix))
			if v["gain"] <= 0.0 and v["to"] <= 0.0:
				v["p"].queue_free()
		voices = voices.filter(func(v: Dictionary) -> bool: return v["gain"] > 0.0 or v["to"] > 0.0)

func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var m: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/manifest.json"))
	if m is Dictionary:
		_files = m.get("audio", {})
	for id: String in _files:
		if id.length() > 2 and id[id.length() - 2] == "-" and "abcde".contains(id[id.length() - 1]) and str(_files[id]["file"]).contains("sfx/"):
			var base := id.substr(0, id.length() - 2)
			if not _variants.has(base):
				_variants[base] = []
			_variants[base].append(id)

func _ready() -> void:
	volume = Prefs.get_pref("audio", volume)
	for i in 16:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	_tune = Channel.new(self, "music", 0.8, true)
	_air = Channel.new(self, "sfx", 0.55, false)

func set_volume(kind: String, v: float) -> void:
	volume[kind] = clampf(snappedf(v, 0.1), 0.0, 1.0)
	Prefs.set_pref("audio", volume)

func _stream(id: String) -> AudioStream:
	if _streams.has(id):
		return _streams[id]
	var st: AudioStream = null
	if _files.has(id):
		var p := "res://assets/" + str(_files[id]["file"])
		if ResourceLoader.exists(p):
			st = load(p)
			if st is AudioStreamOggVorbis:
				st.loop = bool(_files[id].get("loop", false))
	_streams[id] = st
	return st

## A short effect. Names with -a/-b/-c takes pick one at random. `rate` changes its pitch; `gap` is the shortest pause between two, in ms.
func play(id: String, vol := 1.0, rate := 1.0, gap := 45) -> void:
	var now := Time.get_ticks_msec()
	if now - int(_last.get(id, -100000)) < gap:
		return
	_last[id] = now
	heard.sfx[id] = int(heard.sfx.get(id, 0)) + 1
	var st := _stream(_variants[id].pick_random() if _variants.has(id) else id)
	if st == null:
		return
	for p in _pool:
		if not p.playing:
			p.stream = st
			p.volume_db = linear_to_db(maxf(0.0001, volume.sfx * vol))
			p.pitch_scale = rate * (randf_range(0.965, 1.035) if _variants.has(id) else 1.0)
			p.play()
			return

## A few bars over the top of everything; the music steps back while it plays.
func jingle(id: String) -> void:
	var st := _stream(id)
	if st == null:
		return
	heard.sfx[id] = int(heard.sfx.get(id, 0)) + 1
	_duck = st.get_length() + 0.4
	for p in _pool:
		if not p.playing:
			p.stream = st
			p.volume_db = linear_to_db(maxf(0.0001, volume.music * 0.9))
			p.pitch_scale = 1.0
			p.play()
			return

## The piece that belongs to where Arabella is. A story mood can sit on top of it for a while.
func music(id: String) -> void:
	_base = id

## Story music: plays until the conversation has been over for a moment.
func mood(id: String) -> void:
	_mood = id
	_mood_idle = 0.0

func ambience(id: String) -> void:
	heard.amb = id
	_air.set_to(id)

func _process(dt: float) -> void:
	_duck = maxf(0.0, _duck - dt)
	if _mood != "":
		if G.locked == 0:
			_mood_idle += dt
			if _mood_idle > 1.2:
				_mood = ""
		else:
			_mood_idle = 0.0
	var want := _mood if _mood != "" else _base
	heard.music = want
	_tune.set_to(want)
	_tune.tick(dt, minf(1.0, _duck / 0.4))
	_air.tick(dt, 0.0)
