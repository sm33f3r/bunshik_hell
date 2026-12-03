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
