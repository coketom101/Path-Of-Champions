extends Node
# Sound effects. Most come from free CC0 sound packs (assets/sfx, chosen and levelled by tools/sfx/build_sfx.py;
# assets/sfx/sfx.json maps each game sound to its files and holds the credits); a sound with several files plays
# them in turn. Any sound without files uses a clip made in code from simple waves and noise, built once and cached. The real music is in src/ui/music_player.gd; the ambient pad
# here (a slow four-chord loop of soft detuned tones, rendered a little each frame) only plays when no music
# tracks are loaded (pad_enabled).
# Volumes are 0-100 from the profile settings "sfx_volume" and "music_volume".

const RATE = 22050
const NAMES = ["click", "draw", "play", "summon", "spell", "attack", "hit", "nexus", "death", "level_up", "victory", "defeat"]
# Sounds that exist as files only; without files they borrow a generated clip.
const FALLBACK = {"spell_burst": "spell", "spell_fast": "spell", "spell_slow": "spell", "block": "hit", "reward": "level_up",
	"heal": "level_up", "buy": "click", "map_move": "click"}
const SFX_DIR = "res://assets/sfx"
# A minor - F - C - G, as frequencies of the three notes in each chord (an octave below middle C and up).
const CHORDS = [[110.0, 130.81, 164.81], [87.31, 110.0, 130.81], [130.81, 164.81, 196.0], [98.0, 123.47, 146.83]]
const CHORD_SECONDS = 4.0

var sfx_volume = 70
var music_volume = 40
var pad_enabled = false     # main.gd turns the generated pad on only when there are no music tracks
var enabled = false         # set in _ready: only in the running game (not headless, not outside the scene tree)
var played = []             # names of effects asked for, newest last (tests read it)
var _cache = {}
var _files = null           # name -> [file names] from sfx.json (loaded on first use)
var _streams = {}           # file name -> AudioStream
var _turn = {}              # name -> how many times it played (picks the next file)
var _players = []
var _next_player = 0
var _music = null

func _ready():
	enabled = DisplayServer.get_name() != "headless"
	for i in range(6):
		var p = AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)

func set_volumes(sfx, music):
	sfx_volume = clamp(int(sfx), 0, 100)
	music_volume = clamp(int(music), 0, 100)
	if _music != null:
		_music.volume_db = _db(music_volume) - 6.0
		if music_volume == 0 or not pad_enabled:
			_music.stop()
	if music_volume > 0 and pad_enabled:
		start_music()

static func _db(v):
	return -80.0 if v <= 0 else linear_to_db(float(v) / 100.0)

func play(name):
	played.append(name)
	if played.size() > 50:
		played.pop_front()
	if not enabled or sfx_volume <= 0 or _players.is_empty():
		return
	var s = stream_for(name)
	if s == null:
		return
	var p = _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	p.stream = s
	p.volume_db = _db(sfx_volume)
	p.play()

# The game's sound effect names (generated ones plus the file-only ones).
static func all_names() -> Array:
	return NAMES + FALLBACK.keys()

# The sound for a spell of a speed: burst (and focus) sounds quick, slow sounds big.
static func spell_sound(speed) -> String:
	match str(speed):
		"burst", "focus":
			return "spell_burst"
		"fast":
			return "spell_fast"
		"slow":
			return "spell_slow"
	return "spell"

# sfx.json: {"sounds": {name: [files]}, "credits": [...]}; {} when it is missing.
static func manifest() -> Dictionary:
	var path = SFX_DIR + "/sfx.json"
	if not FileAccess.file_exists(path):
		return {}
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if typeof(data) == TYPE_DICTIONARY else {}

func files_for(name) -> Array:
	if _files == null:
		_files = manifest().get("sounds", {})
	return _files.get(name, [])

# The stream to play for a sound: its files in turn, else the generated clip (or a borrowed one); null if unknown.
func stream_for(name) -> Variant:
	var files = files_for(name)
	if not files.is_empty():
		var n = int(_turn.get(name, 0))
		_turn[name] = n + 1
		var f = files[n % files.size()]
		if not _streams.has(f):
			var path = "%s/%s" % [SFX_DIR, f]
			_streams[f] = load(path) if ResourceLoader.exists(path) else null
		if _streams[f] != null:
			return _streams[f]
	var gen = name if NAMES.has(name) else FALLBACK.get(name, "")
	if gen == "":
		return null
	if not _cache.has(gen):
		_cache[gen] = make(gen)
	return _cache[gen]

const MUSIC_RATE = 16000
const MUSIC_CHUNK = 1000     # samples rendered per frame while the loop is being made (about 6 ms)
var _music_data = PackedFloat32Array()
var _music_done = 0

func start_music():
	if not enabled or music_volume <= 0 or not pad_enabled:
		return
	if _music == null:
		_music = AudioStreamPlayer.new()
		add_child(_music)
		_music_data.resize(int(CHORD_SECONDS * CHORDS.size() * MUSIC_RATE))
	_music.volume_db = _db(music_volume) - 6.0
	if _music.stream != null and not _music.playing:
		_music.play()

func _process(_delta):
	if not enabled:
		return
	# Effects are built one per frame at start, so the first time each plays there is no stall.
	for name in NAMES:
		if not _cache.has(name) and files_for(name).is_empty():
			_cache[name] = make(name)
			return
	if _music == null or _music.stream != null or music_volume <= 0:
		return
	var n = _music_data.size()
	var stop = min(n, _music_done + MUSIC_CHUNK)
	for i in range(_music_done, stop):
		_music_data[i] = music_sample(float(i) / MUSIC_RATE)
	_music_done = stop
	if _music_done >= n:
		var bytes = PackedByteArray()
		bytes.resize(n * 2)
		for i in range(n):
			bytes.encode_s16(i * 2, int(clamp(_music_data[i], -1.0, 1.0) * 32000.0))
		var wav = AudioStreamWAV.new()
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		wav.mix_rate = MUSIC_RATE
		wav.data = bytes
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = n
		_music.stream = wav
		_music_data = PackedFloat32Array()
		_music.play()

# One sample of the pad at time t (seconds): each chord fades in and out over its four seconds and
# overlaps the next a little, so the loop never clicks.
static func music_sample(t):
	var total = CHORD_SECONDS * CHORDS.size()
	t = fmod(t, total)
	var out = 0.0
	for k in range(CHORDS.size()):
		var start = k * CHORD_SECONDS
		var local = fmod(t - start + total, total)
		if local > CHORD_SECONDS + 1.0:
			continue
		var env = clamp(local / 1.2, 0.0, 1.0) * clamp((CHORD_SECONDS + 1.0 - local) / 1.5, 0.0, 1.0)
		if env <= 0.0:
			continue
		# Phase runs from the chord's own start, so it stays smooth where the loop wraps around.
		for f in CHORDS[k]:
			out += env * (sin(TAU * f * local) + 0.35 * sin(TAU * f * 2.003 * local) + 0.5 * sin(TAU * f * 0.997 * local))
	return out * 0.06

# ---------- effect recipes ----------
# Each effect is a short mono 16-bit clip. Noise comes from a fixed-seed generator, so clips sound the same every time.
static func make(name) -> AudioStreamWAV:
	var data = samples(name)
	var bytes = PackedByteArray()
	bytes.resize(data.size() * 2)
	for i in range(data.size()):
		bytes.encode_s16(i * 2, int(clamp(data[i], -1.0, 1.0) * 32000.0))
	var wav = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = bytes
	return wav

static func samples(name) -> PackedFloat32Array:
	var rng = RandomNumberGenerator.new()
	rng.seed = hash(name)
	var out = PackedFloat32Array()
	match name:
		"click":
			out = _tone(0.04, func(t): return sin(TAU * 1900.0 * t) * exp(-t * 120.0) * 0.5)
		"draw":
			out = _tone(0.09, func(t): return rng.randf_range(-1, 1) * exp(-t * 45.0) * 0.35 * (1.0 - exp(-t * 400.0)))
		"play":
			out = _tone(0.16, func(t): return (rng.randf_range(-1, 1) * 0.25 + sin(TAU * (300.0 + 900.0 * t) * t) * 0.4) * exp(-t * 18.0))
		"summon":
			out = _bell([659.25, 987.77], 0.09, 0.45)
		"spell":
			out = _bell([783.99, 1046.5, 1318.5], 0.06, 0.5, 6.0)
		"attack":
			out = _tone(0.28, func(t): return (rng.randf_range(-1, 1) * 0.35 * exp(-t * 9.0) + sin(TAU * (160.0 - 220.0 * t) * t) * 0.5 * exp(-t * 14.0)))
		"hit":
			out = _tone(0.22, func(t): return sin(TAU * (95.0 - 120.0 * t) * t) * exp(-t * 16.0) * 0.8 + rng.randf_range(-1, 1) * exp(-t * 70.0) * 0.4)
		"nexus":
			out = _tone(0.5, func(t): return sin(TAU * (70.0 - 50.0 * t) * t) * exp(-t * 7.0) * 0.9 + rng.randf_range(-1, 1) * exp(-t * 20.0) * 0.3)
		"death":
			out = _tone(0.35, func(t): return sin(TAU * (440.0 - 500.0 * t) * t) * exp(-t * 8.0) * 0.4)
		"level_up":
			out = _bell([523.25, 659.25, 783.99, 1046.5], 0.08, 0.7)
		"victory":
			out = _bell([523.25, 659.25, 783.99, 1046.5, 1318.5], 0.12, 1.3, 3.0)
		"defeat":
			out = _bell([392.0, 311.13, 261.63, 196.0], 0.18, 1.3, 2.5)
	return out

static func _tone(seconds, f) -> PackedFloat32Array:
	var n = int(seconds * RATE)
	var out = PackedFloat32Array()
	out.resize(n)
	for i in range(n):
		out[i] = f.call(float(i) / RATE)
	return out

# Notes struck one after another, each a bell-like tone (a few inharmonic partials with a quick decay).
static func _bell(notes, gap, seconds, decay = 4.0) -> PackedFloat32Array:
	var n = int(seconds * RATE)
	var out = PackedFloat32Array()
	out.resize(n)
	for k in range(notes.size()):
		var start = int(k * gap * RATE)
		var f = notes[k]
		for i in range(start, n):
			var t = float(i - start) / RATE
			var env = exp(-t * decay) * min(1.0, t * 300.0)
			out[i] += env * (sin(TAU * f * t) * 0.32 + sin(TAU * f * 2.76 * t) * 0.08 + sin(TAU * f * 5.4 * t) * 0.03)
	return out
