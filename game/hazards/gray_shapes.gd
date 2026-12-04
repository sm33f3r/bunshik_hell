extends RefCounted
## Gray-box shapes for the kitchen's hazards (pictures only, never collision): a flat polygon pulled out along z.
## The side view (x right, y up) is what the camera sees, so a profile polygon is a silhouette: the tapered walls
## of a cup, a slipper seen from the side.

const PrologueSetScript := preload("res://prologue/prologue_set.gd")


## The polygon (x, y points, any winding) pulled out `depth` metres along z, centred on z = 0. Flat shaded.
static func prism_mesh(points: PackedVector2Array, depth: float) -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half: float = depth * 0.5
	var tris: PackedInt32Array = Geometry2D.triangulate_polygon(points)
	for i: int in range(0, tris.size(), 3):
		for corner: int in 3:
			var p: Vector2 = points[tris[i + corner]]
			tool.add_vertex(Vector3(p.x, p.y, half))
		for corner: int in range(2, -1, -1):
			var p: Vector2 = points[tris[i + corner]]
			tool.add_vertex(Vector3(p.x, p.y, -half))
	var n: int = points.size()
	for i: int in n:
		var a: Vector2 = points[i]
		var b: Vector2 = points[(i + 1) % n]
		tool.add_vertex(Vector3(a.x, a.y, half))
		tool.add_vertex(Vector3(b.x, b.y, half))
		tool.add_vertex(Vector3(b.x, b.y, -half))
		tool.add_vertex(Vector3(a.x, a.y, half))
		tool.add_vertex(Vector3(b.x, b.y, -half))
		tool.add_vertex(Vector3(a.x, a.y, -half))
	tool.generate_normals()
	return tool.commit()


## A prism as a mesh instance under `parent` (both faces drawn, so the winding does not matter).
static func add_prism(parent: Node3D, mesh_name: String, points: PackedVector2Array, depth: float, color: Color,
		at: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var instance: MeshInstance3D = PrologueSetScript.add_mesh(parent, mesh_name, prism_mesh(points, depth), color, at)
	(instance.material_override as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	return instance


## A translucent unshaded material (steam, glow).
static func glow_material(color: Color, emissive: bool = false) -> StandardMaterial3D:
	var mat: StandardMaterial3D = PrologueSetScript.material(color, 1.5 if emissive else 0.0)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return mat


## An open round wall (a cup's side) from `bottom_radius` to `top_radius`, standing on `at`; drawn from both sides.
static func add_shell(parent: Node3D, mesh_name: String, bottom_radius: float, top_radius: float, height: float,
		color: Color, at: Vector3, closed_bottom: bool = false) -> MeshInstance3D:
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.bottom_radius = bottom_radius
	mesh.top_radius = top_radius
	mesh.height = height
	mesh.cap_top = false
	mesh.cap_bottom = closed_bottom
	var instance: MeshInstance3D = PrologueSetScript.add_mesh(parent, mesh_name, mesh, color, at + Vector3(0.0, height * 0.5, 0.0))
	(instance.material_override as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	return instance


## A round limb from `a` to `b` (in the parent's space): make it once, then place it with set_segment.
static func add_segment(parent: Node3D, mesh_name: String, radius: float, color: Color) -> MeshInstance3D:
	var mesh: CapsuleMesh = CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0 + 1.0
	return PrologueSetScript.add_mesh(parent, mesh_name, mesh, color, Vector3.ZERO)


static func set_segment(segment: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var mesh: CapsuleMesh = segment.mesh as CapsuleMesh
	var length: float = a.distance_to(b)
	mesh.height = length + mesh.radius * 2.0
	var up: Vector3 = (b - a) / length if length > 0.001 else Vector3.UP
	var side: Vector3 = up.cross(Vector3.BACK)
	if side.length() < 0.001:
		side = up.cross(Vector3.RIGHT)
	side = side.normalized()
	segment.transform = Transform3D(Basis(side, up, side.cross(up)), (a + b) * 0.5)


static func add_ball(parent: Node3D, mesh_name: String, size: Vector3, color: Color, at: Vector3) -> MeshInstance3D:
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	var ball: MeshInstance3D = PrologueSetScript.add_mesh(parent, mesh_name, mesh, color, at)
	ball.scale = size
	return ball
