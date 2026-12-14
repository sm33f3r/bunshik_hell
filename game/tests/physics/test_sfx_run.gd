extends "res://tests/map1_base.gd"
## Task A3 on the real Map 1 scene and the real AudioManager, driven with real input: what he does is
## heard by its id (test streams are put into a catalog of the test's own), and her lines are voiced.
## Saves and settings go to temp files; the catalog, the buses and the lines are put back.

const AudioManagerScript := preload("res://systems/audio_manager.gd")
const SfxCatalogScript := preload("res://systems/sfx_catalog.gd")
const SfxDefScript := preload("res://systems/sfx_def.gd")
const SettingsScript := preload("res://systems/settings.gd")
const DirectorScript := preload("res://prologue/prologue_director.gd")
const PrologueDataScript := preload("res://prologue/prologue_data.gd")
const PauseMenuScript := preload("res://ui/pause_menu.gd")
const WallDoorScript := preload("res://maps/layout/wall_door.gd")

const TEMP_DIR: String = "user://test_sfx_run"
const TEMP_SAVE: String = "user://test_sfx_run/slot.json"
const TEMP_SETTINGS: String = "user://test_sfx_run/settings.json"
const JJIGI_ID: String = "map01_dining_mid"

var played: Array[String] = []
var _buses: AudioBusLayout
var _save_path_before: String = ""
var _settings_path_before: String = ""
## The prologue data, held while a test has put a voice on one of its lines (so the map gets this copy).
var _voiced: PrologueDataScript


func after_each() -> void:
	var manager: AudioManagerScript = audio()
	if manager.sfx_played.is_connected(_on_played):
		manager.sfx_played.disconnect(_on_played)
	manager.stop_all_sfx()
	manager.stop_music()
	manager.catalog = null
	played.clear()
	if _voiced != null:
		_voiced.lines.set("opening_voice", null)
		_voiced = null
	if _settings_path_before != "":
		var settings: SettingsScript = tree.root.get_node("Settings") as SettingsScript
		settings.settings_path = _settings_path_before
		_settings_path_before = ""
	if _buses != null:
		AudioServer.set_bus_layout(_buses)
		_buses = null
	if _save_path_before != "":
		tree.root.get_node("SaveSystem").set("save_path", _save_path_before)
		_save_path_before = ""
	for file: String in ["slot.json", "slot.json.tmp", "slot.json.bak", "settings.json"]:
		DirAccess.remove_absolute(TEMP_DIR + "/" + file)
	DirAccess.remove_absolute(TEMP_DIR)
	await super()
	manager.stop_all_sfx()
	manager.stop_music()


# --- Helpers -----------------------------------------------------------------------------------------

func audio() -> AudioManagerScript:
	return tree.root.get_node("AudioManager") as AudioManagerScript


func _stream() -> AudioStreamWAV:
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	var data: PackedByteArray = PackedByteArray()
	data.resize(16000)
	wav.format = AudioStreamWAV.FORMAT_8_BITS
	wav.mix_rate = 8000
	wav.data = data
	return wav


## Every id of the real catalog with a test stream and no limits, on the real AudioManager.
func listen_in() -> void:
	var real: SfxCatalogScript = load(AudioManagerScript.CATALOG_PATH) as SfxCatalogScript
	var mine: SfxCatalogScript = real.duplicate() as SfxCatalogScript
	var defs: Array[SfxDefScript] = []
	for def: SfxDefScript in real.sounds:
		var copy: SfxDefScript = def.duplicate() as SfxDefScript
		copy.streams = [_stream()] as Array[AudioStream]
		copy.max_instances = 0
		copy.min_interval_s = 0.0
		defs.append(copy)
	mine.sounds = defs
	audio().stop_all_sfx()
	audio().catalog = mine
	played.clear()
	audio().sfx_played.connect(_on_played)


func _on_played(id: String, _player: AudioStreamPlayer) -> void:
	played.append(id)


func heard(id: String, max_frames: int = 90) -> bool:
	return await until(func() -> bool: return played.has(id), max_frames)


func check_heard(id: String, max_frames: int = 90) -> void:
	check(await heard(id, max_frames), "heard %s (got %s): %s" % [id, str(played), describe()])


## A menu press: both a physics and a drawn frame see it, and the menu's guard has run out after it.
func press(action: String) -> void:
	Input.action_press(action)
	await frames(2)
	await tree.process_frame
	Input.action_release(action)
	await frames(4)
	for i: int in 4:
		await tree.process_frame


## The dining room, quiet, standing on the open floor, with the listener on.
func open_quiet_floor() -> void:
	await open_dining()
	clear_enemies()
	hazards_off(["chopsticks.gd", "giant_foot.gd", "gum_patch.gd"])
	teleport(plat("chair_kf_t2_9").right + 12.0, plat("kitchen_floor").top + 0.5)
	await until(func() -> bool: return player.get("grounded"), 90)
	await frames(20)
	for skill: String in ["roll", "slam", "sauce_flick"]:
		gs.call("unlock_skill", skill)
	listen_in()


## Map 1 in the prologue (cutscene seen), no live 만두, with the listener on from the first frame.
func open_prologue_listening() -> void:
	gs = tree.root.get_node("GameState")
	gs.call("reset")
	gs.set("prologue_intro_seen", true)
	listen_in()
	room = (load(MAP_SCENE) as PackedScene).instantiate() as Node3D
	tree.root.add_child(room)
	map = room
	player = room.get_node("Player") as CharacterBody3D
	await frames(3)
	flow = map.get("flow")
	for mandu: Node3D in (map.call("live_mandu") as Array):
		mandu.call("debug_defeat")
	map.get("_mandu_respawn").set("count", 0)


func director() -> DirectorScript:
	return map.get("director") as DirectorScript


# --- The router --------------------------------------------------------------------------------------

func test_map_1_and_the_test_room_each_have_one_router() -> void:
	await open_dining()
	check(map.get_node_or_null("SfxRouter") != null, "Map 1")
	room.queue_free()
	await tree.process_frame
	await open_room()
	check(room.get_node_or_null("SfxRouter") != null, "the test room")


# --- What he does, by real input ------------------------------------------------------------------------

func test_jump_land_and_a_hard_landing() -> void:
	await open_quiet_floor()
	Input.action_press("jump")
	await check_heard("jump", 10)
	Input.action_release("jump")
	await check_heard("land", 180)
	check_eq(played.count("jump"), 1, "once")
	played.clear()
	teleport(player.global_position.x, player.global_position.y + 8.0) # a long way down
	await check_heard("land_hard", 180)
	check(not played.has("land"), "one or the other: " + str(played))


func test_roll_slam_stomp_and_flick() -> void:
	await open_quiet_floor()
	Input.action_press("move_right")
	await frames(10)
	await tap("roll")
	await check_heard("roll", 20)
	Input.action_release("move_right")
	await frames(60)
	for move: Array in [["roll", "slam"], ["look_down", "stomp"]]:
		played.clear()
		Input.action_press("jump")
		await frames(20)
		Input.action_release("jump")
		await tap(move[0])
		await check_heard(move[1], 120)
		await frames(60)
		check_eq(played.count(move[1]), 1, "%s once: %s" % [move[1], str(played)])
		check(not played.has("land") and not played.has("land_hard"), "not also a landing: " + str(played))
	played.clear()
	await tap("sauce_attack")
	await check_heard("flick", 20)
	gs.call("spend_sauce", gs.sauce)
	await frames(60)
	await tap("sauce_attack")
	await check_heard("flick_empty", 20)


func test_sauce_on_a_noodle_is_heard_as_absorbed() -> void:
	await open_quiet_floor()
	var at: Vector3 = Vector3(player.global_position.x + 2.5, plat("kitchen_floor").top, 0.0)
	var wheel: Node3D = flow.builder.spawn_extra(load("res://enemies/danmuji.tscn") as PackedScene,
		"dining_room_start", at, "sfx_test")
	check(wheel != null, "a 단무지 spawned (the router hooks what appears later too)")
	if wheel == null:
		return
	wheel.set_physics_process(false)
	Input.action_press("move_right")
	await frames(3)
	Input.action_release("move_right")
	await frames(20)
	played.clear()
	await tap("sauce_attack")
	await check_heard("flick", 20)
	await check_heard("absorb", 90)


func test_hurt_by_a_fall_of_hearts_and_heal_by_the_heal_button() -> void:
	await open_quiet_floor()
	gs.call("try_equip_container", "starter_container")
	gs.call("try_pickup_item", "ggul")
	played.clear()
	gs.call("take_damage", 6) # the damage itself; the prologue test below is hurt by a real stab
	await check_heard("hurt", 5)
	await frames(10)
	await tap("heal")
	await check_heard("heal", 20)
	check(not played.has("respawn") and not played.has("death"), str(played))


func test_walking_into_a_pickup() -> void:
	await open_quiet_floor()
	for pair: Array in [["res://items/container_pickup.tscn", "pickup_item"], ["res://items/natrium_pickup.tscn", "pickup_sodium"]]:
		var at: Vector3 = Vector3(player.global_position.x + 2.0, plat("kitchen_floor").top + 0.35, 0.0)
		var item: Node3D = (load(pair[0]) as PackedScene).instantiate() as Node3D
		item.position = at
		map.add_child(item)
		played.clear()
		Input.action_press("move_right")
		await check_heard(pair[1], 120)
		Input.action_release("move_right")
		await frames(30)
		check_eq(played.count(pair[1]), 1, "once")


func test_using_the_jjigi_with_up() -> void:
	var saves: Node = tree.root.get_node("SaveSystem")
	_save_path_before = saves.get("save_path")
	saves.set("save_path", TEMP_SAVE)
	await open_dining()
	clear_enemies()
	hazards_off(["chopsticks.gd", "giant_foot.gd", "gum_patch.gd"])
	gs.call("take_damage", 5)
	await put_on_lid(flow.builder.jjigi_nodes["map01_dining_mid"])
	await frames(8)
	listen_in()
	await tap("look_up")
	await check_heard("jjigi_use", 20)
	check(played.has("heal"), "and the heal it gives: " + str(played))


func test_pressing_w_at_the_kitchen_door() -> void:
	await open_quiet_floor()
	var door: WallDoorScript = flow.builder.door_nodes.get("kitchen_door")
	teleport(door.global_position.x, plat("kitchen_floor").top + 0.5)
	await until(func() -> bool: return player.get("grounded") and door.near, 120)
	await frames(10)
	played.clear()
	await tap("look_up")
	await check_heard("door", 30)
	await check_heard("checkpoint", 180)


# --- Menus, under the pause ------------------------------------------------------------------------------

func test_the_pause_menu_and_the_inventory_are_heard_while_the_tree_is_paused() -> void:
	await open_quiet_floor()
	gs.call("try_equip_container", "starter_container") # an inventory with slots to move over
	await press("pause")
	check(tree.paused, "paused")
	check_eq(played, ["pause_open"] as Array[String], "opening")
	played.clear()
	await press("ui_down")
	check_eq(played, ["ui_move"] as Array[String], "moving")
	var heard_player: AudioStreamPlayer = null
	for node: Node in audio().get_children():
		var out: AudioStreamPlayer = node as AudioStreamPlayer
		if out != null and out.bus == &"SFX" and out.playing:
			heard_player = out
	check(heard_player != null and heard_player.can_process() and not heard_player.stream_paused, "playing under the pause")
	played.clear()
	await press("ui_down") # onto Settings
	await press("ui_accept")
	check_eq(played, ["ui_move", "ui_confirm"] as Array[String], "into Settings")
	played.clear()
	await press("ui_cancel")
	check_eq(played, ["ui_back"] as Array[String], "back out")
	played.clear()
	await press("pause")
	check(not tree.paused, "closed")
	check_eq(played, ["pause_close"] as Array[String], "closing, and nothing from the game: " + str(played))
	played.clear()
	await press("inventory")
	check(tree.paused, "the inventory")
	await press("ui_down")
	await press("inventory")
	check(not tree.paused, "closed")
	check_eq(played, ["pause_open", "ui_move", "pause_close"] as Array[String], "the inventory too")


func test_the_audio_page_on_map_1_leaks_nothing_into_the_game() -> void:
	var settings: SettingsScript = tree.root.get_node("Settings") as SettingsScript
	_buses = AudioServer.generate_bus_layout()
	_settings_path_before = settings.settings_path
	settings.settings_path = TEMP_SETTINGS
	var before: Dictionary = settings.to_dict()
	await open_quiet_floor()
	var menu: PauseMenuScript = map.get_node("PauseMenu") as PauseMenuScript
	var where: Vector3 = player.global_position
	await press("pause")
	for i: int in PauseMenuScript.ITEM_SETTINGS:
		await press("ui_down")
	await press("ui_accept")
	for i: int in PauseMenuScript.SETTING_AUDIO:
		await press("ui_down")
	await press("ui_accept")
	check_eq(menu.screen, PauseMenuScript.Screen.AUDIO, "the audio page")
	for i: int in PauseMenuScript.AUDIO_DIALOGUE_VOLUME:
		await press("ui_down")
	await press("move_left")
	check(absf(settings.dialogue_volume - (before["dialogue_volume"] - 0.1)) < 0.001
		or before["dialogue_volume"] == 0.0, "dialogue volume down")
	await press("ui_down")
	await press("ui_accept")
	check_eq(settings.dialogue_enabled, not before["dialogue_enabled"], "dialogue toggled")
	check_eq(AudioServer.is_bus_mute(AudioServer.get_bus_index("Dialogue")), not settings.dialogue_enabled, "on the real bus")
	settings.set_dialogue_volume(before["dialogue_volume"])
	settings.set_dialogue_enabled(before["dialogue_enabled"])
	await press("ui_cancel")
	check_eq(menu.screen, PauseMenuScript.Screen.SETTINGS, "one level")
	await press("ui_cancel")
	check_eq(menu.screen, PauseMenuScript.Screen.MAIN, "two")
	played.clear()
	await press("ui_cancel")
	check(not menu.is_open() and not tree.paused, "closed")
	await frames(30)
	check_eq(played, ["pause_close"] as Array[String], "no roll, jump or flick from the menu presses: " + str(played))
	check(player.global_position.distance_to(where) < 0.05, "he did not move: " + describe())


# --- The prologue ------------------------------------------------------------------------------------

func test_a_prologue_stab_lifting_him_wiggling_free_and_her_voice() -> void:
	var voice_stream: AudioStreamWAV = _stream()
	_voiced = load(DirectorScript.DATA_PATH) as PrologueDataScript
	_voiced.lines.set("opening_voice", voice_stream)
	await open_prologue_listening()
	var voice: AudioStreamPlayer = audio().voice_player()
	check(voice.playing and voice.stream == voice_stream, "her opening line is voiced")
	check_eq(voice.bus, &"Dialogue", "on Dialogue")
	check_eq(map.get("ui").subtitle_text(), "오~~~ 맛있겠다~~~~~", "the text as before")
	check(played.has("pick_lift"), "the pick rising: " + str(played))
	await press("pause")
	check(not voice.can_process(), "her voice waits with the game")
	await press("pause")
	played.clear()
	for i: int in 12:
		await tap("move_left" if i % 2 == 0 else "move_right")
		await frames(3)
	check(played.has("wiggle") and played.has("wiggle_free"), "wiggled off the opening pick: " + str(played))
	played.clear()
	director().force_next_pattern(director().find_pattern("single_big"))
	check(await until(func() -> bool: return director().state == DirectorScript.State.LIFT, 600), "lifted")
	for id: String in ["stab_big", "pick_lift", "hurt"]:
		check(played.has(id), "%s: %s" % [id, str(played)])
	check(not voice.playing or voice.stream != voice_stream, "a later line has stopped the opening voice")


func test_a_stab_that_misses_is_a_miss() -> void:
	await open_prologue_listening()
	director().debug_free()
	director().force_next_pattern(director().find_pattern("single_small"))
	check(await until(func() -> bool: return director().stab != null and director().stab.locked, 400), "locked")
	var target: float = director().stab.target_x
	teleport(1.0 if target > 6.0 else director().data.section_max_x - 1.0, director().data.counter_top_y + 0.4)
	played.clear()
	await check_heard("stab_miss", 120)
	check(not played.has("stab_small") and not played.has("hurt"), str(played))


func test_with_no_voice_file_her_line_is_silent() -> void:
	await open_prologue_listening()
	check(not audio().voice_player().playing, "silent")
	check_eq(map.get("ui").subtitle_text(), "오~~~ 맛있겠다~~~~~", "the text is shown")
