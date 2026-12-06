extends Node
## Autoload "AudioManager": one music player on the Music bus, a small pool of one-shot players on
## the SFX bus, and one voice player on the Dialogue bus. Runs while the tree is paused (process_mode
## ALWAYS; only the voice pauses with the game, like her subtitle). Music and voices are handed in as
## streams; sound effects can also be asked for by id (play_sfx_id), from the catalog in data/audio/.
## Bus volume and mute belong to Settings, not to this node: fades only change the music player's own
## volume.

## A catalog sound started: its id and the player it is on.
signal sfx_played(id: String, player: AudioStreamPlayer)

enum Fade { NONE, IN, OUT }

const MUSIC_BUS: StringName = &"Music"
const SFX_BUS: StringName = &"SFX"
const DIALOGUE_BUS: StringName = &"Dialogue"
const SfxCatalogScript := preload("res://systems/sfx_catalog.gd")
const SfxDefScript := preload("res://systems/sfx_def.gd")
const CATALOG_PATH: String = "res://data/audio/sfx_catalog.tres"
## How many sound effects can play at once. One more takes over the oldest.
const SFX_POOL_SIZE: int = 8
const SILENT_DB: float = -80.0

## The running fade, readable by tests and tools.
var fade_state: Fade = Fade.NONE
var fade_elapsed: float = 0.0
var fade_duration: float = 0.0
## The music player's own level, linear: 0.0 (silent) to 1.0 (full).
var music_gain: float = 1.0
## The sounds play_sfx_id knows. Left null, it is loaded from CATALOG_PATH on first use.
var catalog: SfxCatalogScript
## Picks variations and pitch.
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _fade_from: float = 1.0
var _music: AudioStreamPlayer
var _sfx: Array[AudioStreamPlayer] = []
## Pool indices, oldest start first.
var _sfx_order: Array[int] = []
var _voice: AudioStreamPlayer
## Pool index -> the catalog id on that player ("" = a plain play_sfx).
var _slot_ids: Array[String] = []
## Id -> when it last started (ms), and which of its streams that was.
var _last_start_ms: Dictionary[String, int] = {}
var _last_stream: Dictionary[String, AudioStream] = {}
## Ids already reported as silent (once per run each).
var _reported: Dictionary[String, bool] = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_music = AudioStreamPlayer.new()
	_music.bus = MUSIC_BUS
	_music.finished.connect(_on_music_finished)
	add_child(_music)
	for i: int in SFX_POOL_SIZE:
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.bus = SFX_BUS
		add_child(player)
		_sfx.append(player)
		_sfx_order.append(i)
		_slot_ids.append("")
	_voice = AudioStreamPlayer.new()
	_voice.bus = DIALOGUE_BUS
	_voice.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_voice)
	rng.randomize()


## Starts `stream` from the beginning, replacing whatever music was playing. A null stream does nothing.
func play_music(stream: AudioStream, fade_in_s: float = 0.0) -> void:
	if stream == null or _music == null:
		return
	_music.stop()
	_music.stream = stream
	if fade_in_s > 0.0:
		_set_gain(0.0)
		_start_fade(Fade.IN, fade_in_s)
	else:
		_end_fade()
		_set_gain(1.0)
	_music.play()


## Plays `stream` unless it is already playing, so asking again never restarts or skips it. Music that
## is fading out counts as stopped: it starts over.
func ensure_music(stream: AudioStream, fade_in_s: float = 0.0) -> void:
	if current_stream() == stream and is_music_playing() and fade_state != Fade.OUT:
		return
	play_music(stream, fade_in_s)


## Stops the music, now or after fading from its current level. Does nothing if none is playing.
func stop_music(fade_out_s: float = 0.0) -> void:
	if current_stream() == null:
		return
	if fade_out_s > 0.0:
		_start_fade(Fade.OUT, fade_out_s)
	else:
		_stop_now()


## True while music is audible, including during a fade-out.
func is_music_playing() -> bool:
	return _music != null and _music.playing


## The music stream being played, or null.
func current_stream() -> AudioStream:
	return _music.stream if _music != null else null


## Moves the running fade on by `delta` seconds. _process() calls it; tests may call it directly.
func advance_fade(delta: float) -> void:
	if fade_state == Fade.NONE:
		return
	fade_elapsed = minf(fade_elapsed + delta, fade_duration)
	var target: float = 1.0 if fade_state == Fade.IN else 0.0
	_set_gain(lerpf(_fade_from, target, fade_elapsed / fade_duration))
	if fade_elapsed >= fade_duration:
		if fade_state == Fade.OUT:
			_stop_now()
		else:
			_end_fade()


## Plays a one-shot and returns the player used, or null for a null stream.
func play_sfx(stream: AudioStream, volume_db: float = 0.0) -> AudioStreamPlayer:
	if stream == null or _sfx.is_empty():
		return null
	var slot: int = _sfx_order[0] # the oldest: taken over if none is free
	for i: int in _sfx_order:
		if not _sfx[i].playing:
			slot = i
			break
	_sfx_order.erase(slot)
	_sfx_order.append(slot)
	var player: AudioStreamPlayer = _sfx[slot]
	_slot_ids[slot] = ""
	player.stop()
	player.stream = stream
	player.bus = SFX_BUS
	player.pitch_scale = 1.0
	player.volume_db = volume_db
	player.play()
	return player


# --- Sounds by id ------------------------------------------------------------------------------------

## Plays the catalog sound `id`: a random one of its streams (never the same twice in a row when it has
## two or more), pitched at random within its pitch_variation, flat (not positional). Returns the player,
## or null when nothing started: an unknown id or one without streams (said once per id per run), or the
## def's max_instances / min_interval_s.
func play_sfx_id(id: String) -> AudioStreamPlayer:
	var def: SfxDefScript = sfx_catalog().find(id) if sfx_catalog() != null else null
	var streams: Array[AudioStream] = []
	if def != null:
		streams = def.usable_streams()
	if streams.is_empty():
		_report_silent(id, def == null)
		return null
	var now: int = Time.get_ticks_msec()
	if _last_start_ms.has(id) and now - _last_start_ms[id] < int(def.min_interval_s * 1000.0):
		return null
	if def.max_instances > 0 and instances_of(id) >= def.max_instances:
		return null
	var stream: AudioStream = _pick_stream(streams, _last_stream.get(id))
	var player: AudioStreamPlayer = play_sfx(stream, def.volume_db)
	if player == null:
		return null
	player.bus = DIALOGUE_BUS if StringName(def.bus) == DIALOGUE_BUS else SFX_BUS
	var spread: float = clampf(def.pitch_variation, 0.0, 0.9)
	player.pitch_scale = 1.0 + rng.randf_range(-spread, spread)
	_slot_ids[_sfx.find(player)] = id
	_last_start_ms[id] = now
	_last_stream[id] = stream
	sfx_played.emit(id, player)
	return player


## The catalog in use (loaded on first need).
func sfx_catalog() -> SfxCatalogScript:
	if catalog == null and ResourceLoader.exists(CATALOG_PATH):
		catalog = load(CATALOG_PATH) as SfxCatalogScript
	return catalog


## How many players are playing this id now.
func instances_of(id: String) -> int:
	var count: int = 0
	for i: int in _sfx.size():
		if _slot_ids[i] == id and _sfx[i].playing:
			count += 1
	return count


## Stops every one-shot and the voice, and forgets the intervals and last picks (tests).
func stop_all_sfx() -> void:
	for i: int in _sfx.size():
		_sfx[i].stop()
		_sfx[i].stream = null
		_slot_ids[i] = ""
	_last_start_ms.clear()
	_last_stream.clear()
	stop_voice()


func _pick_stream(streams: Array[AudioStream], last: AudioStream) -> AudioStream:
	var choices: Array[AudioStream] = []
	for stream: AudioStream in streams:
		if stream != last:
			choices.append(stream)
	if choices.is_empty():
		choices = streams
	return choices[rng.randi_range(0, choices.size() - 1)]


## print(), not a warning: a sound that has no file yet is normal.
func _report_silent(id: String, unknown: bool) -> void:
	if _reported.has(id):
		return
	_reported[id] = true
	print("SFX: %s '%s' (silent)" % ["unknown id" if unknown else "no sound file yet for", id])


# --- Voice -------------------------------------------------------------------------------------------

## A new spoken line: the one before stops; a null stream is a silent line.
func play_voice(stream: AudioStream) -> void:
	if _voice == null:
		return
	_voice.stop()
	_voice.stream = stream
	if stream != null:
		_voice.play()


func stop_voice() -> void:
	play_voice(null)


func voice_player() -> AudioStreamPlayer:
	return _voice


func _process(delta: float) -> void:
	advance_fade(delta)


func _start_fade(state: Fade, duration: float) -> void:
	fade_state = state
	fade_duration = duration
	fade_elapsed = 0.0
	_fade_from = music_gain


func _end_fade() -> void:
	fade_state = Fade.NONE
	fade_elapsed = 0.0
	fade_duration = 0.0


func _set_gain(gain: float) -> void:
	music_gain = clampf(gain, 0.0, 1.0)
	_music.volume_db = SILENT_DB if music_gain <= 0.0 else linear_to_db(music_gain)


func _stop_now() -> void:
	_end_fade()
	_music.stop()
	_music.stream = null
	_set_gain(1.0)


func _on_music_finished() -> void:
	_stop_now()
