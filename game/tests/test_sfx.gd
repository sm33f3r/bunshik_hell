extends "res://tests/base_test.gd"
## Task A3: the sound catalog, AudioManager.play_sfx_id and the voice player (fresh instances), and the
## SfxRouter driven by emitting each signal directly. Streams are generated here: no asset is needed.

const AudioManagerScript := preload("res://systems/audio_manager.gd")
const SfxCatalogScript := preload("res://systems/sfx_catalog.gd")
const SfxDefScript := preload("res://systems/sfx_def.gd")
const SfxRouterScript := preload("res://systems/sfx_router.gd")
const GameStateScript := preload("res://systems/game_state.gd")
const DirectorScript := preload("res://prologue/prologue_director.gd")
const PrologueDataScript := preload("res://prologue/prologue_data.gd")
const PrologueLinesScript := preload("res://prologue/prologue_lines.gd")
const DdeokScript := preload("res://player/ddeok.gd")
const EnemyBaseScript := preload("res://enemies/enemy_base.gd")
const RamenScript := preload("res://enemies/ramen.gd")
const DanmujiScript := preload("res://enemies/danmuji.gd")
const GimbapTrainScript := preload("res://enemies/gimbap_train.gd")
const UncutRollScript := preload("res://enemies/kimbab_roll_uncut.gd")
const ChopsticksScript := preload("res://hazards/chopsticks.gd")
const ToothpickScript := preload("res://hazards/toothpick.gd")
const GiantFootScript := preload("res://hazards/giant_foot.gd")
const WorkerFeetScript := preload("res://hazards/worker_feet.gd")
const FallingZoneScript := preload("res://hazards/falling_zone.gd")
const KimbabLineScript := preload("res://hazards/kimbab_line.gd")
const SideWorkerScript := preload("res://hazards/side_worker.gd")
const HotContainerScript := preload("res://hazards/hot_container.gd")
const PickupScript := preload("res://items/pickup_base.gd")
const NatriumScript := preload("res://items/natrium_pickup.gd")
const SauceDripScript := preload("res://items/sauce_drip.gd")
const SaucePoolScript := preload("res://items/sauce_pool.gd")
const OilDropScript := preload("res://items/sesame_oil_drop.gd")
const OilSmudgeScript := preload("res://items/sesame_oil_smudge.gd")
const UsableScript := preload("res://items/usable_object.gd")
const HeavyObjectScript := preload("res://items/heavy_object.gd")
const DispenserScript := preload("res://items/water_dispenser.gd")
const BottleScript := preload("res://items/ganjang_bottle.gd")
const EnvSpecialDefScript := preload("res://systems/env_special_def.gd")
const WallDoorScript := preload("res://maps/layout/wall_door.gd")
const MapFlowScript := preload("res://maps/layout/map_flow.gd")
const PauseMenuScript := preload("res://ui/pause_menu.gd")
const InventoryUiScript := preload("res://ui/inventory_ui.gd")

## Every id the task lists, then the ones added for events that had no id.
const TASK_IDS: Array[String] = [
	"jump", "land", "land_hard", "roll", "slam", "stomp", "flick", "flick_empty", "special", "special_refused", "hurt", "heal",
	"death", "respawn", "stuck_gum", "wiggle_free",
	"enemy_hit", "enemy_kill", "absorb", "swell", "pin", "tear", "deteriorate", "spill", "ramen_lash", "danmuji_knock", "gimbap_break",
	"chopsticks_grab", "falling_land", "feet_stomp", "ganjang_knock", "ganjang_squirt", "heavy_drop",
	"pickup_item", "pickup_sodium", "oil_heal", "inventory_full",
	"jjigi_use", "checkpoint", "door", "skill_unlock", "pour_water",
	"ui_move", "ui_confirm", "ui_back", "pause_open", "pause_close",
	"stab_small", "stab_big", "stab_miss", "pick_lift", "wiggle", "eaten", "dumpling_stab", "exit_open",
]
const ADDED_IDS: Array[String] = [
	"coat_block", "bounce", "ramen_lash_warn", "ramen_hop", "ramen_swell_wear", "bottle_empty", "toothpick_stab", "knife_chop",
	"kimbab_roll_in", "worker_swallow", "hot_burn", "pickup_sauce", "door_locked", "pour_no_target",
]


## Collects what is printed.
class PrintLogger extends Logger:
	var lines: Array[String] = []

	func _log_message(message: String, _error: bool) -> void:
		lines.append(message)


var _nodes: Array[Node] = []
var _loose: Array[Object] = []
var _played: Array[String] = []
var _logger: PrintLogger


func after_each() -> void:
	tree.paused = false
	if _logger != null:
		OS.remove_logger(_logger)
		_logger = null
	for node: Node in _nodes:
		if is_instance_valid(node):
			node.free()
	_nodes.clear()
	for object: Object in _loose:
		if is_instance_valid(object):
			object.free()
	_loose.clear()
	_played.clear()


## Two seconds of silence (or `seconds`).
func _stream(seconds: float = 2.0) -> AudioStreamWAV:
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	var data: PackedByteArray = PackedByteArray()
	data.resize(int(seconds * 8000.0))
	wav.format = AudioStreamWAV.FORMAT_8_BITS
	wav.mix_rate = 8000
	wav.data = data
	return wav


func _def(id: String, streams: int = 1) -> SfxDefScript:
	var def: SfxDefScript = SfxDefScript.new()
	def.id = id
	for i: int in streams:
		def.streams.append(_stream())
	return def


func _catalog(defs: Array[SfxDefScript]) -> SfxCatalogScript:
	var catalog: SfxCatalogScript = SfxCatalogScript.new()
	catalog.sounds = defs
	return catalog


## A catalog with every id of the real one, each with one test stream and no limits.
func _full_catalog() -> SfxCatalogScript:
	var defs: Array[SfxDefScript] = []
	for id: String in TASK_IDS + ADDED_IDS:
		defs.append(_def(id))
	return _catalog(defs)


func _manager(catalog: SfxCatalogScript) -> AudioManagerScript:
	var manager: AudioManagerScript = AudioManagerScript.new()
	manager.catalog = catalog
	tree.root.add_child(manager)
	_nodes.append(manager)
	await tree.process_frame
	manager.sfx_played.connect(func(id: String, _player: AudioStreamPlayer) -> void: _played.append(id))
	return manager


# --- The catalog -------------------------------------------------------------------------------------

func _real_catalog() -> SfxCatalogScript:
	return load(AudioManagerScript.CATALOG_PATH) as SfxCatalogScript


func test_every_id_of_the_list_is_in_the_catalog_exactly_once() -> void:
	var catalog: SfxCatalogScript = _real_catalog()
	check(catalog != null, "the catalog loads")
	var count: Dictionary = {}
	for def: SfxDefScript in catalog.sounds:
		count[def.id] = int(count.get(def.id, 0)) + 1
	for id: String in TASK_IDS + ADDED_IDS:
		check_eq(int(count.get(id, 0)), 1, id)
	check_eq(count.size(), catalog.sounds.size(), "ids are unique")
	check_eq(catalog.sounds.size(), TASK_IDS.size() + ADDED_IDS.size(), "and there is nothing else")


func test_bus_names_are_valid_and_numbers_are_sane() -> void:
	for def: SfxDefScript in _real_catalog().sounds:
		check(def.bus == "SFX" or def.bus == "Dialogue", "%s: bus %s" % [def.id, def.bus])
		check(AudioServer.get_bus_index(def.bus) >= 0, "%s: the bus exists" % def.id)
		check(def.pitch_variation >= 0.0 and def.pitch_variation <= 0.5, def.id + ": pitch variation")
		check(def.max_instances >= 0 and def.min_interval_s >= 0.0, def.id + ": limits")


func test_empty_streams_and_unknown_ids_are_silent_and_printed_once_each() -> void:
	var empty: SfxDefScript = _def("empty", 0)
	var holes: SfxDefScript = _def("holes", 0)
	holes.streams.append(null)
	var manager: AudioManagerScript = await _manager(_catalog([empty, holes] as Array[SfxDefScript]))
	_logger = PrintLogger.new()
	OS.add_logger(_logger)
	for i: int in 3:
		for id: String in ["empty", "holes", "no_such_sound"]:
			check(manager.play_sfx_id(id) == null, id + " plays nothing")
	for id: String in ["empty", "holes", "no_such_sound"]:
		var mentions: int = 0
		for line: String in _logger.lines:
			if "'%s'" % id in line:
				mentions += 1
		check_eq(mentions, 1, "printed once: " + id)
	check_eq(_played.size(), 0, "nothing played")


func test_the_real_catalog_plays_nothing_while_it_has_no_files() -> void:
	var manager: AudioManagerScript = await _manager(null)
	for def: SfxDefScript in _real_catalog().sounds:
		if def.usable_streams().is_empty():
			check(manager.play_sfx_id(def.id) == null, def.id + " is silent")


# --- play_sfx_id -------------------------------------------------------------------------------------

func test_two_or_more_streams_never_repeat_back_to_back() -> void:
	for amount: int in [2, 3]:
		var def: SfxDefScript = _def("many", amount)
		var manager: AudioManagerScript = await _manager(_catalog([def] as Array[SfxDefScript]))
		var seen: Dictionary = {}
		var last: AudioStream = null
		for i: int in 60:
			var player: AudioStreamPlayer = manager.play_sfx_id("many")
			check(player != null, "played")
			check(player.stream != last, "%d streams: not the same twice (%d)" % [amount, i])
			last = player.stream
			seen[last] = true
		check_eq(seen.size(), amount, "every variation comes up")


func test_one_stream_just_repeats_and_volume_and_bus_come_from_the_def() -> void:
	var def: SfxDefScript = _def("one")
	def.volume_db = -7.0
	def.bus = "Dialogue"
	var manager: AudioManagerScript = await _manager(_catalog([def] as Array[SfxDefScript]))
	for i: int in 2:
		var player: AudioStreamPlayer = manager.play_sfx_id("one")
		check(player != null and player.playing and player.stream == def.streams[0], "played")
		check_eq(player.bus, &"Dialogue", "on the def's bus")
		check(is_equal_approx(player.volume_db, -7.0), "its volume")
	var plain: AudioStreamPlayer = null
	for i: int in AudioManagerScript.SFX_POOL_SIZE:
		plain = manager.play_sfx(_stream())
		check(plain.bus == &"SFX" and plain.pitch_scale == 1.0, "a plain one-shot resets the player")


func test_pitch_stays_within_the_variation() -> void:
	var def: SfxDefScript = _def("pitched")
	def.pitch_variation = 0.05
	var manager: AudioManagerScript = await _manager(_catalog([def] as Array[SfxDefScript]))
	var low: float = 2.0
	var high: float = 0.0
	for i: int in 200:
		var pitch: float = manager.play_sfx_id("pitched").pitch_scale
		low = minf(low, pitch)
		high = maxf(high, pitch)
	check(low >= 0.95 - 0.0001 and high <= 1.05 + 0.0001, "within ±5%% (%.3f .. %.3f)" % [low, high])
	check(high - low > 0.03, "and it does vary")
	def.pitch_variation = 0.0
	check_eq(manager.play_sfx_id("pitched").pitch_scale, 1.0, "no variation: normal speed")


func test_max_instances_and_the_minimum_interval_are_respected() -> void:
	var limited: SfxDefScript = _def("limited")
	limited.max_instances = 2
	var spaced: SfxDefScript = _def("spaced")
	spaced.min_interval_s = 0.1
	var manager: AudioManagerScript = await _manager(_catalog([limited, spaced] as Array[SfxDefScript]))
	check(manager.play_sfx_id("limited") != null and manager.play_sfx_id("limited") != null, "two start")
	check(manager.play_sfx_id("limited") == null, "not a third")
	check_eq(manager.instances_of("limited"), 2, "two playing")
	manager.stop_all_sfx()
	check(manager.play_sfx_id("limited") != null, "room again once they stopped")
	check(manager.play_sfx_id("spaced") != null, "the first")
	check(manager.play_sfx_id("spaced") == null, "too soon")
	var until_msec: int = Time.get_ticks_msec() + 130
	while Time.get_ticks_msec() < until_msec:
		await tree.process_frame
	check(manager.play_sfx_id("spaced") != null, "after the interval")


func test_it_plays_while_the_tree_is_paused() -> void:
	var manager: AudioManagerScript = await _manager(_catalog([_def("ui")] as Array[SfxDefScript]))
	tree.paused = true
	var player: AudioStreamPlayer = manager.play_sfx_id("ui")
	await tree.process_frame
	check(player != null and player.can_process() and player.playing and not player.stream_paused, "playing under the pause")


# --- Voice -------------------------------------------------------------------------------------------

func test_the_voice_player_is_on_dialogue_pauses_with_the_game_and_a_new_line_replaces_it() -> void:
	var manager: AudioManagerScript = await _manager(null)
	var voice: AudioStreamPlayer = manager.voice_player()
	check_eq(voice.bus, &"Dialogue", "on Dialogue")
	var first: AudioStreamWAV = _stream()
	manager.play_voice(first)
	check(voice.playing and voice.stream == first, "playing")
	tree.paused = true
	check(not voice.can_process(), "it pauses with the game, like her subtitle")
	tree.paused = false
	var second: AudioStreamWAV = _stream()
	manager.play_voice(second)
	check(voice.playing and voice.stream == second, "the new one replaces it")
	manager.play_voice(null)
	check(not voice.playing and voice.stream == null, "a line without a voice is silent")


func test_her_lines_have_empty_voice_slots_and_the_text_is_untouched() -> void:
	var data: PrologueDataScript = load(DirectorScript.DATA_PATH) as PrologueDataScript
	var lines: PrologueLinesScript = data.lines
	for key: String in ["opening", "stage_1_enter", "stage_1_later", "stage_2_enter", "stage_3_enter", "mandu_break", "final_stab"]:
		check(key + "_voice" in lines, key + " has a voice slot")
		check(lines.get_voice(key) == null, key + ": no file yet")
	check_eq(lines.opening, "오~~~ 맛있겠다~~~~~", "the opening line")
	check_eq(Array(data.reactions), ["야!", "야 왜 그래?!", "젠장아!", "야 씨발 자식아!"], "her reactions, in order")
	check(lines.get_reaction_voice(0) == null and lines.get_reaction_voice(-1) == null, "no reaction voices yet")


func test_the_router_voices_a_line_when_it_shows_and_the_next_line_stops_it() -> void:
	var rig: Dictionary = await _rig()
	var manager: AudioManagerScript = rig["manager"]
	var data: PrologueDataScript = (load(DirectorScript.DATA_PATH) as PrologueDataScript).duplicate() as PrologueDataScript
	data.lines = data.lines.duplicate() as PrologueLinesScript
	data.lines.opening_voice = _stream()
	var reaction: AudioStreamWAV = _stream()
	data.lines.reaction_voices = [null, reaction] as Array[AudioStream]
	var director: DirectorScript = DirectorScript.new(data, rig["gs"])
	(rig["router"] as SfxRouterScript).watch_director(director)
	director.line_shown.emit("opening", data.lines.opening)
	var voice: AudioStreamPlayer = manager.voice_player()
	check(voice.playing and voice.stream == data.lines.opening_voice, "the opening voice")
	director.line_shown.emit("stage_1_enter", data.lines.stage_1_enter)
	check(not voice.playing, "a line without a voice stops it")
	director.line_shown.emit("reaction", data.reactions[1])
	check(voice.playing and voice.stream == reaction, "the reaction's own voice, by its place in the list")
	director.line_shown.emit("reaction", data.reactions[2])
	check(not voice.playing, "a reaction without one is silent")


# --- The router: every id, by emitting its signal -------------------------------------------------------

func _rig() -> Dictionary:
	var manager: AudioManagerScript = await _manager(_full_catalog())
	var gs: GameStateScript = GameStateScript.new()
	var map: Node3D = Node3D.new()
	var router: SfxRouterScript = SfxRouterScript.new()
	router.audio_manager = manager
	router.game_state = gs
	map.add_child(router)
	tree.root.add_child(map)
	_nodes.append(map)
	_loose.append(gs)
	return {"manager": manager, "gs": gs, "router": router, "map": map}


## A thing with this script, hooked but never put in the tree (so none of its own code runs).
func _hooked(router: SfxRouterScript, script: GDScript) -> Node:
	var node: Node = script.new() as Node
	_loose.append(node)
	router._hook(node)
	return node


func _fired(what: Callable, expected: Array[String], why: String) -> void:
	_played.clear()
	what.call()
	check_eq(_played, expected, why)


func test_every_catalog_id_is_reached_from_a_signal() -> void:
	var rig: Dictionary = await _rig()
	var router: SfxRouterScript = rig["router"]
	var gs: GameStateScript = rig["gs"]
	var heard: Dictionary = {}
	(rig["manager"] as AudioManagerScript).sfx_played.connect(func(id: String, _p: AudioStreamPlayer) -> void: heard[id] = true)

	# The run.
	_fired(func() -> void: gs.take_damage(1), ["hurt"], "damage")
	_fired(func() -> void: gs.heal(1), ["heal"], "heal")
	_fired(func() -> void: gs.heal(5), [] as Array[String], "healing at full hearts is nothing")
	_fired(func() -> void: gs.respawn(), [] as Array[String], "a respawn refill is not a heal")
	gs.apply_item("kongomul")
	gs.coat = true
	_fired(func() -> void: gs.take_hit(1), ["coat_block"], "the coat takes it")
	_fired(func() -> void: gs.take_damage(99), ["hurt", "death"], "death")
	_fired(func() -> void: gs.jjigi_used.emit("x"), ["jjigi_use"], "찜기")
	_fired(func() -> void: gs.skill_unlocked.emit("roll"), ["skill_unlock"], "skill")
	_fired(func() -> void: gs.popup_opened.emit("ggul"), ["inventory_full"], "full")

	# The 떡.
	var p: DdeokScript = _hooked(router, DdeokScript) as DdeokScript
	_fired(func() -> void: p.jumped.emit(), ["jump"], "jump")
	_fired(func() -> void: p.landed.emit(1.0), [] as Array[String], "a tiny step down is silent")
	_fired(func() -> void: p.landed.emit(8.0), ["land"], "land")
	_fired(func() -> void: p.landed.emit(20.0), ["land_hard"], "hard landing")
	p.state = DdeokScript.State.STOMP
	_fired(func() -> void: p.landed.emit(24.0), ["stomp"], "a stomp on the floor")
	p.state = DdeokScript.State.SLAM
	_fired(func() -> void: p.landed.emit(24.0), [] as Array[String], "a slam is heard from slammed")
	_fired(func() -> void: p.slammed.emit(), ["slam"], "slam")
	_fired(func() -> void: p.attacked.emit("stomp", "damage"), ["stomp"], "a stomp on an enemy")
	_fired(func() -> void: p.state_changed.emit(0, DdeokScript.State.ROLL), ["roll"], "roll")
	_fired(func() -> void: p.sauce_fired.emit(), ["flick"], "flick")
	_fired(func() -> void: p.sauce_refused.emit(), ["flick_empty"], "no sauce")
	_fired(func() -> void: p.special_used.emit(null), ["special"], "special")
	_fired(func() -> void: p.special_refused.emit(), ["special_refused"], "refused")
	_fired(func() -> void: p.respawned.emit(), ["respawn"], "respawn")
	_fired(func() -> void: p.stuck_started.emit(), ["stuck_gum"], "gum")
	_fired(func() -> void: p.stick_released.emit("timeout"), [] as Array[String], "a timeout is silent")
	_fired(func() -> void: p.stick_released.emit("wiggle"), ["wiggle_free"], "wiggled free")
	p.position = Vector3.ZERO

	# Enemies.
	var e: EnemyBaseScript = _hooked(router, EnemyBaseScript) as EnemyBaseScript
	var reactions: Dictionary = {"damage": "enemy_hit", "deteriorate": "deteriorate", "absorb": "absorb", "swell": "swell",
		"pin": "pin", "spill": "spill", "bounce_off": "bounce", "bounce_boost": "bounce"}
	for reaction: String in reactions:
		_fired(func() -> void: e.reacted.emit(reaction), [reactions[reaction]] as Array[String], reaction)
	_fired(func() -> void: e.reacted.emit("hurt_player"), [] as Array[String], "heard as his hurt")
	_fired(func() -> void: e.died.emit(), ["enemy_kill"], "kill")
	e.alive = false
	_fired(func() -> void: e.reacted.emit("damage"), [] as Array[String], "a killing hit is only the kill")
	e.alive = true
	e.position = Vector3(100.0, 0.0, 0.0)
	_fired(func() -> void: e.died.emit(), [] as Array[String], "out of hearing")
	var r: RamenScript = _hooked(router, RamenScript) as RamenScript
	_fired(func() -> void: r.lash_warned.emit(), ["ramen_lash_warn"], "warning")
	_fired(func() -> void: r.lash_struck.emit(), ["ramen_lash"], "lash")
	_fired(func() -> void: r.torn.emit(5), ["tear"], "tear")
	_fired(func() -> void: r.swell_worn.emit(0), ["ramen_swell_wear"], "wear-off")
	_fired(func() -> void: r.hopped.emit(Vector3.ZERO, Vector3.ONE), ["ramen_hop"], "hop")
	var wheel: DanmujiScript = _hooked(router, DanmujiScript) as DanmujiScript
	_fired(func() -> void: wheel.knocked_over.emit(), ["danmuji_knock"], "wheel")
	var train: Node = _hooked(router, GimbapTrainScript)
	_fired(func() -> void: train.emit_signal(&"line_broken"), ["gimbap_break"], "train")
	var roll: Node = _hooked(router, UncutRollScript)
	_fired(func() -> void: roll.emit_signal(&"cut_open", Vector3.ZERO, 1.0), ["gimbap_break"], "uncut roll")
	var bottle: Node = _hooked(router, BottleScript)
	_fired(func() -> void: bottle.emit_signal(&"knocked_over"), ["ganjang_knock"], "bottle down")
	_fired(func() -> void: bottle.emit_signal(&"squirted", 4), ["ganjang_squirt"], "squirt")
	_fired(func() -> void: bottle.emit_signal(&"empty_hit"), ["bottle_empty"], "empty")

	# Hazards.
	var sticks: Node = _hooked(router, ChopsticksScript)
	_fired(func() -> void: sticks.emit_signal(&"grabbed"), ["chopsticks_grab"], "grab")
	_fired(func() -> void: sticks.emit_signal(&"released", "wiggle"), ["wiggle_free"], "out of them")
	var pick: Node = _hooked(router, ToothpickScript)
	_fired(func() -> void: pick.emit_signal(&"struck", 0.0), ["toothpick_stab"], "toothpick")
	var foot: Node = _hooked(router, GiantFootScript)
	_fired(func() -> void: foot.emit_signal(&"struck", 0.0), ["feet_stomp"], "giant foot")
	_fired(func() -> void: foot.emit_signal(&"struck", 200.0), [] as Array[String], "a far one is silent")
	var feet: WorkerFeetScript = _hooked(router, WorkerFeetScript) as WorkerFeetScript
	feet.feet.append(WorkerFeetScript.Foot.new())
	_fired(func() -> void: feet.stomped.emit(0, 0), ["feet_stomp"], "worker's foot")
	var zone: Node = _hooked(router, FallingZoneScript)
	var prop: Node3D = Node3D.new()
	_loose.append(prop)
	_fired(func() -> void: zone.emit_signal(&"landed", prop), ["falling_land"], "an item lands")
	var line: KimbabLineScript = _hooked(router, KimbabLineScript) as KimbabLineScript
	line.def = load("res://data/kimbab/kimbab_line.tres")
	line.setup(0.0, 0.0, -1.0, 0.0, 1, 0)
	p.position = Vector3(line.chop_x(0), line.counter_y, 0.0)
	_fired(func() -> void: line.chopped.emit(0), ["knife_chop"], "knife")
	_fired(func() -> void: line.rolled_inside.emit(), ["kimbab_roll_in"], "rolled in")
	_fired(func() -> void: line.wiggled_out.emit(), ["wiggle_free"], "out of the roll")
	p.position = Vector3.ZERO
	var worker: Node = _hooked(router, SideWorkerScript)
	_fired(func() -> void: worker.emit_signal(&"ate"), ["worker_swallow"], "eaten by a worker")
	var hot: Node = _hooked(router, HotContainerScript)
	_fired(func() -> void: hot.emit_signal(&"burned", 1, "heat"), ["hot_burn"], "burn")

	# Pickups.
	var item: Node = _hooked(router, PickupScript)
	_fired(func() -> void: item.emit_signal(&"collected"), ["pickup_item"], "item")
	var natrium: Node = _hooked(router, NatriumScript)
	_fired(func() -> void: natrium.emit_signal(&"collected"), ["pickup_sodium"], "나트륨")
	var drip: Node = _hooked(router, SauceDripScript)
	_fired(func() -> void: drip.emit_signal(&"collected"), ["pickup_sauce"], "drip")
	var pool: Node = _hooked(router, SaucePoolScript)
	_fired(func() -> void: pool.emit_signal(&"refilled"), ["pickup_sauce"], "pool")
	for script: GDScript in [OilDropScript, OilSmudgeScript]:
		var oil: Node = _hooked(router, script)
		_fired(func() -> void: oil.emit_signal(&"healed"), ["oil_heal"], "oil")

	# The world.
	var water: UsableScript = _hooked(router, UsableScript) as UsableScript
	water.def = EnvSpecialDefScript.new()
	water.def.kind = EnvSpecialDefScript.KIND_POUR_WATER
	_fired(func() -> void: water.used_up.emit(water), ["pour_water"], "water bottle")
	var heavy: Node = _hooked(router, HeavyObjectScript)
	_fired(func() -> void: heavy.emit_signal(&"landed", null), ["heavy_drop"], "heavy object")
	var dispenser: Node = _hooked(router, DispenserScript)
	_fired(func() -> void: dispenser.emit_signal(&"poured"), ["pour_water"], "정수기")
	_fired(func() -> void: dispenser.emit_signal(&"no_target"), ["pour_no_target"], "nothing under it")
	var door: Node = _hooked(router, WallDoorScript)
	_fired(func() -> void: door.emit_signal(&"enter_requested", "d"), ["door"], "door")
	_fired(func() -> void: door.emit_signal(&"locked_tried", "d"), ["door_locked"], "locked")
	var flow: Node = _hooked(router, MapFlowScript)
	_fired(func() -> void: flow.emit_signal(&"checkpoint_reached", "c"), ["checkpoint"], "checkpoint")
	_fired(func() -> void: flow.emit_signal(&"prompt_answered", true), ["ui_confirm"], "prompt yes")
	_fired(func() -> void: flow.emit_signal(&"prompt_answered", false), ["ui_back"], "prompt no")

	# Menus.
	for script: GDScript in [PauseMenuScript, InventoryUiScript]:
		var menu: Node = _hooked(router, script)
		var signals: Dictionary = {"opened": "pause_open", "closed": "pause_close", "navigated": "ui_move",
			"confirmed": "ui_confirm", "backed": "ui_back"}
		for signal_name: String in signals:
			_fired(func() -> void: menu.emit_signal(signal_name), [signals[signal_name]] as Array[String], signal_name)

	# The prologue.
	var director: DirectorScript = DirectorScript.new(null, gs)
	router.watch_director(director)
	var stab: DirectorScript.Stab = DirectorScript.Stab.new()
	_fired(func() -> void: director.impact_resolved.emit(stab, true), ["stab_small"], "small hit")
	_fired(func() -> void: director.impact_resolved.emit(stab, false), ["stab_miss"], "miss")
	stab.big = true
	_fired(func() -> void: director.impact_resolved.emit(stab, true), ["stab_big"], "big hit")
	_fired(func() -> void: director.restarted.emit(), ["pick_lift"], "the opening pick")
	_fired(func() -> void: director.lifted.emit(stab), ["pick_lift"], "lifted by a big stab")
	_fired(func() -> void: director.wiggle_pressed.emit(1), ["wiggle"], "wiggle")
	_fired(func() -> void: director.freed.emit(), ["wiggle_free"], "freed")
	_fired(func() -> void: director.eaten.emit(), ["eaten"], "eaten")
	_fired(func() -> void: director.mandu_eaten.emit(1.0), ["dumpling_stab"], "만두")
	_fired(func() -> void: director.exit_opened.emit(), ["exit_open"], "exit")

	var missing: Array[String] = []
	for id: String in TASK_IDS + ADDED_IDS:
		if not heard.has(id):
			missing.append(id)
	check_eq(missing, [] as Array[String], "every id was reached")


func test_enemy_base_says_each_reaction_it_applied() -> void:
	var enemy: EnemyBaseScript = EnemyBaseScript.new()
	_loose.append(enemy)
	enemy.def = load("res://data/enemies/danmuji.tres")
	enemy.setup()
	var said: Array[String] = []
	enemy.reacted.connect(func(id: String) -> void: said.append(id))
	var result: Dictionary = enemy.receive_attack("sauce")
	check_eq(said.size(), (result["reactions"] as Array).size(), "one per reaction: " + str(said))
	check(said.has("absorb"), "sauce on a 단무지 is absorbed: " + str(said))
