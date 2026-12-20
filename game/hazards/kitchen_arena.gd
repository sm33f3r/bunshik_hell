extends Node3D
## The kitchen arena's own piece (task 3c-iii-b1; ArenaDef): nothing of the picture (the platforms are the layout's), only the state of the
## arena's objects. It is built anew with every life, so a new life starts with the flag `burner_blocked` cleared; the tin landing on the burner
## sets it, once. (The tin and the lid themselves go back with the fixtures: SectionBuilder.reset_fixtures.) `set_enabled(false)` holds it still.

const DefScript := preload("res://hazards/arena_def.gd")
const GameStateScript := preload("res://systems/game_state.gd")

@export var def: DefScript

var enabled: bool = true
## The tin landed on the burner in this life.
var burner_blocked: bool = false

var _game_state: GameStateScript
var _tin: Node = null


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


func _exit_tree() -> void:
	if is_instance_valid(_tin) and _tin.is_connected("landed", _on_tin_landed):
		_tin.disconnect("landed", _on_tin_landed)


## Switched off, nothing is set: the world holds still.
func set_enabled(on: bool) -> void:
	enabled = on


func _on_tin_landed(_pinned: Node3D) -> void:
	if not enabled or burner_blocked:
		return
	burner_blocked = true
	if _game_state != null and not _game_state.has_flag(def.blocked_flag):
		_game_state.set_flag(def.blocked_flag, true)
