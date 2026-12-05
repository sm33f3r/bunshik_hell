extends "res://tests/map1_base.gd"
## Task A2-core, real Map 1 scene and the real AudioManager / Settings autoloads, driven with real
## input: when the background music starts, what leaves it alone, and the Audio page's switches.
## Settings and saves go to temp files, never the player's own; buses and music are restored.

const AudioManagerScript := preload("res://systems/audio_manager.gd")
const SettingsScript := preload("res://systems/settings.gd")
const GameStateScript := preload("res://systems/game_state.gd")
const DebugStartScript := preload("res://systems/debug_start.gd")
const PauseMenuScript := preload("res://ui/pause_menu.gd")
const DirectorScript := preload("res://prologue/prologue_director.gd")

const TEMP_DIR: String = "user://test_music"
const TEMP_SETTINGS: String = "user://test_music/settings.json"
const TEMP_SAVE: String = "user://test_music/slot.json"

var _buses: AudioBusLayout
var _settings_before: Dictionary = {}
var _settings_path_before: String = ""
var _save_path_before: String = ""
var _extra: Array[Node] = []


func after_each() -> void:
	music().stop_music()
	if _settings_path_before != "":
		var settings: SettingsScript = real_settings()
		settings.settings_path = _settings_path_before
		settings.heal_default = _settings_before["heal_default"]
		settings.set_music_volume(_settings_before["music_volume"])
		settings.set_music_enabled(_settings_before["music_enabled"])
		_settings_path_before = ""
	if _buses != null:
		AudioServer.set_bus_layout(_buses)
		_buses = null
	if _save_path_before != "":
		tree.root.get_node("SaveSystem").set("save_path", _save_path_before)
		_save_path_before = ""
	for node: Node in _extra:
		if is_instance_valid(node):
			node.free()
	_extra.clear()
	for file: String in ["settings.json", "slot.json", "slot.json.tmp", "slot.json.bak"]:
		DirAccess.remove_absolute(TEMP_DIR + "/" + file)
	DirAccess.remove_absolute(TEMP_DIR)
	await super()
	music().stop_music()


# --- Helpers -----------------------------------------------------------------------------------------

func music() -> AudioManagerScript:
	return tree.root.get_node("AudioManager") as AudioManagerScript


func real_settings() -> SettingsScript:
	return tree.root.get_node("Settings") as SettingsScript


func music_player(manager: AudioManagerScript) -> AudioStreamPlayer:
	for node: Node in manager.get_children():
		var out: AudioStreamPlayer = node as AudioStreamPlayer
		if out != null and out.bus == &"Music":
			return out
	return null


func position() -> float:
	return music_player(music()).get_playback_position()


func music_bus() -> int:
	return AudioServer.get_bus_index("Music")


## The audio mixes in real time, so this waits on the clock, not on a number of frames.
func listen(msec: int = 400) -> void:
	var until_msec: int = Time.get_ticks_msec() + msec
	while Time.get_ticks_msec() < until_msec:
		await tree.process_frame


## The playlist is on and moved on from `from`: it was neither stopped nor started again.
func check_goes_on(from: float, why: String) -> float:
	await listen()
	check(music().is_music_playing(), why + ": playing")
	check(music().current_stream() == flow.layout.music, why + ": the playlist")
	check(music().fade_state != AudioManagerScript.Fade.OUT, why + ": not fading out")
	var now: float = position()
	check(now > from, "%s: the position keeps rising (%.2f -> %.2f)" % [why, from, now])
	return now


func faded_in() -> void:
	check(await until(func() -> bool: return music().fade_state == AudioManagerScript.Fade.NONE, 600), "the fade ends")


func press(action: String) -> void:
	Input.action_press(action)
	await tree.process_frame
	await tree.process_frame
	Input.action_release(action)
	for i: int in 4:
		await tree.process_frame


func menu() -> PauseMenuScript:
	return map.get_node("PauseMenu") as PauseMenuScript


## From the game to the pause menu's Audio page, and the cursor on `row`.
func open_audio_page(row: int) -> void:
	await press("pause")
	check_eq(menu().screen, PauseMenuScript.Screen.MAIN, "the pause menu")
	for i: int in PauseMenuScript.ITEM_SETTINGS:
		await press("ui_down")
	await press("ui_accept")
	for i: int in PauseMenuScript.SETTING_AUDIO:
		await press("ui_down")
	await press("ui_accept")
	check_eq(menu().screen, PauseMenuScript.Screen.AUDIO, "the audio page")
	for i: int in row:
		await press("ui_down")
	check_eq(menu().selected, row, "on the row")


func close_menu() -> void:
	for i: int in 3:
		await press("ui_cancel")
	check(not menu().is_open() and not tree.paused, "back in the game")


func restart_from_the_pause_menu() -> void:
	await press("pause")
	await press("ui_down")
	check_eq(menu().selected, PauseMenuScript.ITEM_RESTART, "on Restart")
	await press("ui_accept")


## Points the real Settings at a temp file with music on at full volume, and remembers what it was.
func use_temp_settings() -> void:
	var settings: SettingsScript = real_settings()
	_buses = AudioServer.generate_bus_layout()
	_settings_before = settings.to_dict()
	_settings_path_before = settings.settings_path
	settings.settings_path = TEMP_SETTINGS
	settings.set_music_volume(1.0)
	settings.set_music_enabled(true)
	AudioServer.set_bus_mute(music_bus(), false)
	AudioServer.set_bus_volume_db(music_bus(), 0.0)


## Map 1 on a fresh game, in the prologue.
func open_prologue() -> void:
	gs = tree.root.get_node("GameState")
	gs.call("reset")
	gs.set("prologue_intro_seen", true)
	await open_map()


func open_map() -> void:
	room = (load(MAP_SCENE) as PackedScene).instantiate() as Node3D
	tree.root.add_child(room)
	map = room
	player = room.get_node("Player") as CharacterBody3D
	await frames(3)
	flow = map.get("flow")


# --- Starting ------------------------------------------------------------------------------------------

func test_the_prologue_is_silent_and_finishing_it_starts_the_music_for_good() -> void:
	music().stop_music()
	await open_prologue()
	await frames(240)
	check_eq((map.get("director") as DirectorScript).state != DirectorScript.State.COMPLETE, true, "in the prologue")
	check(not music().is_music_playing() and music().current_stream() == null, "no music in the prologue")
	await key_event(KEY_8)
	await frames(4)
	check_eq(flow.phase, MapFlowScript.Phase.PROMPT, "the tutorial prompt")
	check(tree.paused, "which pauses the game")
	check(music().is_music_playing() and music().current_stream() == flow.layout.music, "the music is on")
	check_eq(music().fade_state, AudioManagerScript.Fade.IN, "fading in")
	check_eq(music().fade_duration, 2.0, "over 2 s")
	await faded_in()
	check_eq(music().music_gain, 1.0, "at normal volume with the prompt still open")
	var at: float = await check_goes_on(0.0, "under the prompt")
	await tap("ui_accept")
	await frames(10)
	check(flow.enabled_sections.has("tutorial"), "in the tutorial")
	at = await check_goes_on(at, "the tutorial")
	put_on("dining_1", 3.0)
	check(await until(func() -> bool: return flow.tutorial_done and flow.phase == MapFlowScript.Phase.IDLE, 300),
		"through the tutorial's end")
	check_eq(music().fade_state, AudioManagerScript.Fade.NONE, "no new fade-in")
	await check_goes_on(at, "into the dining room")


func test_skipping_the_tutorial_starts_it_and_crossing_sections_never_restarts_it() -> void:
	await open_prompt()
	music().stop_music() # so that only the skip can have started it
	Input.action_press("ui_cancel")
	await frames(2)
	Input.action_release("ui_cancel")
	check(await until(func() -> bool: return flow.phase == MapFlowScript.Phase.IDLE and on_top_of("dining_1"), 240),
		"skipped into the dining room")
	check(flow.enabled_sections.has("dining_room_start"), "dining_room_start is on")
	check(music().is_music_playing() and music().current_stream() == flow.layout.music, "the skip started it")
	await faded_in()
	clear_enemies()
	hazards_off(["chopsticks.gd", "giant_foot.gd", "gum_patch.gd"])
	var at: float = await check_goes_on(0.0, "dining room start")
	for id: String in ["r_t1", "r_t5", "dining_3"]:
		await put_on(id, 1.0)
		await frames(10)
		at = await check_goes_on(at, "on " + id)
	flow.enter_door("kitchen_door") # the fade between sections (its own tests press W at it)
	check(await until(func() -> bool: return flow.phase == MapFlowScript.Phase.IDLE, 240), "through the door")
	check_eq(music().fade_state, AudioManagerScript.Fade.NONE, "no new fade-in")
	await check_goes_on(at, "through the kitchen door")


func test_loading_a_save_with_key_0_starts_it() -> void:
	var saves: Node = tree.root.get_node("SaveSystem")
	_save_path_before = saves.get("save_path")
	saves.set("save_path", TEMP_SAVE)
	var past: GameStateScript = GameStateScript.new()
	past.prologue_intro_seen = true
	past.prologue_complete = true
	past.current_map = "map01"
	check(saves.call("save_game", past), "the save was written")
	past.free()
	await open_prologue()
	check(not music().is_music_playing(), "silent before the load")
	var old: Node3D = room
	await key_event(KEY_0)
	check(await until(func() -> bool: return tree.current_scene != null, 60), "the save's map was loaded")
	old.queue_free()
	room = tree.current_scene as Node3D
	map = room
	player = room.get_node("Player") as CharacterBody3D
	await frames(10)
	flow = map.get("flow")
	check(music().is_music_playing() and music().current_stream() == flow.layout.music, "the loaded game has music")
	await faded_in()
	await check_goes_on(0.0, "continued game")


## The command line cannot be given from inside a test, so this applies the --start-at state the way
## the map does and then loads the map on it.
func test_start_at_the_dining_room_starts_it() -> void:
	await open_prologue()
	DebugStartScript.apply(gs, flow, "map01_dining_start")
	room.queue_free()
	await tree.process_frame
	music().stop_music()
	await open_map()
	check_eq(gs.checkpoint_id, "map01_dining_start", "starting where asked")
	check(music().is_music_playing() and music().current_stream() == flow.layout.music, "with music")
	check_eq(music().fade_duration, 2.0, "fading in over 2 s")
	await faded_in()
	await check_goes_on(0.0, "--start-at")


# --- What leaves it alone -------------------------------------------------------------------------------

func test_death_and_respawn_do_nothing_to_it() -> void:
	await open_dining()
	await faded_in()
	var at: float = await check_goes_on(0.0, "before")
	gs.call("take_damage", 14)
	check(await until(func() -> bool: return state() == "dead", 30), "he died")
	at = await check_goes_on(at, "dead")
	check(await until(func() -> bool: return state() != "dead", 600), "and came back")
	await frames(10)
	check_eq(music().fade_state, AudioManagerScript.Fade.NONE, "no fade")
	check_eq(music().music_gain, 1.0, "at normal volume")
	await check_goes_on(at, "respawned")


func test_the_pause_menu_and_the_inventory_keep_it_playing_at_normal_volume() -> void:
	await open_dining()
	await faded_in()
	var volume: float = AudioServer.get_bus_volume_db(music_bus())
	var at: float = await check_goes_on(0.0, "before")
	await press("pause")
	check(menu().is_open() and tree.paused, "paused")
	at = await check_goes_on(at, "pause menu")
	check_eq(music().music_gain, 1.0, "full")
	check_eq(AudioServer.get_bus_volume_db(music_bus()), volume, "the bus is as it was")
	await press("pause")
	check(not menu().is_open(), "closed")
	await frames(10)
	await tap("inventory")
	await frames(6)
	check(tree.paused, "the inventory is open")
	at = await check_goes_on(at, "inventory")
	check_eq(music().music_gain, 1.0, "full")


func test_restart_after_the_prologue_is_a_respawn_and_keeps_it_playing() -> void:
	await open_dining()
	await faded_in()
	var at: float = await check_goes_on(0.0, "before")
	await restart_from_the_pause_menu()
	await frames(20)
	check_eq(music().fade_state, AudioManagerScript.Fade.NONE, "no fade")
	await check_goes_on(at, "after Restart")


## Restart goes back to the prologue only while he is in it, where there is normally no music: it is
## put on by hand here, as left over from before.
func test_restart_back_to_the_prologue_fades_it_out_and_the_tutorial_starts_it_again() -> void:
	music().stop_music()
	await open_prologue()
	await frames(30)
	music().play_music(flow.layout.music)
	await listen()
	await restart_from_the_pause_menu()
	check_eq(music().fade_state, AudioManagerScript.Fade.OUT, "fading out")
	check_eq(music().fade_duration, 1.0, "over 1 s")
	check(await until(func() -> bool: return not music().is_music_playing(), 600), "and then silent")
	await frames(60)
	check(not music().is_music_playing(), "it stays silent in the prologue")
	for mandu: Node3D in (map.call("live_mandu") as Array):
		mandu.call("debug_defeat")
	await key_event(KEY_8)
	await frames(6)
	check(music().is_music_playing() and music().current_stream() == flow.layout.music, "on again at the tutorial")
	check_eq(music().fade_state, AudioManagerScript.Fade.IN, "fading in")
	await faded_in()
	await check_goes_on(0.0, "tutorial")


func test_a_map_that_opens_in_the_prologue_fades_out_music_still_playing() -> void:
	var layout: Resource = load(MapFlowScript.LAYOUT_PATH)
	music().play_music(layout.get("music"))
	await open_prologue()
	check(music().fade_state == AudioManagerScript.Fade.OUT or not music().is_music_playing(), "fading out")
	check(await until(func() -> bool: return not music().is_music_playing(), 600), "silent")


# --- The Audio page -------------------------------------------------------------------------------------

func test_music_off_and_on_on_the_audio_page_while_it_plays() -> void:
	use_temp_settings()
	await open_dining()
	await faded_in()
	var at: float = await check_goes_on(0.0, "before")
	await open_audio_page(PauseMenuScript.AUDIO_MUSIC_ENABLED)
	await press("ui_accept")
	check(not real_settings().music_enabled, "OFF")
	check(AudioServer.is_bus_mute(music_bus()), "the Music bus is muted")
	at = await check_goes_on(at, "muted: the playlist keeps going")
	await press("ui_accept")
	check(real_settings().music_enabled, "ON")
	check(not AudioServer.is_bus_mute(music_bus()), "unmuted")
	at = await check_goes_on(at, "audible again from where it is")
	await close_menu()
	await check_goes_on(at, "in the game")


func test_music_volume_zero_is_silent_and_keeps_its_place() -> void:
	use_temp_settings()
	await open_dining()
	await faded_in()
	var at: float = await check_goes_on(0.0, "before")
	await open_audio_page(PauseMenuScript.AUDIO_MUSIC_VOLUME)
	for i: int in 10:
		await press("ui_left")
	check_eq(real_settings().music_volume, 0.0, "0%")
	check(AudioServer.get_bus_volume_db(music_bus()) <= -80.0, "silent")
	at = await check_goes_on(at, "at 0%")
	await press("ui_right")
	check(AudioServer.get_bus_volume_db(music_bus()) > -30.0, "audible again")
	await check_goes_on(at, "back up")


func test_off_set_before_the_music_starts_stays_off_and_survives_a_relaunch() -> void:
	use_temp_settings()
	music().stop_music()
	await open_prologue()
	await frames(30)
	await open_audio_page(PauseMenuScript.AUDIO_MUSIC_ENABLED)
	await press("ui_accept")
	check(AudioServer.is_bus_mute(music_bus()), "muted before any music")
	await close_menu()
	for mandu: Node3D in (map.call("live_mandu") as Array):
		mandu.call("debug_defeat")
	await key_event(KEY_8)
	await frames(6)
	check(music().is_music_playing(), "the playlist runs")
	check(AudioServer.is_bus_mute(music_bus()), "silently")
	# A relaunch: buses as the project ships them, then a fresh Settings and AudioManager.
	AudioServer.set_bus_mute(music_bus(), false)
	var settings: SettingsScript = SettingsScript.new()
	settings.settings_path = TEMP_SETTINGS
	_extra.append(settings)
	tree.root.add_child(settings) # _ready() reads the file and applies it
	var manager: AudioManagerScript = AudioManagerScript.new()
	_extra.append(manager)
	tree.root.add_child(manager)
	check(not settings.music_enabled, "OFF was saved")
	check(AudioServer.is_bus_mute(music_bus()), "starts muted")
	manager.ensure_music(flow.layout.music, 0.0)
	await listen()
	check(manager.is_music_playing() and AudioServer.is_bus_mute(music_bus()), "music starts muted")
	var at: float = music_player(manager).get_playback_position()
	settings.set_music_enabled(true)
	settings.apply_to_system()
	await listen()
	check(not AudioServer.is_bus_mute(music_bus()), "ON again")
	check(music_player(manager).get_playback_position() > at, "from where it is")
	manager.stop_music()
