extends "res://enemies/enemy_base.gd"
## A part of a tippable pot of the K3 range that takes attacks from the reaction table (like the stove knob): the pot's ear
## HANDLES (material "pot_handle": a SLAM tips it) and the SIDE slabs against its walls (material "pot_side": a ROLL into it
## tips it). Everything else is absorbed, so he can stand on a handle. Solid, harmless, never wears out. The pot decides whether
## it tips (it must be boiling, upright and tippable; a slam must land at the handle). Data: data/props/pot_handle.tres,
## pot_side.tres.


## "handle" or "side".
var kind: String = "handle"
## The pot it belongs to (a hazards/stove_pot.gd).
var pot: Node3D
## Hits it took that the pot turned into a tip, and hits the pot refused (tests).
var tips: int = 0
var refused: int = 0


## `size` is the solid box; the origin (feet) is the middle of its bottom face.
func configure(p_kind: String, p_pot: Node3D, p_def: Resource, size: Vector3, _color: Color = Color.WHITE) -> void:
	kind = p_kind
	pot = p_pot
	def = p_def as EnemyDefScript
	gravity = 0.0
	body_height = size.y
	var shape_node: CollisionShape3D = CollisionShape3D.new()
	shape_node.name = "CollisionShape3D"
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape_node.shape = box
	shape_node.position = Vector3(0.0, size.y * 0.5, 0.0)
	add_child(shape_node)
	_visual = Node3D.new() # the pot's own picture draws the part: nothing more to see
	_visual.name = "Visual"
	add_child(_visual)
	setup()


func is_harmless() -> bool:
	return true


func debug_defeat() -> void:
	pass # a prop: "defeat all enemies" leaves it alone


func _on_ready() -> void:
	collision_layer = Layers.ENEMY | Layers.WORLD


func _on_reset() -> void:
	collision_layer = Layers.ENEMY | Layers.WORLD


## The table said knock_over (a slam on a handle, a roll into a side): the pot tips if it can. It is never "knocked over" itself.
func _handle_knock_over(_hit_dir: float) -> bool:
	if pot != null and pot.has_method("tip_by"):
		if bool(pot.call("tip_by", kind)):
			tips += 1
			_play_slurp()
		else:
			refused += 1
	return true


## The pot has tipped (or got up again): no longer a thing to hit or stand on.
func set_active(on: bool) -> void:
	collision_layer = (Layers.ENEMY | Layers.WORLD) if on else 0
	visible = on
