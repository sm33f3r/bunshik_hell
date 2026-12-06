extends Node
## Connects the signals of one map to AudioManager.play_sfx_id(), and her lines to the voice player.
## The map adds one as its child; it hooks everything under the map, now and as it is spawned. It only
## listens: no gameplay depends on it. Which file an id plays is the catalog's business
## (data/audio/sfx_catalog.tres).

const AudioManagerScript := preload("res://systems/audio_manager.gd")
const SfxCatalogScript := preload("res://systems/sfx_catalog.gd")
const GameStateScript := preload("res://systems/game_state.gd")
const ReactionTableScript := preload("res://systems/reaction_table.gd")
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
const OilDropScript := preload("res://items/sesame_oil_drop.gd")
const OilSmudgeScript := preload("res://items/sesame_oil_smudge.gd")
const SaucePoolScript := preload("res://items/sauce_pool.gd")
const UsableScript := preload("res://items/usable_object.gd")
const HeavyObjectScript := preload("res://items/heavy_object.gd")
const DispenserScript := preload("res://items/water_dispenser.gd")
const BottleScript := preload("res://items/ganjang_bottle.gd")
const WallDoorScript := preload("res://maps/layout/wall_door.gd")
const MapFlowScript := preload("res://maps/layout/map_flow.gd")
const PauseMenuScript := preload("res://ui/pause_menu.gd")
const InventoryUiScript := preload("res://ui/inventory_ui.gd")
const DirectorScript := preload("res://prologue/prologue_director.gd")

## Injected by tests; fall back to the autoloads.
var audio_manager: AudioManagerScript
var game_state: GameStateScript

var _director: DirectorScript
var _player: DdeokScript
var _hooked: Dictionary[int, bool] = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if audio_manager == null:
		audio_manager = get_node_or_null("/root/AudioManager") as AudioManagerScript
	if game_state == null:
		game_state = get_node_or_null("/root/GameState") as GameStateScript
	_watch_game_state()
	get_tree().node_added.connect(_on_node_added)
	_hook_branch(get_parent())


func _exit_tree() -> void:
	if get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)
	if audio_manager != null and _director != null:
		audio_manager.stop_voice() # her line does not outlive the map


## Plays the catalog sound `id`.
func play(id: String) -> void:
	if audio_manager != null:
		audio_manager.play_sfx_id(id)


## Plays `id` for something that happened at `at`: silent when that is out of his hearing.
func play_at(id: String, at: Vector3) -> void:
	if can_hear(at):
		play(id)


func can_hear(at: Vector3) -> bool:
	if not is_instance_valid(_player):
		return true
	var catalog: SfxCatalogScript = _catalog()
	if catalog == null or catalog.hearing_range_m <= 0.0:
		return true
	var from: Vector3 = _pos(_player)
	return Vector2(at.x - from.x, at.y - from.y).length() <= catalog.hearing_range_m


func _catalog() -> SfxCatalogScript:
	return audio_manager.sfx_catalog() if audio_manager != null else null


func _pos(node: Node) -> Vector3:
	var body: Node3D = node as Node3D
	if body == null:
		return Vector3.ZERO
	return body.global_position if body.is_inside_tree() else body.position


func _play_from(id: String, source: Node) -> void:
	if is_instance_valid(source):
		play_at(id, _pos(source))


## `source`'s signal plays `id` from where it is. `arguments` = how many the signal carries (not needed here).
func _link(source: Node, signal_name: StringName, id: String, arguments: int = 0) -> void:
	var handler: Callable = _play_from.bind(id, source)
	source.connect(signal_name, handler.unbind(arguments) if arguments > 0 else handler)


# --- The run (GameState) -----------------------------------------------------------------------------

func _watch_game_state() -> void:
	if game_state == null:
		return
	game_state.damaged.connect(play.bind("hurt").unbind(1))
	game_state.healed.connect(play.bind("heal").unbind(1))
	game_state.died.connect(play.bind("death"))
	game_state.coat_blocked.connect(play.bind("coat_block"))
	game_state.jjigi_used.connect(play.bind("jjigi_use").unbind(1))
	game_state.skill_unlocked.connect(play.bind("skill_unlock").unbind(1))
	game_state.popup_opened.connect(play.bind("inventory_full").unbind(1))


# --- Finding what to listen to -----------------------------------------------------------------------

func _on_node_added(node: Node) -> void:
	var map: Node = get_parent()
	if map != null and map.is_ancestor_of(node):
		_hook(node)


func _hook_branch(node: Node) -> void:
	if node == null:
		return
	_hook(node)
	for child: Node in node.get_children():
		_hook_branch(child)


## Connects one node's signals, once. Nodes it does not know are left alone.
func _hook(node: Node) -> void:
	if _hooked.has(node.get_instance_id()):
		return
	_hooked[node.get_instance_id()] = true
	if node is DdeokScript:
		_hook_player(node as DdeokScript)
	elif node is EnemyBaseScript:
		_hook_enemy(node as EnemyBaseScript)
	elif node is GimbapTrainScript:
		_link(node, &"line_broken", "gimbap_break")
	elif node is ChopsticksScript:
		_link(node, &"grabbed", "chopsticks_grab")
		(node as ChopsticksScript).released.connect(_on_released)
	elif node is ToothpickScript:
		(node as ToothpickScript).struck.connect(_on_struck.bind(node, "toothpick_stab"))
	elif node is GiantFootScript:
		(node as GiantFootScript).struck.connect(_on_struck.bind(node, "feet_stomp"))
	elif node is WorkerFeetScript:
		(node as WorkerFeetScript).stomped.connect(_on_feet_stomped.bind(node))
	elif node is FallingZoneScript:
		(node as FallingZoneScript).landed.connect(_on_item_landed)
	elif node is KimbabLineScript:
		var line: KimbabLineScript = node as KimbabLineScript
		line.chopped.connect(_on_chopped.bind(line))
		line.rolled_inside.connect(play.bind("kimbab_roll_in"))
		line.wiggled_out.connect(play.bind("wiggle_free"))
	elif node is SideWorkerScript:
		_link(node, &"ate", "worker_swallow")
	elif node is HotContainerScript:
		(node as HotContainerScript).burned.connect(play.bind("hot_burn").unbind(2))
	elif node is PickupScript:
		(node as PickupScript).collected.connect(play.bind("pickup_sodium" if node is NatriumScript else "pickup_item"))
	elif node is SauceDripScript:
		(node as SauceDripScript).collected.connect(play.bind("pickup_sauce"))
	elif node is OilDropScript:
		(node as OilDropScript).healed.connect(play.bind("oil_heal"))
	elif node is OilSmudgeScript:
		(node as OilSmudgeScript).healed.connect(play.bind("oil_heal"))
	elif node is SaucePoolScript:
		(node as SaucePoolScript).refilled.connect(play.bind("pickup_sauce"))
	elif node is UsableScript:
		_hook_usable(node as UsableScript)
	elif node is WallDoorScript:
		(node as WallDoorScript).enter_requested.connect(play.bind("door").unbind(1))
		(node as WallDoorScript).locked_tried.connect(play.bind("door_locked").unbind(1))
	elif node is MapFlowScript:
		(node as MapFlowScript).checkpoint_reached.connect(play.bind("checkpoint").unbind(1))
		(node as MapFlowScript).prompt_answered.connect(_on_prompt_answered)
	elif node is PauseMenuScript or node is InventoryUiScript:
		_hook_menu(node)


# --- The 떡 ------------------------------------------------------------------------------------------

func _hook_player(player: DdeokScript) -> void:
	_player = player
	player.jumped.connect(play.bind("jump"))
	player.landed.connect(_on_landed.bind(player))
	player.state_changed.connect(_on_player_state)
	player.slammed.connect(play.bind("slam"))
	player.attacked.connect(_on_attacked)
	player.sauce_fired.connect(play.bind("flick"))
	player.sauce_refused.connect(play.bind("flick_empty"))
	player.special_used.connect(play.bind("special").unbind(1))
	player.special_refused.connect(play.bind("special_refused"))
	player.respawned.connect(play.bind("respawn"))
	player.stuck_started.connect(play.bind("stuck_gum"))
	player.stick_released.connect(_on_released)


## A stomp or a slam that lands has its own sound (a slam: see `slammed`).
func _on_landed(impact_speed: float, player: DdeokScript) -> void:
	if player.state == DdeokScript.State.STOMP:
		play("stomp")
		return
	var catalog: SfxCatalogScript = _catalog()
	if player.state == DdeokScript.State.SLAM or catalog == null or impact_speed < catalog.land_min_speed_mps:
		return
	play("land_hard" if impact_speed >= catalog.hard_landing_speed_mps else "land")


func _on_player_state(_old: int, new_state: int) -> void:
	if new_state == DdeokScript.State.ROLL:
		play("roll")


## A stomp on an enemy (the catalog's min_interval_s keeps a floor landing from doubling it).
func _on_attacked(attack: String, _reaction: String) -> void:
	if attack == ReactionTableScript.ATTACK_STOMP:
		play("stomp")


## Gum and chopsticks: only wiggling out is heard (not a timeout or a lost grip).
func _on_released(reason: String) -> void:
	if reason == "wiggle":
		play("wiggle_free")


# --- Enemies -----------------------------------------------------------------------------------------

func _hook_enemy(enemy: EnemyBaseScript) -> void:
	enemy.reacted.connect(_on_reacted.bind(enemy))
	_link(enemy, &"died", "enemy_kill")
	if enemy is RamenScript:
		_link(enemy, &"lash_warned", "ramen_lash_warn")
		_link(enemy, &"lash_struck", "ramen_lash")
		_link(enemy, &"torn", "tear", 1)
		_link(enemy, &"swell_worn", "ramen_swell_wear", 1)
		_link(enemy, &"hopped", "ramen_hop", 2)
	elif enemy is DanmujiScript:
		_link(enemy, &"knocked_over", "danmuji_knock")
	elif enemy is UncutRollScript:
		_link(enemy, &"cut_open", "gimbap_break", 2)
	elif enemy is BottleScript:
		_link(enemy, &"knocked_over", "ganjang_knock")
		_link(enemy, &"squirted", "ganjang_squirt", 1)
		_link(enemy, &"empty_hit", "bottle_empty")


## The reactions heard from here. The others are heard through another signal (a kill: died; a knock-over,
## a squirt, a broken line: that enemy's own; hurt_player: his hurt). A hit that kills is only the kill.
func _on_reacted(reaction_id: String, enemy: EnemyBaseScript) -> void:
	match reaction_id:
		ReactionTableScript.REACTION_DAMAGE:
			if enemy.alive:
				_play_from("enemy_hit", enemy)
		ReactionTableScript.REACTION_DETERIORATE:
			if enemy.alive:
				_play_from("deteriorate", enemy)
		ReactionTableScript.REACTION_ABSORB:
			_play_from("absorb", enemy)
		ReactionTableScript.REACTION_SWELL:
			_play_from("swell", enemy)
		ReactionTableScript.REACTION_PIN:
			_play_from("pin", enemy)
		ReactionTableScript.REACTION_SPILL:
			_play_from("spill", enemy)
		ReactionTableScript.REACTION_BOUNCE_OFF, ReactionTableScript.REACTION_BOUNCE_BOOST:
			_play_from("bounce", enemy)


# --- Hazards and objects -----------------------------------------------------------------------------

func _on_struck(x: float, zone: Node, id: String) -> void:
	if is_instance_valid(zone):
		play_at(id, Vector3(x, _pos(zone).y, 0.0))


func _on_feet_stomped(index: int, _crushed: int, feet: WorkerFeetScript) -> void:
	if is_instance_valid(feet) and index < feet.feet.size():
		play_at("feet_stomp", Vector3(feet.foot_x(feet.feet[index]), _pos(feet).y, 0.0))


func _on_item_landed(prop: Node3D) -> void:
	_play_from("falling_land", prop)


func _on_chopped(index: int, line: KimbabLineScript) -> void:
	if is_instance_valid(line):
		play_at("knife_chop", Vector3(line.chop_x(index), line.counter_y, 0.0))


func _hook_usable(object: UsableScript) -> void:
	if object is DispenserScript:
		_link(object, &"poured", "pour_water")
		_link(object, &"no_target", "pour_no_target")
	elif object is HeavyObjectScript:
		_link(object, &"landed", "heavy_drop", 1)
	else:
		object.used_up.connect(_on_used_up)


## The plain usable objects: a water bottle pours, a pot is knocked off its support.
func _on_used_up(object: Node3D) -> void:
	var usable: UsableScript = object as UsableScript
	if usable != null and usable.def != null:
		_play_from("pour_water" if usable.def.is_pour_water() else "heavy_drop", usable)


# --- Menus -------------------------------------------------------------------------------------------

func _hook_menu(menu: Node) -> void:
	menu.connect(&"opened", play.bind("pause_open"))
	menu.connect(&"closed", play.bind("pause_close"))
	menu.connect(&"navigated", play.bind("ui_move"))
	menu.connect(&"confirmed", play.bind("ui_confirm"))
	menu.connect(&"backed", play.bind("ui_back"))


func _on_prompt_answered(do_tutorial: bool) -> void:
	play("ui_confirm" if do_tutorial else "ui_back")


# --- The prologue ------------------------------------------------------------------------------------

## The director is not a node: the map hands it over (before it begins).
func watch_director(director: DirectorScript) -> void:
	_director = director
	director.line_shown.connect(_on_line_shown)
	director.impact_resolved.connect(_on_stab_impact)
	director.restarted.connect(play.bind("pick_lift")) # the opening pick starts to rise
	director.lifted.connect(play.bind("pick_lift").unbind(1))
	director.wiggle_pressed.connect(play.bind("wiggle").unbind(1))
	director.freed.connect(play.bind("wiggle_free"))
	director.eaten.connect(play.bind("eaten"))
	director.mandu_eaten.connect(play.bind("dumpling_stab").unbind(1))
	director.exit_opened.connect(play.bind("exit_open"))


func _on_stab_impact(stab: DirectorScript.Stab, hit: bool) -> void:
	if not hit:
		play("stab_miss")
	else:
		play("stab_big" if stab.big else "stab_small")


## Her line is on the subtitle box: its voice, if it has one, on the Dialogue bus. Any new line stops the
## one before.
func _on_line_shown(key: String, text: String) -> void:
	if audio_manager == null or _director == null or _director.data.lines == null:
		return
	var stream: AudioStream = _director.data.lines.get_reaction_voice(_director.data.reactions.find(text)) \
		if key == "reaction" else _director.data.lines.get_voice(key)
	audio_manager.play_voice(stream)
