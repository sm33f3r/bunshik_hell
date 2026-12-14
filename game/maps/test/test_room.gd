extends Node3D
## Gray-box test room: places the 떡 at the checkpoint (the start 찜기 on first run)
## and sends him back through the normal death path if he falls out of the world.

const GameStateScript := preload("res://systems/game_state.gd")
const DdeokScript := preload("res://player/ddeok.gd")
const SteamerScript := preload("res://items/steamer.gd")
const SfxRouterScript := preload("res://systems/sfx_router.gd")

## The id this map has in MapCatalog and in the save.
const MAP_ID: String = "test_room"

@export var player: DdeokScript
@export var start_steamer: SteamerScript
## Below this height the 떡 has fallen into the gap.
@export var kill_y: float = -12.0
## Where a new run starts, from the start 찜기's place: on the floor beside it (the 찜기 is solid, and a
## respawn AFTER using one puts him on its lid; this first start is the room's own).
@export var start_offset: Vector3 = Vector3(1.6, 0.5, 0.0)


func _ready() -> void:
	var sfx: SfxRouterScript = SfxRouterScript.new()
	sfx.name = "SfxRouter"
	add_child(sfx)
	var game_state: GameStateScript = get_node_or_null("/root/GameState") as GameStateScript
	if game_state == null or player == null:
		return
	game_state.current_map = MAP_ID
	if game_state.checkpoint_id == "" and start_steamer != null:
		game_state.set_checkpoint(start_steamer.steamer_id, start_position())
	player.global_position = game_state.checkpoint_position


func _physics_process(_delta: float) -> void:
	if player != null and player.global_position.y < kill_y:
		player.kill()


## The room's first respawn point: beside the start 찜기, on the floor.
func start_position() -> Vector3:
	if start_steamer == null:
		return Vector3.ZERO
	return (start_steamer.global_position if start_steamer.is_inside_tree() else start_steamer.position) + start_offset
