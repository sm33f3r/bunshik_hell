extends Node3D
## The kitchen arena's own piece (tasks 3c-iii-b1 and b2b-1; ArenaDef): the state of the arena's objects and the picture of something cooking (ArenaCooking; the platforms are
## the layout's). It is built anew with every life, so a new life starts with the flag `burner_blocked` cleared and the spare burner glowing; the tin landing on the spare burner
## sets the flag, once, and puts the glow out. (The tin and the lid themselves go back with the fixtures: SectionBuilder.reset_fixtures.) `set_enabled(false)` holds it still.
## Task 3c-iii-b2b-2: the boss. After the manager's throw lands (once per session, never in a debug start unless --play-emerge) a placeholder cutscene "boss_emerge" plays: input is
## locked, the sauce heaves, a gray-box stand-in rises out of the pan (BossStandIn) with the camera holding on it, then input returns and it stays, solid, in the pan (a death
## rebuilds it there). With GameState.boss_defeated the stand-in is replaced by the defeated placeholder (BossDefeated), whose zone over the spill, armed only then, asks for the
## cutscene "delivery" once: `cutscene_requested("delivery")`; the placeholder locks input, fades to black, shows a card and leaves for the scene the game boots into.

const DefScript := preload("res://hazards/arena_def.gd")
const GameStateScript := preload("res://systems/game_state.gd")
const CookingScript := preload("res://hazards/arena_cooking.gd")
const BossScript := preload("res://hazards/boss_stand_in.gd")
const DefeatedScript := preload("res://hazards/boss_defeated.gd")
const CardScript := preload("res://cutscenes/placeholder_card.gd")

## A cutscene is asked for by its data id ("boss_emerge", "delivery"). A real cutscene listens for this and sets `placeholder_cutscenes` false.
signal cutscene_requested(cutscene_id: String)
## The emerge is over (input is back) / the delivery card is over (the game is leaving for `scene_path`).
signal emerge_finished
signal card_finished(scene_path: String)

@export var def: DefScript

var enabled: bool = true
## The tin landed on the burner in this life.
var burner_blocked: bool = false

## true = this piece plays the placeholders itself; a real cutscene system sets it false and answers `cutscene_requested`.
var placeholder_cutscenes: bool = true
## Where the delivery card leaves for: called with the scene path. Default: reset the session and change to that scene. Tests put their own.
var leave: Callable = Callable()
## The emerge is running, and the seconds it has run.
var emerging: bool = false
var emerge_t: float = 0.0

var _game_state: GameStateScript
var _tin: Node = null
var _cooking: CookingScript = null
var _builder: Node = null
var _boss: BossScript = null
var _defeated: DefeatedScript = null
var _hand: Node = null
var _card: CardScript = null
var _locked: Node3D = null
var _label_layer: CanvasLayer = null
var _saved_follow_speed: float = -1.0
var _held_camera: Node = null
var _held_map: Node = null


func _ready() -> void:
	add_to_group("hazards")
	add_to_group("kitchen_arena")


## Called by the section builder once the section is out: a new life, so the flag is cleared and the tin is watched.
func bind_section(builder: Node, _section_id: String, _life: int) -> void:
	if def == null:
		return
	_game_state = builder.get("game_state") as GameStateScript
	burner_blocked = false
	if _game_state != null:
		_game_state.set_flag(def.blocked_flag, false)
	var fixtures: Dictionary = builder.get("fixture_nodes")
	_tin = fixtures.get(def.tin_fixture_id) as Node
	if _tin != null and not _tin.is_connected("landed", _on_tin_landed):
		_tin.connect("landed", _on_tin_landed)
	if _cooking != null:
		_cooking.queue_free()
		_cooking = null
	if builder.has_method("platform"):
		_cooking = CookingScript.new()
		_cooking.name = "Cooking"
		_cooking.def = def
		_cooking.enabled = enabled
		add_child(_cooking)
		_cooking.build(builder)
	_builder = builder
	_build_boss()


## The picture of the cooking (null before the section is bound).
func cooking() -> CookingScript:
	return _cooking


func _exit_tree() -> void:
	if is_instance_valid(_tin) and _tin.is_connected("landed", _on_tin_landed):
		_tin.disconnect("landed", _on_tin_landed)
	if is_instance_valid(_hand) and _hand.is_connected("landed", _on_hand_landed):
		_hand.disconnect("landed", _on_hand_landed)
	_release_camera()
	_unlock_player()


## Switched off, nothing is set: the world holds still.
func set_enabled(on: bool) -> void:
	enabled = on
	if _cooking != null:
		_cooking.set_enabled(on)
	if _boss != null:
		_boss.set_enabled(on)
	if _defeated != null:
		_defeated.set_enabled(on)
	if _card != null:
		_card.set_physics_process(on)


func _on_tin_landed(_pinned: Node3D) -> void:
	if not enabled or burner_blocked:
		return
	burner_blocked = true
	if _cooking != null:
		_cooking.set_spare_lit(false)
	if _game_state != null and not _game_state.has_flag(def.blocked_flag):
		_game_state.set_flag(def.blocked_flag, true)


# --- The boss (task 3c-iii-b2b-2) -------------------------------------------------------------------------------

## The stand-in (null before it has risen) and the defeated placeholder (null before the section is bound).
func boss() -> BossScript:
	return _boss


func defeated() -> DefeatedScript:
	return _defeated


func label_text() -> String:
	if _label_layer == null or not _label_layer.visible:
		return ""
	return (_label_layer.get_child(0) as Label).text


func card() -> CardScript:
	return _card


## Builds what this life shows of the boss: the defeated placeholder's zone always (its picture only once the boss is beaten), the stand-in if it has risen already.
func _build_boss() -> void:
	if _builder == null or def == null or def.boss == null or _cooking == null:
		return
	_clear_boss()
	_defeated = DefeatedScript.new()
	_defeated.name = "Defeated"
	_defeated.enabled = enabled
	add_child(_defeated)
	if not _defeated.build(_builder, def, def.boss, _game_state):
		return
	_defeated.triggered.connect(_on_spill_entered)
	_defeated.show_defeat(_is_defeated())
	if not _is_defeated() and _game_state != null and _game_state.boss_emerge_played:
		_make_stand_in()
		_boss.set_rise(1.0)


func _clear_boss() -> void:
	if _boss != null:
		_boss.queue_free()
		_boss = null
	if _defeated != null:
		_defeated.queue_free()
		_defeated = null


func _make_stand_in() -> void:
	if _boss != null:
		return
	_boss = BossScript.new()
	_boss.name = "StandIn"
	_boss.enabled = enabled
	add_child(_boss)
	if not _boss.build(_builder, def, def.boss):
		_boss.queue_free()
		_boss = null


func _is_defeated() -> bool:
	return _game_state != null and _game_state.boss_defeated


func _player() -> Node3D:
	return get_tree().get_first_node_in_group("player") as Node3D if is_inside_tree() else null


func _flow() -> Node:
	return _builder.get_parent() if _builder != null else null


func _physics_process(delta: float) -> void:
	if not enabled or def == null or def.boss == null or _builder == null or _game_state == null:
		return
	_watch_hand()
	if emerging:
		_step_emerge(delta)
		return
	if _defeated != null and _defeated.showing() != _is_defeated():
		_show_defeat_now()
	if _game_state.debug_play_emerge and not _game_state.boss_emerge_played and not _is_defeated() and _player_in_arena():
		_start_emerge()


## The throw's hand is rebuilt with each life: listen to whichever one stands now.
func _watch_hand() -> void:
	if is_instance_valid(_hand):
		return
	_hand = get_tree().get_first_node_in_group("manager_hand")
	if _hand != null and _hand.has_signal("landed") and not _hand.is_connected("landed", _on_hand_landed):
		_hand.connect("landed", _on_hand_landed)


func _player_in_arena() -> bool:
	var body: Node3D = _player()
	var lane: Object = _builder.call("platform", def.floor_platform_id) if _builder.has_method("platform") else null
	if body == null or lane == null:
		return false
	return bool(body.get("grounded")) and body.get("held_by") == null and not bool(body.get("controlled")) and String(body.call("state_name")) != "dead" \
		and body.global_position.x > float(lane.get("left")) and body.global_position.x < float(lane.get("right"))


## The manager's throw has landed him: the emerge follows, once per session, unless this is a debug start (--play-emerge asks for it there too).
func _on_hand_landed() -> void:
	if not enabled or emerging or _game_state == null or def == null or def.boss == null:
		return
	if _game_state.boss_emerge_played or _is_defeated():
		return
	if _game_state.debug_only_start and not _game_state.debug_play_emerge:
		return
	_start_emerge()


func _start_emerge() -> void:
	var body: Node3D = _player()
	if body == null or emerging or def.boss == null:
		return
	_game_state.boss_emerge_played = true # at the start: a death in the middle of it never plays it again
	_game_state.debug_play_emerge = false
	_make_stand_in()
	if _boss == null:
		return
	_boss.set_rise(0.0)
	emerging = true
	emerge_t = 0.0
	body.call("set_controlled", true)
	_locked = body
	_hold_camera()
	_show_label(true)
	var id: String = def.boss.emerge_cutscene.id if def.boss.emerge_cutscene != null else "boss_emerge"
	cutscene_requested.emit(id)
	_flow_signal("cutscene_started", [id])


func _step_emerge(delta: float) -> void:
	if is_instance_valid(_locked) and String(_locked.call("state_name")) == "dead":
		_finish_emerge() # he died in the middle of it (nothing here hurts him, but a locked body would never get up): input is released, the stand-in stays up
		return
	var boss_def: Object = def.boss
	emerge_t += delta
	var total: float = boss_def.emerge_cutscene.duration_s if boss_def.emerge_cutscene != null else 4.0
	var heave: float = minf(boss_def.heave_s, total)
	var m: float = float(_builder.get("m_per_cm"))
	if _cooking != null:
		_cooking.set_agitation(clampf(emerge_t / maxf(heave, 0.01), 0.0, 1.0), boss_def.bubble_speedup, boss_def.heave_cm * m, boss_def.heave_hz)
	if _boss != null:
		_boss.set_rise((emerge_t - heave) / maxf(total - heave, 0.01))
	if emerge_t >= total:
		_finish_emerge()


func _finish_emerge() -> void:
	emerging = false
	if _boss != null:
		_boss.set_rise(1.0)
	if _cooking != null:
		_cooking.set_agitation(0.0)
	_show_label(false)
	_release_camera()
	_unlock_player()
	var id: String = def.boss.emerge_cutscene.id if def.boss.emerge_cutscene != null else "boss_emerge"
	_flow_signal("cutscene_finished", [id, false])
	emerge_finished.emit()


## Holds the camera on the mass: the map's camera focus, and a slow follow so it glides there.
func _hold_camera() -> void:
	_held_map = get_tree().get_first_node_in_group("prologue_map")
	if _held_map != null and _boss != null:
		_held_map.set("camera_focus", _boss.focus())
	var flow: Node = _flow()
	_held_camera = flow.get("camera") if flow != null else null
	if _held_camera != null and _saved_follow_speed < 0.0:
		_saved_follow_speed = float(_held_camera.get("follow_speed"))
		_held_camera.set("follow_speed", def.boss.camera_follow_speed)


func _release_camera() -> void:
	if is_instance_valid(_held_map):
		_held_map.set("camera_focus", null)
	if _saved_follow_speed >= 0.0 and is_instance_valid(_held_camera):
		_held_camera.set("follow_speed", _saved_follow_speed)
	_saved_follow_speed = -1.0
	_held_map = null
	_held_camera = null


## Gives him his input back, if he is still locked by this piece (a death has freed him already).
func _unlock_player() -> void:
	var body: Node3D = _locked
	_locked = null
	if is_instance_valid(body) and bool(body.get("controlled")) and body.get("held_by") == null:
		if String(body.call("state_name")) == "dead":
			body.set("controlled", false) # (set_controlled would stand him up as falling: he is dead and his death must run its course)
		else:
			body.call("set_controlled", false)


func _show_label(on: bool) -> void:
	if on and _label_layer == null:
		_label_layer = CanvasLayer.new()
		_label_layer.name = "EmergeLabel"
		_label_layer.layer = 20
		var label: Label = Label.new()
		label.text = def.boss.emerge_cutscene.placeholder_label if def.boss.emerge_cutscene != null else ""
		label.add_theme_font_size_override("font_size", def.boss.label_font_size)
		label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 1))
		label.add_theme_constant_override("shadow_offset_x", 2)
		label.add_theme_constant_override("shadow_offset_y", 2)
		label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		label.grow_horizontal = Control.GROW_DIRECTION_BOTH
		label.position.y = 60.0
		_label_layer.add_child(label)
		add_child(_label_layer)
	if _label_layer != null:
		_label_layer.visible = on


func _flow_signal(signal_name: String, args: Array) -> void:
	var flow: Node = _flow()
	if flow != null and flow.has_signal(signal_name):
		flow.callv("emit_signal", [signal_name] + args)


## The boss is beaten while the arena stands: the stand-in goes and the defeated picture shows.
func _show_defeat_now() -> void:
	if _boss != null:
		_boss.queue_free()
		_boss = null
	_defeated.show_defeat(_is_defeated())


## He walked into the spill: the delivery cutscene is asked for, once. The placeholder locks him, fades to black, shows its card and leaves.
func _on_spill_entered() -> void:
	if def == null or def.boss == null:
		return
	var cutscene: Resource = def.boss.delivery_cutscene
	var id: String = cutscene.id if cutscene != null else "delivery"
	cutscene_requested.emit(id)
	_flow_signal("cutscene_started", [id])
	if not placeholder_cutscenes:
		return
	var body: Node3D = _player()
	if body != null:
		body.call("set_controlled", true)
		_locked = body
	_card = CardScript.new()
	_card.name = "DeliveryCard"
	add_child(_card)
	var path: String = def.boss.delivery_scene_path
	if path == "":
		path = String(ProjectSettings.get_setting("application/run/main_scene", ""))
	_card.start(cutscene, def.boss.card_fade_s, def.boss.card_font_size, path, Callable(self, "_on_card_done"))
	_card.set_physics_process(enabled)


func _on_card_done(scene_path: String) -> void:
	card_finished.emit(scene_path)
	if leave.is_valid():
		leave.call(scene_path)
	else:
		_leave_to_boot(scene_path)


## There is no title screen yet: the game goes back to the scene it boots into, with a new session (the save is untouched).
func _leave_to_boot(scene_path: String) -> void:
	if _game_state != null:
		_game_state.reset()
	if scene_path != "" and is_inside_tree():
		get_tree().change_scene_to_file(scene_path)
