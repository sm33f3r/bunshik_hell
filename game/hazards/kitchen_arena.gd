extends Node3D
## The kitchen arena's own piece (tasks 3c-iii-b1 and b2b-1; ArenaDef): the state of the arena's objects and the picture of something cooking (ArenaCooking; the platforms are
## the layout's). It is built anew with every life, so a new life starts with the flag `burner_blocked` cleared and the spare burner glowing; the tin landing on the spare burner
## sets the flag, once, and puts the glow out. (The tin and the lid themselves go back with the fixtures: SectionBuilder.reset_fixtures.) `set_enabled(false)` holds it still.
## Task 3c-iii-b2b-2: the boss. After the manager's throw lands (once per session, never in a debug start unless --play-emerge) a placeholder cutscene "boss_emerge" plays: input is
## locked, the sauce heaves, a gray-box stand-in rises out of the pan (BossStandIn) with the camera holding on it, then input returns and it stays, solid, in the pan (a death
## rebuilds it there). With GameState.boss_defeated the stand-in is replaced by the defeated placeholder (BossDefeated), whose zone over the spill, armed only then, asks for the
## cutscene "delivery" once: `cutscene_requested("delivery")`; the placeholder locks input, fades to black, shows a card and leaves for the scene the game boots into.
## Task 3c-iii-b2b-3: the cast-iron lid is the pan's cover until the emerge (solid, resting on the pan's two walls); the rising mass pushes it up and it slides off onto the counter, to its place
## in the layout (the lid fixture's home), where it is the ordinary pushable heavy object. It starts there whenever the emerge has already played or is skipped, and a death keeps it there.
## With the stand-in risen, a roll into it takes him inside and out again (BossInside: rolling through it).
## Task 3d-1: the fight's core (BossFight) comes with the stand-in: its 24 teeth are the boss's health, a roll in or a slam knocks one loose, the eyes follow him, and inside he is absorbed in 3 s.
## A death builds the arena anew, and so the fight starts over. At 0 teeth GameState.boss_defeated is set and the defeated picture replaces the stand-in (the loose teeth stay on the counter).
## Task 3d-3b: the special beside the lid (2 나트륨) stuns the boss (BossLid: the lid arcs onto the mass for 4 s, then back home); without a boss in the life the lid is the plain pushable object. And the hidden
## 간장 shelf above the spice shelf: the same 간장 bottle as the dining room's stands on it (this piece makes it, anew with every life) and a slow drip (SoyDrip) falls from it as a clue.
## Task 3d-4b: the kitchen behind the lane (KitchenBackdrop, data/arena/kitchen_backdrop.tres) replaces the empty background; the cheese is shredded mozzarella (CheeseTopping) and the manager has a body.
## Task 3d-4: the cheese order at 50% (BossCheeseOrder, data/arena/cheese_order.tres, cutscene id "cheese_order"): this piece makes it with the stand-in and holds the fight while it plays (`order_freeze`:
## the running attack is cancelled, the waves and the flying rice cakes are cleared, the lid goes home, he is spat out if he was inside, every fight piece is switched off) and the camera (`order_camera`).

const DefScript := preload("res://hazards/arena_def.gd")
const GameStateScript := preload("res://systems/game_state.gd")
const CookingScript := preload("res://hazards/arena_cooking.gd")
const BossScript := preload("res://hazards/boss_stand_in.gd")
const DefeatedScript := preload("res://hazards/boss_defeated.gd")
const CardScript := preload("res://cutscenes/placeholder_card.gd")
const InsideScript := preload("res://hazards/boss_inside.gd")
const FightScript := preload("res://hazards/boss_fight.gd")
const AttacksScript := preload("res://hazards/boss_attacks.gd")
const SpatScript := preload("res://hazards/boss_spat.gd")
const SheetsScript := preload("res://hazards/boss_cheese_sheets.gd")
const SightScript := preload("res://hazards/boss_sight.gd")
const PuddlesScript := preload("res://hazards/boss_puddles.gd")
const WaterCupScript := preload("res://hazards/boss_water_cup.gd")
const LidStunScript := preload("res://hazards/boss_lid.gd")
const SoyDripScript := preload("res://hazards/soy_drip.gd")
const OrderScript := preload("res://hazards/boss_cheese_order.gd")
const BackdropScript := preload("res://hazards/kitchen_backdrop.gd")
const ShellScript := preload("res://hazards/boss_shell.gd")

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
var _inside: InsideScript = null
var _fight: FightScript = null
var _attacks: AttacksScript = null
var _spat: SpatScript = null
## Task 3d-5c: the cheese curtain's sheets and the cheese that sticks to him.
var _sheets: SheetsScript = null
var _sight: SightScript = null
var _puddles: PuddlesScript = null
var _cup: WaterCupScript = null
var _lid: Node3D = null
var _lid_stun: LidStunScript = null
var _drip: SoyDripScript = null
var _order: OrderScript = null
## Task 3d-5a: the cheese shell and the spare burner's re-melt (null without its data, or with --boss-shell=off).
var _shell: ShellScript = null
## Task 3d-4b: the kitchen seen behind the lane (a picture; null without its data).
var _backdrop: BackdropScript = null
## The fight's pieces are held for the cheese order (they stay switched off whatever `set_enabled` says).
var _order_hold: bool = false
var _soy_bottle: Node3D = null
## The lid is the pan's cover (solid on it, or on its way off it) and has not yet arrived on the counter.
var _lid_covering: bool = false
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
	var absorbed: Node3D = _player()
	if absorbed != null and absorbed.has_meta("boss_absorbed"):
		absorbed.remove_meta("boss_absorbed") # the blob took him (task 3d-1): a new life shows him again
		absorbed.visible = true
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
	_build_backdrop()
	_find_lid()
	_build_boss()
	if _emerge_pending():
		_cover_lid()
	_build_soy_shelf()


## The picture of the cooking (null before the section is bound).
func cooking() -> CookingScript:
	return _cooking


func _exit_tree() -> void:
	if is_instance_valid(_soy_bottle):
		_soy_bottle.queue_free() # it stands on the hidden shelf for this life only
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
	if _inside != null:
		_inside.set_enabled(on)
	if _fight != null:
		_fight.set_enabled(on)
	if _attacks != null:
		_attacks.set_enabled(on)
	if _spat != null:
		_spat.set_enabled(on)
	if _sheets != null:
		_sheets.set_enabled(on)
	if _sight != null:
		_sight.set_enabled(on)
	if _puddles != null:
		_puddles.set_enabled(on)
	if _cup != null:
		_cup.set_enabled(on)
	if _lid_stun != null:
		_lid_stun.set_enabled(on)
	if _drip != null:
		_drip.set_enabled(on)
	if _order != null:
		_order.set_enabled(on)
	if _shell != null:
		_shell.set_enabled(on)
	if _backdrop != null:
		_backdrop.set_enabled(on)
	if _order_hold:
		_hold_fight(true)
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


## The attack scheduler (null before the stand-in has risen).
func attacks() -> AttacksScript:
	return _attacks


## The spat 떡 (null before the stand-in has risen).
func spat() -> SpatScript:
	return _spat


## The cheese sheets (null before the stand-in has risen).
func sheets() -> SheetsScript:
	return _sheets


## The fight's core (null before the stand-in has risen; it stays after the boss is beaten, with the loose teeth).
func fight() -> FightScript:
	return _fight


## The boss's sight (the sauce on its eyes; null before the stand-in has risen), the sauce puddles and the water cup (null before they are built, and after the boss is beaten).
func sight() -> SightScript:
	return _sight


func puddles() -> PuddlesScript:
	return _puddles


func water_cup() -> WaterCupScript:
	return _cup


## The cup's span (x of its left and right edge), or INF when there is none: where nothing aims and no puddle lies.
## The lid's steam stun (null before the stand-in has risen), the hidden shelf's 간장 bottle and its drip (null without them).
func lid_stun() -> LidStunScript:
	return _lid_stun


## The cheese order (null before the stand-in has risen, and without its data).
func order() -> OrderScript:
	return _order


## The cheese shell (null before the stand-in has risen, without its data, and with --boss-shell=off).
func shell() -> ShellScript:
	return _shell


## The kitchen behind the arena (null without its data).
func backdrop() -> BackdropScript:
	return _backdrop


func _build_backdrop() -> void:
	if _backdrop != null:
		_backdrop.queue_free()
		_backdrop = null
	if _builder == null or def == null or def.backdrop == null:
		return
	_backdrop = BackdropScript.new()
	_backdrop.name = "Backdrop"
	_backdrop.enabled = enabled
	add_child(_backdrop)
	if not _backdrop.build(_builder, def, def.backdrop):
		_backdrop.queue_free()
		_backdrop = null


func soy_bottle() -> Node3D:
	return _soy_bottle


func soy_drip() -> SoyDripScript:
	return _drip


func cup_span() -> Vector2:
	return _cup.span() if _cup != null and is_instance_valid(_cup) else Vector2(INF, INF)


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
		_make_cup()
		_arm_attacks() # the emerge has played already: its wait starts with the life


## The water cup (task 3d-3a): it stands from the emerge's end on (a death builds a full one), never once the boss is beaten.
func _make_cup() -> void:
	if _cup != null or _builder == null or def == null or def.water_cup == null or _is_defeated():
		return
	_cup = WaterCupScript.new()
	_cup.name = "WaterCup"
	_cup.enabled = enabled
	add_child(_cup)
	if not _cup.build(_builder, def, def.water_cup, _game_state, Callable(self, "fight")):
		_cup.queue_free()
		_cup = null


func _clear_boss() -> void:
	_order_hold = false
	if _order != null:
		_order.queue_free() # (its exit lets go of him and the camera's tilt)
		_order = null
	if _shell != null:
		_shell.queue_free() # (its exit puts the mass upright)
		_shell = null
	_free_inside()
	_free_attacks()
	if _lid_stun != null:
		_lid_stun.queue_free() # (its exit puts the lid back)
		_lid_stun = null
	for node: Node in [_sight, _puddles, _cup]:
		if node != null:
			node.queue_free()
	_sight = null
	_puddles = null
	_cup = null
	if _spat != null:
		_spat.clear_all()
		_spat.queue_free()
		_spat = null
	if _sheets != null:
		_sheets.clear_all()
		_sheets.queue_free()
		_sheets = null
	if _fight != null:
		_fight.queue_free()
		_fight = null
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
		return
	_inside = InsideScript.new()
	_inside.name = "Inside"
	_inside.enabled = enabled
	add_child(_inside)
	if not _inside.build(_builder, def, def.boss, _boss):
		_free_inside()
		return
	_fight = FightScript.new()
	_fight.name = "Fight"
	_fight.enabled = enabled
	if def.boss.cheese_order != null:
		_fight.order_def = def.boss.cheese_order # (a hit that leaves the trigger's teeth asks for the order; --boss-teeth of that or fewer starts in phase 2)
		_fight.order_hook = Callable(self, "_on_order_hit")
	add_child(_fight)
	if not _fight.build(_builder, def, def.boss, _boss, _inside, _game_state):
		_fight.queue_free()
		_fight = null
		return
	_spat = SpatScript.new()
	_spat.name = "Spat"
	_spat.enabled = enabled
	add_child(_spat)
	_spat.build(_boss, _fight, _game_state, float(_builder.get("m_per_cm")))
	_sheets = SheetsScript.new()
	_sheets.name = "CheeseSheets"
	_sheets.enabled = enabled
	add_child(_sheets)
	_sheets.build(_fight, _game_state, float(_builder.get("m_per_cm")), def.boss.body_half_width_m)
	_sight = SightScript.new()
	_sight.name = "Sight"
	_sight.enabled = enabled
	add_child(_sight)
	if _sight.build(_builder, def, def.boss, _boss, _inside, _game_state):
		_fight.sight = _sight
	else:
		_sight.queue_free()
		_sight = null
	_puddles = PuddlesScript.new()
	_puddles.name = "Puddles"
	_puddles.enabled = enabled
	add_child(_puddles)
	_puddles.build(def.boss, _inside, _game_state, float(_builder.get("m_per_cm")))
	_attacks = AttacksScript.new()
	_attacks.name = "Attacks"
	_attacks.enabled = enabled
	add_child(_attacks)
	if not _attacks.build(_builder, def, def.boss, _boss, _inside, _cooking, _game_state, _spat, Callable(self, "lid"), _fight, _sight, _puddles, Callable(self, "cup_span"), _sheets):
		_attacks.queue_free()
		_attacks = null
	_make_lid_stun()
	_make_order()
	_make_shell()


## The lid's steam stun (task 3d-3b): it comes with the stand-in, when the arena has a lid and the stun's data.
func _make_lid_stun() -> void:
	if _lid_stun != null or def.lid_stun == null or not is_instance_valid(_lid) or _boss == null or _fight == null:
		return
	var counter: Object = _builder.call("platform", def.counter_platform_id)
	_lid_stun = LidStunScript.new()
	_lid_stun.name = "LidStun"
	_lid_stun.enabled = enabled
	add_child(_lid_stun)
	if not _lid_stun.build(def.lid_stun, _lid, _boss, _fight, _inside, _game_state, Callable(self, "attacks"), Callable(self, "cup_span"), float(counter.get("left")), float(_builder.get("m_per_cm"))):
		_lid_stun.queue_free()
		_lid_stun = null
		return
	_fight.stun = _lid_stun
	if _attacks != null:
		_attacks.lid_stun = _lid_stun


# --- The cheese order (task 3d-4) -------------------------------------------------------------------------------

## The order's scene comes with the stand-in (when the boss's data has it).
func _make_order() -> void:
	if _order != null or _fight == null or _boss == null or def.boss.cheese_order == null:
		return
	_order = OrderScript.new()
	_order.name = "CheeseOrder"
	_order.enabled = enabled
	add_child(_order)
	if not _order.build(def.boss.cheese_order, def, _builder, _boss, _fight, _game_state, self):
		_order.queue_free()
		_order = null
		_fight.order_hook = Callable() # (nothing to play it: no hit is held back)
		return
	_order.started.connect(_on_order_started)
	_order.finished.connect(_on_order_finished)


# --- The cheese shell (task 3d-5a) -------------------------------------------------------------------------------

## The shell comes with the stand-in when the boss's data has it (and the debug option does not say off). In phase 2 already (a debug start) it starts at once, in the state --boss-shell asks for (MELTED
## without it); else when the cheese order is over.
func _make_shell() -> void:
	if _shell != null or _fight == null or _boss == null or _inside == null or def.boss.shell == null or def.boss.cheese_order == null:
		return
	var attack_arg: String = String(_game_state.get("debug_boss_attack")) if _game_state != null else ""
	var arg: String = def.boss.debug_shell(String(_game_state.get("debug_boss_shell")), attack_arg) if _game_state != null else ""
	if arg == "off":
		return
	_shell = ShellScript.new()
	_shell.name = "CheeseShell"
	_shell.enabled = enabled and not _order_hold
	add_child(_shell)
	if not _shell.build(def.boss.shell, _boss, _fight, _inside, _builder, def, _game_state, Callable(self, "attacks"), Callable(self, "_burner_is_blocked")):
		_shell.queue_free()
		_shell = null
		return
	_fight.shell = _shell
	_shell.cycle.hold_melted = def.boss.holds_melted(attack_arg) # (task 3d-5b: --boss-attack=<cheese attack> keeps the shell MELTED)
	if _fight.is_phase_two():
		_shell.start(arg if ["melted", "hard", "cracked"].has(arg) else "melted")
	else:
		_fight.phase_changed.connect(_on_phase_changed)


func _on_phase_changed(new_phase: int) -> void:
	if _shell != null and new_phase >= 2:
		_shell.start("forming")


func _burner_is_blocked() -> bool:
	return burner_blocked


func _on_order_hit() -> void:
	if _order != null:
		_order.request()


func _on_order_started(id: String) -> void:
	cutscene_requested.emit(id)
	_flow_signal("cutscene_started", [id])


func _on_order_finished(was_skipped: bool) -> void:
	_flow_signal("cutscene_finished", [_order.cutscene_id() if _order != null else "cheese_order", was_skipped])


## The fight is held (`on`) for the order, or goes on. Held: the running attack is cancelled, the waves and the flying rice cakes cleared, the lid goes home, he is spat out of the boss, the mouth opens, and every
## piece of the fight (hits, attacks, the 떡, the sight, the puddles, the cup, the lid's stun, the way in) is switched off, so no timer of the fight runs. Released: they run again and the next attack
## starts `next_attack_s` later.
func order_freeze(on: bool) -> void:
	_order_hold = on
	if on:
		if _attacks != null:
			_attacks.cancel_all()
		if _spat != null:
			_spat.drop_airborne()
		if _sheets != null:
			_sheets.clear_all()
		if _lid_stun != null:
			_lid_stun.send_home()
		if _inside != null:
			_inside.eject()
		if _fight != null:
			_fight.prepare_order()
	_hold_fight(on)
	if not on and _attacks != null and def.boss.cheese_order != null:
		_attacks.set_idle_left(def.boss.cheese_order.next_attack_s)


func _hold_fight(hold: bool) -> void:
	for node: Object in [_fight, _attacks, _spat, _sheets, _sight, _puddles, _cup, _lid_stun, _inside, _shell]:
		if node != null and is_instance_valid(node):
			node.call("set_enabled", enabled and not hold)


## The camera holds on the mass (`on`, gliding at `speed`) or is his again.
func order_camera(on: bool, speed: float = -1.0) -> void:
	if on:
		_hold_camera(speed)
	else:
		_release_camera()


func _free_attacks() -> void:
	if _attacks != null:
		_attacks.cancel_all()
		_attacks.queue_free()
		_attacks = null


## The wait before the first attack starts (the emerge has ended, or there is none in this life).
func _arm_attacks() -> void:
	if _attacks != null:
		_attacks.arm()


func _free_inside() -> void:
	if _inside != null:
		_inside.queue_free()
		_inside = null


## The stand-in is rolled through (null before it has risen or once the boss is beaten).
func inside() -> InsideScript:
	return _inside


# --- The lid (task 3c-iii-b2b-3) --------------------------------------------------------------------------------

## The emerge is still to come in this life: the lid is the pan's cover.
func _emerge_pending() -> bool:
	return _game_state != null and def != null and def.boss != null and not _is_defeated() and not _game_state.boss_emerge_played \
		and (not _game_state.debug_only_start or _game_state.debug_play_emerge)


func _find_lid() -> void:
	_lid = null
	_lid_covering = false
	var fixtures: Dictionary = _builder.get("fixture_nodes")
	var node: Node3D = fixtures.get(def.lid_fixture_id) as Node3D
	if node != null and node.has_method("set_cover"):
		_lid = node
		_lid.call("rest_solid", true) # task 3d-2b: solid and standable wherever it lies (the cover, the slide and the emerge's end keep their own rules)
		_lid.set("use_gate", Callable(self, "_lid_gate")) # task 3d-3b: in the fight the special stuns the boss
		_lid.set("use_hook", Callable(self, "_lid_hook"))


func lid() -> Node3D:
	return _lid


## May the lid be used now? Not in the emerge (and never after the boss is beaten); with the boss up: when the stun says so; with no boss in this life (a debug start): the plain push.
func _lid_gate() -> bool:
	if _is_defeated() or emerging:
		return false
	if _lid_stun != null:
		return _lid_stun.can_use()
	return _boss == null


## The special on the lid (paid for): the steam stun takes it over; false = the plain push.
func _lid_hook(facing: float) -> bool:
	return _lid_stun != null and _lid_stun.start(facing)


## Where the lid rests on the pan: centred between the two walls it rests on, on their tops (its z is its home's).
func lid_pan_position() -> Vector3:
	var left: float = INF
	var right: float = -INF
	var top: float = -INF
	for id: String in def.lid_on_pan_ids:
		var wall: Object = _builder.call("platform", id)
		if wall == null:
			continue
		left = minf(left, float(wall.get("left")))
		right = maxf(right, float(wall.get("right")))
		top = maxf(top, float(wall.get("top")))
	var home: Vector3 = _lid.call("home_position")
	return Vector3((left + right) * 0.5, top, home.z)


## The lid goes on the pan (once; not when it has been pushed already).
func _cover_lid() -> void:
	if not is_instance_valid(_lid) or _lid_covering or int(_lid.get("phase")) != 0 or bool(_lid.get("used")) or def.lid_on_pan_ids.is_empty():
		return
	_lid_covering = true
	_lid.call("set_cover", lid_pan_position())


## The rising mass (u = 0..1) pushes the lid up and off the pan.
func _step_lid(u: float) -> void:
	if not _lid_covering or not is_instance_valid(_lid):
		return
	var boss_def: Object = def.boss
	var s: float = clampf(inverse_lerp(boss_def.lid_push_from_u, boss_def.lid_push_to_u, u), 0.0, 1.0)
	if s <= 0.0:
		return
	if s >= 1.0:
		_end_lid()
		return
	var from: Vector3 = lid_pan_position()
	var to: Vector3 = _lid.call("home_position")
	var e: float = s * s * (3.0 - 2.0 * s)
	var at: Vector3 = from.lerp(to, e)
	at.y += boss_def.lid_lift_cm * float(_builder.get("m_per_cm")) * sin(PI * s)
	_lid.call("slide_to", at, deg_to_rad(boss_def.lid_tilt_deg) * sin(PI * s) * signf(to.x - from.x))


## It has slid off: it lies at its place on the counter, an ordinary heavy object again.
func _end_lid() -> void:
	if _lid_covering and is_instance_valid(_lid):
		_lid.call("reset")
	_lid_covering = false


# --- The hidden 간장 shelf (task 3d-3b) -------------------------------------------------------------------------

## The drip and the bottle of this life: the bottle stands upright with all its squirts (a death builds the arena, and so this, anew).
func _build_soy_shelf() -> void:
	if is_instance_valid(_soy_bottle):
		_soy_bottle.queue_free()
	_soy_bottle = null
	if _drip != null:
		_drip.queue_free()
	_drip = null
	if _builder == null or def == null or not _builder.has_method("platform"):
		return
	var shelf: Object = _builder.call("platform", def.soy_shelf_id)
	var spice: Object = _builder.call("platform", def.shelf_platform_id)
	if shelf == null or spice == null:
		return
	var m: float = float(_builder.get("m_per_cm"))
	if def.soy_drip != null:
		_drip = SoyDripScript.new()
		_drip.name = "SoyDrip"
		_drip.enabled = enabled
		add_child(_drip)
		if not _drip.build(def.soy_drip, float(shelf.get("left")), float(shelf.call("length")), float(shelf.get("top")) - float(shelf.get("thickness")), float(spice.get("top")), m):
			_drip.queue_free()
			_drip = null
	if def.soy_bottle_scene != null:
		_soy_bottle = def.soy_bottle_scene.instantiate() as Node3D
		if _soy_bottle == null:
			return
		_soy_bottle.name = "SoyBottle"
		if "m_per_cm" in _soy_bottle:
			_soy_bottle.set("m_per_cm", m)
		_soy_bottle.set_meta("group", "arena_bottle")
		var at: Vector3 = Vector3(float(shelf.get("left")) + def.soy_bottle_along_m, float(shelf.get("top")), 0.0)
		_soy_bottle.position = at - global_position
		add_child(_soy_bottle)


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
	_cover_lid()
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
	var u: float = (emerge_t - heave) / maxf(total - heave, 0.01)
	if _boss != null:
		_boss.set_rise(u)
	_step_lid(u)
	if emerge_t >= total:
		_finish_emerge()


func _finish_emerge() -> void:
	emerging = false
	if _boss != null:
		_boss.set_rise(1.0)
	_end_lid()
	if _cooking != null:
		_cooking.set_agitation(0.0)
	_make_cup()
	_arm_attacks()
	_show_label(false)
	_release_camera()
	_unlock_player()
	var id: String = def.boss.emerge_cutscene.id if def.boss.emerge_cutscene != null else "boss_emerge"
	_flow_signal("cutscene_finished", [id, false])
	emerge_finished.emit()


## Holds the camera on the mass: the map's camera focus, and a slow follow so it glides there.
func _hold_camera(speed: float = -1.0) -> void:
	_held_map = get_tree().get_first_node_in_group("prologue_map")
	if _held_map != null and _boss != null:
		_held_map.set("camera_focus", _boss.focus())
	var flow: Node = _flow()
	_held_camera = flow.get("camera") if flow != null else null
	if _held_camera != null and _saved_follow_speed < 0.0:
		_saved_follow_speed = float(_held_camera.get("follow_speed"))
		_held_camera.set("follow_speed", speed if speed > 0.0 else def.boss.camera_follow_speed)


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
	_free_inside()
	if _shell != null and is_instance_valid(_shell):
		_shell.clear() # task 3d-5a: nothing of the shell is left
	for node: Object in [_sight, _puddles, _cup]:
		if node != null and is_instance_valid(node):
			node.call("clear") # the eyes clear, the puddles and the cup gone (task 3d-3a)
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
