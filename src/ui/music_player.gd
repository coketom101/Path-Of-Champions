extends Node
# Plays the music tracks that main.gd asks for, with a crossfade between them.
# main.update_music() works out what should play (main.music_request) and calls request(key, track).
# A key names a moment ("menu", "map:<adventure>", "battle:<n>", "victory:<n>"): asking again with the same key
# does nothing, so screens can ask on every redraw. When the new track is the one already playing (two menu
# screens) it simply keeps playing.
# Stingers (tracks with "loop": false) play once; a request that may wait (wait = true, the screens after a battle)
# starts when the stinger ends, while a new battle cuts it short.
# Audio only runs in the running game (not headless, inside the scene tree); the state below is kept either way,
# so tests can check what would play.
const FADE = 1.5          # seconds of crossfade between tracks
const BASE_DB = -6.0      # music sits under the sound effects

var library = null        # MusicLibrary
var volume = 40           # 0-100, settings "music_volume" (0 when muted)
var enabled = false
var current_key = ""
var current_track = ""
var one_shot_busy = false # a stinger is playing and waiting requests are held back
var pending = {}          # {key, track}: the request waiting for the stinger to end
var played = []           # track ids started, newest last (tests read it)
var _players = []
var _active = 0

func _ready():
	enabled = DisplayServer.get_name() != "headless"
	for i in range(2):
		var p = AudioStreamPlayer.new()
		p.volume_db = -80.0
		add_child(p)
		p.finished.connect(_on_player_finished.bind(i))
		_players.append(p)

static func _db(v):
	return -80.0 if v <= 0 else linear_to_db(float(v) / 100.0)

func _target_db(track_id):
	var adj = 0.0
	if library != null:
		adj = float(library.track(track_id).get("volume_db", 0.0))
	return _db(volume) + BASE_DB + adj

func set_volume(v):
	var was = volume
	volume = clamp(int(v), 0, 100)
	if not _can_play():
		if was > 0 and volume == 0:
			for p in _players:
				p.stop()
		return
	if was == 0 and current_track != "":
		_play(current_track, 0.5)
	elif current_track != "":
		_players[_active].volume_db = _target_db(current_track)

func _can_play():
	return enabled and volume > 0 and not _players.is_empty() and is_inside_tree()

# Returns true when the request changed what plays (or will play once the stinger ends).
func request(key, track_id, wait = false):
	if key == current_key or (not pending.is_empty() and pending["key"] == key):
		return false
	if one_shot_busy and wait:
		pending = {"key": key, "track": track_id}
		return true
	_start(key, track_id)
	return true

func _start(key, track_id):
	current_key = key
	pending = {}
	var one_shot = track_id != "" and library != null and not library.loops(track_id)
	if track_id == current_track and track_id != "" and not one_shot and not one_shot_busy:
		return
	current_track = track_id
	one_shot_busy = one_shot
	if track_id != "":
		played.append(track_id)
		if played.size() > 50:
			played.pop_front()
	if _can_play():
		_play(track_id, FADE if not one_shot else 0.6)

# Crossfade: the old player fades out and stops, the other one fades the new track in.
func _play(track_id, fade):
	var old = _players[_active]
	_active = 1 - _active
	var p = _players[_active]
	var s = library.stream(track_id) if library != null and track_id != "" else null
	if old.playing:
		var t_out = create_tween()
		t_out.tween_property(old, "volume_db", -80.0, fade)
		t_out.tween_callback(old.stop)
	if s == null:
		p.stop()
		return
	p.stop()
	p.stream = s
	p.volume_db = -40.0
	p.play()
	var t_in = create_tween()
	t_in.tween_property(p, "volume_db", _target_db(track_id), fade).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func _on_player_finished(i):
	if i == _active:
		stinger_done()

# The stinger has ended: start whatever was waiting for it (tests call this directly).
func stinger_done():
	if not one_shot_busy:
		return
	one_shot_busy = false
	if not pending.is_empty():
		var next = pending
		_start(next["key"], next["track"])
