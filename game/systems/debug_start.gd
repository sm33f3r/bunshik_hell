extends RefCounted
## DEBUG-ONLY command-line options of Map 1 (ignored in an exported release build; the options
## themselves save nothing):
##   --start-at=<checkpoint or 찜기 id>   a NEW session that starts at that point, as if he had respawned
##                                       there: prologue done, and past the tutorial its skills are his
##   --screenshot=<out.png>              with --start-at: waits a few frames, saves the main viewport to
##                                       the file and quits (needs a real window, not --headless)
## e.g. godot --path game -- --start-at=kitchen_front_start --screenshot=user://shot.png
##   --boss-defeated                     the boss counts as beaten from the start (GameState.boss_defeated)
##   --boss-teeth=N                      the boss fight starts with N teeth (1..24) instead of 24 (GameState.debug_boss_teeth); N of 12 or fewer starts in phase 2 with the cheese on and no cheese-order scene
##   --boss-passive                      the boss makes no attacks (GameState.debug_boss_passive)
##   --boss-attack=<id>                  the boss makes only that attack, e.g. noodle_lash or boil_over (GameState.debug_boss_attack)
##   --boss-shell=<melted|hard|cracked|off>  the boss fight starts in phase 2 with the cheese shell in that state (16 teeth unless --boss-teeth says); off = phase 2 has no shell (GameState.debug_boss_shell)
##   --play-emerge                       the boss's emerge placeholder plays once in the arena, also from a debug start
## They act once per run: loading the map again later (debug key 0) does not start over.

const GameStateScript := preload("res://systems/game_state.gd")
const MapLayoutScript := preload("res://maps/layout/map_layout.gd")
const MapSectionScript := preload("res://maps/layout/map_section.gd")
const LayoutGeometryScript := preload("res://maps/layout/layout_geometry.gd")

const START_PREFIX: String = "--start-at="
const SCREENSHOT_PREFIX: String = "--screenshot="
const SCREENSHOT_WAIT_FRAMES: int = 30

const BOSS_DEFEATED_ARG: String = "--boss-defeated"
const PLAY_EMERGE_ARG: String = "--play-emerge"
const BOSS_TEETH_PREFIX: String = "--boss-teeth="
const BOSS_PASSIVE_ARG: String = "--boss-passive"
const BOSS_ATTACK_PREFIX: String = "--boss-attack="
const BOSS_SHELL_PREFIX: String = "--boss-shell="
const BOSS_SHELL_STATES: Array[String] = ["melted", "hard", "cracked", "off"]

static var _taken: bool = false
static var _flags_taken: bool = false
static var _attack_flags_taken: bool = false


## Every id --start-at accepts, in the layout's order.
static func start_ids(layout: MapLayoutScript) -> Array[String]:
	var out: Array[String] = []
	for section: MapSectionScript in layout.sections:
		for checkpoint: Resource in section.checkpoints:
			if checkpoint.session_only:
				continue # a session respawn is reached by walking, it is no start
			out.append(checkpoint.id)
		for placement: Resource in section.jjigi:
			out.append(placement.id)
	return out


## {"id", "screenshot", "error"} from the user arguments; all "" when neither option is given (or in a
## release build). With an error, "id" is "".
static func parse(args: PackedStringArray, layout: MapLayoutScript, debug_build: bool) -> Dictionary:
	var out: Dictionary = {"id": "", "screenshot": "", "error": ""}
	if not debug_build:
		return out
	var given: bool = false
	var id: String = ""
	for arg: String in args:
		if arg.begins_with(START_PREFIX):
			given = true
			id = arg.trim_prefix(START_PREFIX)
		elif arg.begins_with(SCREENSHOT_PREFIX):
			out["screenshot"] = arg.trim_prefix(SCREENSHOT_PREFIX)
	if given:
		if start_ids(layout).has(id):
			out["id"] = id
		else:
			out["error"] = "--start-at: unknown id '%s'. Known ids: %s" % [id, ", ".join(start_ids(layout))]
	elif out["screenshot"] != "":
		out["error"] = "--screenshot needs --start-at=<id>"
	return out


## The request of this run, once: later calls get an empty one.
static func take_request(layout: MapLayoutScript) -> Dictionary:
	if _taken:
		return {"id": "", "screenshot": "", "error": ""}
	_taken = true
	return parse(OS.get_cmdline_user_args(), layout, OS.is_debug_build())


## {"boss_defeated", "play_emerge", "boss_teeth"} from the user arguments (false, false, -1 in a release build or when not given; a --boss-teeth that is not a whole number of 1 or more is ignored).
static func flags(args: PackedStringArray, debug_build: bool) -> Dictionary:
	var out: Dictionary = {"boss_defeated": false, "play_emerge": false, "boss_teeth": -1}
	if not debug_build:
		return out
	out["boss_defeated"] = args.has(BOSS_DEFEATED_ARG)
	out["play_emerge"] = args.has(PLAY_EMERGE_ARG)
	for arg: String in args:
		if arg.begins_with(BOSS_TEETH_PREFIX):
			var text: String = arg.trim_prefix(BOSS_TEETH_PREFIX)
			if text.is_valid_int() and text.to_int() >= 1:
				out["boss_teeth"] = text.to_int()
	return out


## The flags of this run, once: later calls get none.
static func take_flags() -> Dictionary:
	if _flags_taken:
		return {"boss_defeated": false, "play_emerge": false, "boss_teeth": -1}
	_flags_taken = true
	return flags(OS.get_cmdline_user_args(), OS.is_debug_build())


## {"boss_passive", "boss_attack", "boss_shell"} from the user arguments (false, "" and "" in a release build or when not given; a --boss-shell that is not one of melted, hard, cracked, off is ignored).
static func attack_flags(args: PackedStringArray, debug_build: bool) -> Dictionary:
	var out: Dictionary = {"boss_passive": false, "boss_attack": "", "boss_shell": ""}
	if not debug_build:
		return out
	out["boss_passive"] = args.has(BOSS_PASSIVE_ARG)
	for arg: String in args:
		if arg.begins_with(BOSS_ATTACK_PREFIX):
			out["boss_attack"] = arg.trim_prefix(BOSS_ATTACK_PREFIX)
		elif arg.begins_with(BOSS_SHELL_PREFIX) and BOSS_SHELL_STATES.has(arg.trim_prefix(BOSS_SHELL_PREFIX)):
			out["boss_shell"] = arg.trim_prefix(BOSS_SHELL_PREFIX)
	return out


## The attack flags of this run, once: later calls get none.
static func take_attack_flags() -> Dictionary:
	if _attack_flags_taken:
		return {"boss_passive": false, "boss_attack": "", "boss_shell": ""}
	_attack_flags_taken = true
	return attack_flags(OS.get_cmdline_user_args(), OS.is_debug_build())


static func apply_attack_flags(state: GameStateScript, given: Dictionary) -> void:
	if bool(given.get("boss_passive", false)):
		state.debug_boss_passive = true
	if String(given.get("boss_attack", "")) != "":
		state.debug_boss_attack = String(given["boss_attack"])
	if String(given.get("boss_shell", "")) != "":
		state.debug_boss_shell = String(given["boss_shell"])


## Sets the session-only state the flags ask for (after `apply`, which resets the state).
static func apply_flags(state: GameStateScript, given: Dictionary) -> void:
	if bool(given.get("boss_defeated", false)):
		state.boss_defeated = true
	if bool(given.get("play_emerge", false)):
		state.debug_play_emerge = true
	if int(given.get("boss_teeth", -1)) >= 1:
		state.debug_boss_teeth = int(given["boss_teeth"])


## Resets `state` to a new game whose respawn point is `id` (a known one). `flow` is the set-up MapFlow.
## Nothing is written to disk.
static func apply(state: GameStateScript, flow: Node, id: String) -> void:
	var layout: MapLayoutScript = flow.get("layout")
	var placed: Array[LayoutGeometryScript.Placed] = flow.get("placed")
	state.reset()
	state.prologue_intro_seen = true
	state.prologue_complete = true
	state.tutorial_prompt_shown = true
	var tutorial: MapSectionScript = flow.call("tutorial_section")
	var section: MapSectionScript = layout.section_of_respawn(id)
	if layout.sections.find(section) > layout.sections.find(tutorial):
		state.tutorial_done = true
		for skill_id: String in tutorial.skip_grants:
			state.unlock_skill(skill_id, tutorial.skip_source)
	# What is beaten only once, in a section before this point, counts as beaten.
	for i: int in layout.sections.find(section):
		for entry: Resource in layout.sections[i].spawns:
			if entry.skip_if_flag == "":
				continue
			state.set_flag(entry.skip_if_flag)
			var node: Node = entry.scene.instantiate()
			var def: Resource = node.get("def") as Resource
			node.free()
			if def != null:
				state.register_defeat(def.get("id"), String(def.get("unlocks_skill_on_first_defeat")))
	var checkpoint: Resource = layout.find_checkpoint(id)
	var point: Resource = checkpoint if checkpoint != null else layout.find_jjigi(id)
	var host: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, point.platform_id)
	# The data checkpoints on the way up to here count as reached, so walking back never moves the respawn.
	for other_section: MapSectionScript in layout.sections:
		for other: Resource in other_section.checkpoints:
			var on: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, other.platform_id)
			if other.id != id and on != null and on.index < host.index and not bool(other.get("session_only")): # (a session-only point is never "reached" or saved)
				state.reached_checkpoints.append(other.id)
	if checkpoint != null:
		state.set_checkpoint_snapshot(id, LayoutGeometryScript.checkpoint_position(placed, checkpoint))
		state.debug_only_start = bool(checkpoint.get("debug_only"))
		return
	var builder: Node = flow.get("builder")
	var steamer: Node = builder.get("jjigi_nodes").get(id) if builder != null else null
	# On its lid, as a respawn at it is (no built node to ask: standing on the platform where it is).
	var at: Vector3 = steamer.call("spawn_point") if steamer != null else LayoutGeometryScript.jjigi_position(placed, point)
	state.use_jjigi(id, at)


## Waits a few frames, saves the main viewport as a PNG and quits (exit 1 when it cannot).
static func screenshot_and_quit(tree: SceneTree, path: String) -> void:
	if DisplayServer.get_name() == "headless":
		printerr("--screenshot needs a real window (run without --headless)")
		tree.quit(1)
		return
	for i: int in SCREENSHOT_WAIT_FRAMES:
		await tree.process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var error: Error = tree.root.get_texture().get_image().save_png(path)
	if error != OK:
		printerr("--screenshot: cannot save '%s' (%s)" % [path, error_string(error)])
		tree.quit(1)
		return
	print("Screenshot saved: ", ProjectSettings.globalize_path(path))
	tree.quit(0)
