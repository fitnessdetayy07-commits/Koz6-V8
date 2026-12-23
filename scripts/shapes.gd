extends RefCounted

static var materials := {}

static func mesh(parent: Node, geo: Mesh, pos: Vector3, tint: Color, lit := false) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var key := Vector2i(tint.to_rgba32(),int(lit))
	if not materials.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = tint
		mat.roughness = 1.0
		if lit:
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		materials[key] = mat
	m.mesh = geo
	m.material_override = materials[key]
	m.visibility_range_end = 0 if (geo is BoxMesh and geo.size.x > 100) or (geo is CylinderMesh and geo.bottom_radius > 5) else 115
	m.position = pos
	parent.add_child(m)
	return m

static func cone(parent: Node, pos: Vector3, bottom: float, top: float, h: float, tint: Color, lit := false) -> MeshInstance3D:
	var geo := CylinderMesh.new()
	geo.radial_segments = 7
	geo.rings = 1
	geo.bottom_radius = bottom
	geo.top_radius = top
	geo.height = h
	return mesh(parent, geo, pos, tint, lit)

static func rock(parent: Node, pos: Vector3, size: Vector3, tint: Color) -> MeshInstance3D:
	var geo := SphereMesh.new()
	geo.radial_segments = 7
	geo.rings = 3
	var m := mesh(parent, geo, pos, tint)
	m.scale = size
	return m

static func box(parent: Node, pos: Vector3, size: Vector3, tint: Color) -> MeshInstance3D:
	var geo := BoxMesh.new()
	geo.size = size
	return mesh(parent, geo, pos, tint)

static func collider(parent: Node, pos: Vector3, size: Vector3):
	var c := CollisionShape3D.new()
	var geo := BoxShape3D.new()
	geo.size = size
	c.shape = geo
	c.position = pos
	parent.add_child(c)
