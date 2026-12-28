extends "res://tests/physics/cheese_order_base.gd"
## Task 3d-4b (the kitchen background, the bigger manager, the real-looking cheese) in the real arena, real input and NO teleport (cheese_order_base.gd). The shredded mozzarella lies on the mass as shreds when the
## fight resumes; its ONE melt value (BossStandIn.cheese_melt) goes from 0 to 1 in about 12 s of game time, freezes while the game is paused and goes on after it; a death clears all of it (a new life has no cheese and
## the melt at 0); a start with 12 or fewer teeth shows it fully melted. The manager at the end of the camera's tilt: his face is in the middle of the picture, all of it in view, clear of the subtitle and in
## front of the background (which lies entirely behind him); he has his neck, shoulders and apron, blinks, and is gone when the scene is over. The background stands behind the lane with no collider.
## SET-UP POKES (not the thing under test): the scheduler is held passive during the melt, so nothing hurts him for twelve seconds; the autoload's debug option of the teeth is cleared before a death.

const EXPECTED_LINES: int = 4


## Starts the scene from the near rim with `teeth` teeth (a real roll in); true when it has begun. Then the scheduler is held passive again, so no attack lands while the cheese melts.
func start_scene(teeth: int) -> bool:
	await open_arena("", true, teeth)
	if not await to_near_rim():
		return false
	release()
	var began: bool = await roll_into_the_scene(true)
	hold()
	return began


func melt() -> float:
	return float(boss().call("cheese_melt"))


func test_the_melt_goes_from_0_to_1_in_about_12_s_freezes_when_paused_and_a_death_clears_it() -> void:
	check(await start_scene(13), "the scene starts: " + describe())
	await frames(30)
	await tap("ui_accept") # (the skip: this test is about the melt, which starts when the scene ends)
	check(await scene_over(900), "the scene is over")
	var order_def: Resource = load("res://data/arena/cheese_order.tres")
	var seconds: float = float(order_def.get("melt_s"))
	check(melt() < 0.02, "as the fight resumes the cheese is still shreds (melt %.3f)" % melt())
	var topping: Node = boss().call("cheese_topping")
	check(topping != null and bool((topping.call("shreds") as Node3D).visible), "and the shreds show")
	check(float(topping.call("shred_transform", 0).basis.y.length()) > 0.5, "a strip is still a strip (%.2f m long)" % float(topping.call("shred_transform", 0).basis.y.length()))
	var multi_nodes: int = 0
	for node: Node in room.find_children("Shreds", "MultiMeshInstance3D", true, false):
		multi_nodes += 1
	check_eq(multi_nodes, 1, "one MultiMeshInstance3D holds them")
	# 0 to 1 in about 12 s, counted in physics frames.
	var started: int = Engine.get_physics_frames()
	var half_at: int = -1
	var guard: int = 0
	var last: float = melt()
	var monotonic: bool = true
	while melt() < 1.0 and guard < 1100:
		guard += 1
		await tree.physics_frame
		if melt() < last - 0.0001:
			monotonic = false
		last = melt()
		if half_at < 0 and melt() >= 0.5:
			half_at = Engine.get_physics_frames() - started
			# Paused: the value holds, and goes on after.
			var held: float = melt()
			tree.paused = true
			await frames(60)
			check_eq(melt(), held, "paused: the melt holds for a second")
			tree.paused = false
			await frames(10)
			check(melt() > held, "and goes on when the game does")
			started += 60 # (the 60 paused frames are not melt time)
	var took: float = float(Engine.get_physics_frames() - started) / 60.0
	check(guard < 1100, "it reaches 1")
	check(monotonic, "it only rises")
	check(absf(took - seconds) <= 0.5, "from 0 to 1 in %.2f s of game time (the data's %.1f s)" % [took, seconds])
	check(half_at > 0 and absf(float(half_at) / 60.0 - seconds * 0.5) <= 0.5, "half way at about half the time (%.2f s)" % (float(half_at) / 60.0))
	check(not bool(boss().call("is_cheese_melting")), "and it stops")
	for skin: Dictionary in topping.call("skins"):
		check((skin["node"] as Node3D).visible, "the glossy skin shows")
	check(float(topping.call("shred_transform", 0).basis.y.length()) < 0.05, "and the strips have sunk into it")
	# A death clears all of it.
	gs.set("debug_boss_teeth", -1)
	await kill_him()
	check_eq(teeth_left(), 24, "a new life: 24 teeth")
	check(boss().call("cheese_topping") == null, "no cheese on the new mass")
	check_eq(melt(), 0.0, "the melt is 0")
	check(not bool(boss().call("is_cheese_melting")), "and not running")
	check_eq(room.find_children("Shreds", "MultiMeshInstance3D", true, false).size(), 0, "no shreds anywhere")
	check(boss().call("drips").is_empty() and (boss().call("held_teeth") as Array).is_empty(), "no drips and no strings on the teeth")


func test_a_start_with_12_teeth_shows_the_cheese_fully_melted() -> void:
	await open_arena("", true, 12)
	check_eq(melt(), 1.0, "the melt is 1")
	check_eq(float(boss().call("cheese_cover")), 1.0, "all poured")
	var topping: Node = boss().call("cheese_topping")
	check(topping != null, "the cheese is there")
	for skin: Dictionary in topping.call("skins"):
		check((skin["node"] as Node3D).visible, "the skin shows")
	check(float(topping.call("shred_transform", 0).basis.y.length()) < 0.05, "the strips are gone into it")
	var drips_shown: int = 0
	for drip: Dictionary in boss().call("drips"):
		if (drip["pivot"] as Node3D).visible:
			drips_shown += 1
	check(drips_shown >= 3, "with its drips (%d)" % drips_shown)
	check(not bool(boss().call("is_cheese_melting")), "nothing is melting any more")
	await frames(120)
	check_eq(melt(), 1.0, "and it stays")


func test_the_manager_fills_the_picture_at_the_end_of_the_tilt_in_front_of_the_background() -> void:
	check(await start_scene(13), "the scene starts: " + describe())
	check(await until(part_is("lines"), 400), "the camera has tilted up: " + order_part())
	await frames(50)
	var o: Node = order()
	var face: Node3D = o.call("face")
	check(face != null and face.visible, "he is there")
	var cam: Camera3D = tree.root.get_viewport().get_camera_3d()
	var view: Vector2 = tree.root.get_viewport().get_visible_rect().size
	var radii: Vector3 = face.call("head_radii")
	var order_def: Resource = load("res://data/arena/cheese_order.tres")
	check(absf(radii.y * 2.0 - 24.0 * float(order_def.get("head_scale")) * 0.1745) < 0.01, "the head is 3 times its size: %.2f m high" % (radii.y * 2.0))
	var centre: Vector2 = cam.unproject_position(face.global_position)
	check(absf(centre.x - view.x * 0.5) < view.x * 0.06 and absf(centre.y - view.y * 0.5) < view.y * 0.06, "his face is in the middle of the picture: (%.0f, %.0f) of (%.0f, %.0f)" % [centre.x, centre.y, view.x, view.y])
	var low: float = 0.0
	var high: float = view.y
	var left: float = view.x
	var right: float = 0.0
	for dx: float in [-1.0, 0.0, 1.0]:
		for dy: float in [-1.0, 0.0, 1.0]:
			var p: Vector2 = cam.unproject_position(face.global_position + Vector3(dx * radii.x, dy * radii.y, radii.z * 0.5))
			low = maxf(low, p.y)
			high = minf(high, p.y)
			left = minf(left, p.x)
			right = maxf(right, p.x)
	check(high >= 0.0 and low <= view.y and left >= 0.0 and right <= view.x, "all of his head is in view (x %.0f..%.0f, y %.0f..%.0f of %.0fx%.0f)" % [left, right, high, low, view.x, view.y])
	var label: Label = o.get("_subtitle_label") as Label
	check(label != null, "the subtitle shows")
	if label != null:
		var subtitle_top: float = label.position.y / 1080.0 * view.y
		var chin: Vector3 = face.global_position + Vector3(0.0, -radii.y * 1.2, radii.z * 0.4)
		check(cam.unproject_position(chin).y < subtitle_top, "and the chin is clear of the subtitle (%.0f < %.0f)" % [cam.unproject_position(chin).y, subtitle_top])
	# In front of the background, which lies entirely behind him.
	var backdrop: Node = arena().call("backdrop")
	check(backdrop != null, "the arena has its background")
	var cut: int = 0
	var bounds: AABB = AABB()
	var first: bool = true
	for holder: Node in face.get_children():
		var stack: Array[Node] = [holder]
		while not stack.is_empty():
			var node: Node = stack.pop_back()
			stack.append_array(node.get_children())
			var mesh: MeshInstance3D = node as MeshInstance3D
			if mesh != null and mesh.visible:
				var box: AABB = mesh.global_transform * mesh.get_aabb()
				bounds = box if first else bounds.merge(box)
				first = false
	for piece: Node in backdrop.get_children():
		var mesh: MeshInstance3D = piece as MeshInstance3D
		if mesh != null and not mesh.has_meta("sealing") and (mesh.global_transform * mesh.get_aabb()).grow(0.3).intersects(bounds):
			cut += 1
			print("   background piece in his way: ", piece.name)
	check_eq(cut, 0, "no piece of the background touches him, head or body (his box %s)" % str(bounds))
	check(float(backdrop.call("nearest_z")) < -3.4, "and all of it is behind the lane")
	check(bounds.end.z < -3.4 and bounds.position.z > float(backdrop.call("wall_front_z")) + 5.0, "he stands between the lane and the wall")
	# The body, the neck and the apron; the fleshy shapes.
	for kind: String in ["neck", "shoulders", "belly", "apron", "strap", "chin", "eye_bag", "sweat", "lid"]:
		check((face.call("parts_of", kind) as Array).size() >= 1, "he has a %s" % kind)
	check((face.call("parts_of", "sweat") as Array).size() >= 5, "a sweaty shine")
	check(float(face.call("lowest_y")) < -radii.y * 2.0, "the body reaches well under the head (%.1f m)" % float(face.call("lowest_y")))
	# He blinks.
	var blinked: bool = false
	var guard: int = 0
	while order_part() == "lines" and guard < 900 and not blinked:
		guard += 1
		await tree.physics_frame
		blinked = float(face.call("blink_amount")) > 0.6
	check(blinked or int(face.call("blink_count")) > 0, "he blinks while he talks")
	# Only during the scene.
	check(await scene_over(2400), "the scene ends")
	check(not face.visible or not is_instance_valid(face), "and he is gone")


func test_the_background_is_a_picture_behind_the_lane_with_no_collider_in_the_real_arena() -> void:
	await open_arena("", true)
	var backdrop: Node = arena().call("backdrop")
	check(backdrop != null, "the arena has its background")
	var bodies: int = 0
	var texts: int = 0
	var nodes: Array[Node] = [backdrop]
	while not nodes.is_empty():
		var node: Node = nodes.pop_back()
		if node is CollisionObject3D or node is CollisionShape3D:
			bodies += 1
		if node is Label3D or node is Sprite3D or node is Decal:
			texts += 1
		nodes.append_array(node.get_children())
	check_eq(bodies, 0, "no collider")
	check_eq(texts, 0, "no text")
	check(float(backdrop.call("nearest_z")) < -3.4, "all of it behind the lane")
	check(player.global_position.z > -0.01 and absf(player.global_position.z) < 0.5, "he is on the lane, in front of it")
