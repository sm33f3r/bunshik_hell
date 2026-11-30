extends "res://tests/base_test.gd"
## Task 3c-i-d, fast checks (no physics): every used heavy object is low enough to jump onto, its solid box
## is its size and off until it is used, and none can come to rest in the 정수기's pour zone or the door's zone.

const MapFlowScript := preload("res://maps/layout/map_flow.gd")
const MapLayoutScript := preload("res://maps/layout/map_layout.gd")
const LayoutGeometryScript := preload("res://maps/layout/layout_geometry.gd")
const JumpReachScript := preload("res://maps/layout/jump_reach.gd")
const PrologueDataScript := preload("res://prologue/prologue_data.gd")
const EnvSpecialDefScript := preload("res://systems/env_special_def.gd")
const HeavyObjectScript := preload("res://items/heavy_object.gd")

const IDS: Array[String] = ["ttukbaegi", "pot", "steel_bowl", "ladle", "spoon", "chopsticks"]


func _def(id: String) -> EnvSpecialDefScript:
	return load("res://data/env_specials/heavy_%s.tres" % id) as EnvSpecialDefScript


func _data() -> PrologueDataScript:
	return load("res://data/prologue/prologue.tres") as PrologueDataScript


func _reach() -> JumpReachScript:
	return JumpReachScript.new(load(MapFlowScript.TUNING_PATH), load(MapFlowScript.WHEEL_DEF_PATH), _data().m_per_cm())


func test_every_top_is_within_a_jump_from_the_floor() -> void:
	var reach: JumpReachScript = _reach()
	for id: String in IDS:
		var height: float = _def(id).height_cm * _data().m_per_cm()
		print("      %s: top %.2f m (jump %.2f m, with the safety margin %.2f m)" % [
			id, height, reach.jump_height, reach.max_rise("jump")])
		check(height > 0.0 and height <= reach.max_rise("jump"), "%s: %.2f m" % [id, height])


func test_the_solid_box_is_the_objects_size_and_off_until_used() -> void:
	for id: String in IDS:
		var object: HeavyObjectScript = HeavyObjectScript.new()
		object.setup_drop(_def(id), _data().m_per_cm(), 0.0, 0.0, 0.0)
		var shape: CollisionShape3D = object.get_node("Solid/CollisionShape3D") as CollisionShape3D
		check((shape.shape as BoxShape3D).size.is_equal_approx(object.size_m), id + ": its size")
		check(shape.disabled and not object.is_solid(), id + ": not solid")
		object.free()


## An object rests where it is dropped, or over the middle of the 라면 it pinned (that far further at most:
## half of each width). Neither reaches the pour zone or the door's zone.
func test_no_object_can_rest_in_the_pour_zone_or_the_doors_zone() -> void:
	var layout: MapLayoutScript = load(MapFlowScript.LAYOUT_PATH) as MapLayoutScript
	var d: PrologueDataScript = _data()
	var placed: Array[LayoutGeometryScript.Placed] = LayoutGeometryScript.resolve(layout, _reach(),
		{"left": d.next_table_min_x, "right": d.next_table_max_x, "top": d.next_table_top_y,
		"thickness": d.dims().next_table_thickness_cm * d.m_per_cm()})
	var spout: Resource = layout.find_fixture("water_dispenser_1")
	var door: Resource = layout.find_fixture("kitchen_door")
	var spout_x: float = LayoutGeometryScript.item_x(placed, spout, layout)
	var door_x: float = LayoutGeometryScript.item_x(placed, door, layout)
	var pour_left: float = spout_x - float((spout.get("params") as Dictionary)["pour_zone_width_m"]) * 0.5
	var ramen_w: float = float(load("res://data/enemies/ramen_first.tres").get("width_cm")) * d.m_per_cm()
	for id: String in IDS:
		var x: float = LayoutGeometryScript.item_x(placed, layout.find_fixture("heavy_" + id), layout)
		var width: float = _def(id).width_cm * d.m_per_cm()
		var furthest: float = x + (width + ramen_w) * 0.5 + width * 0.5
		print("      %s: dropped %.2f m from the spout, its right edge gets to %.2f m at most" % [id, x - spout_x, furthest - spout_x])
		check(furthest < pour_left, id + ": short of the pour zone")
		check(furthest < door_x - float(door.get("zone_width_m")) * 0.5, id + ": short of the door's zone")
