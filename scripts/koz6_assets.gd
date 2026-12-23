extends Node3D
## Attach to a dedicated visual slot. Physics stays on the gameplay owner.
const PAIRS := {
	"wall_solid": [preload("res://art/buildings/wall_solid.glb"), preload("res://art/buildings/wall_solid_far.glb")],
	"wall_broken": [preload("res://art/buildings/wall_broken.glb"), preload("res://art/buildings/wall_broken_far.glb")],
	"wall_doorway": [preload("res://art/buildings/wall_doorway.glb"), preload("res://art/buildings/wall_doorway_far.glb")],
	"wall_window": [preload("res://art/buildings/wall_window.glb"), preload("res://art/buildings/wall_window_far.glb")],
	"crate_supply": [preload("res://art/props/crate_supply.glb"), preload("res://art/props/crate_supply_far.glb")],
	"stove_camp": [preload("res://art/props/stove_camp.glb"), preload("res://art/props/stove_camp_far.glb")]
}
const LEAF = [preload("res://art/buildings/door_leaf.glb"),preload("res://art/buildings/door_leaf_far.glb")]
const V6 := {"panel":"wall_solid","door":"wall_doorway","window":"wall_window","wall":"wall_solid","chest":"crate_supply"}
const FIT := Vector3(2.0, 2.68/2.6, 1.0)

static func mount(host: Node3D, key: String, physics := true, fit := Vector3.ONE, slot := "K6Model") -> Node3D:
	if (not PAIRS.has(key) and key!="door_leaf") or host.has_node(NodePath(slot)):
		push_error("Koz6 asset or slot invalid: " + key + "/" + slot)
		return null
	var group := Node3D.new()
	group.name = slot
	group.scale = fit
	host.add_child(group)
	var hinge: Node3D
	if key == "crate_supply":
		hinge = Node3D.new()
		hinge.name = "Hinge"
		group.add_child(hinge)
		hinge.position = Vector3(0,.574,-.393)
	for i in 2:
		var packed: PackedScene = LEAF[i] if key=="door_leaf" else PAIRS[key][i]
		var model := packed.instantiate() as Node3D
		model.name = "Detail" if i == 0 else "Distant"
		group.add_child(model)
		var pieces := model.find_children("*","MeshInstance3D",true,false)
		if model is MeshInstance3D:
			pieces.append(model)
		for item in pieces:
			var mesh := item as MeshInstance3D
			_surface(mesh,key.begins_with("wall"),key=="crate_supply")
			if hinge:
				var lid := String(mesh.name) == "Lid"
				mesh.reparent(hinge if lid else group, false)
				if lid:
					mesh.position -= hinge.position
				mesh.name = ("Lid" if lid else "Chest") + ("" if i == 0 else "Far")
			# Use the rendering server's distance tests, also for split viewports.
			var cutoff := 24.0 if key.begins_with("wall") or key=="door_leaf" else 14.0
			mesh.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			if i == 0:
				mesh.visibility_range_end = cutoff
			else:
				mesh.visibility_range_begin = cutoff
		if hinge:
			model.free()
	if physics:
		var body := host as StaticBody3D
		if body == null:
			body = StaticBody3D.new()
			body.name = "K6Body"
			host.add_child(body)
		_colliders(body,key,fit)
	return group

static func _box(body: StaticBody3D, fit: Vector3, center: Vector3, size: Vector3) -> void:
	var c := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size * fit
	c.shape = shape
	c.position = center * fit
	c.name = "K6Shape%d" % body.get_child_count()
	body.add_child(c)

static func _colliders(body: StaticBody3D, key: String, fit: Vector3) -> void:
	match key:
		"wall_solid":
			_box(body,fit,Vector3(0,1.3,0),Vector3(2,2.6,.22))
		"wall_broken":
			_box(body,fit,Vector3(-.54,1.3,0),Vector3(.92,2.6,.22))
			_box(body,fit,Vector3(.46,.32,0),Vector3(1.08,.64,.17))
			_box(body,fit,Vector3(.297,1.54,-.025),Vector3(.073,1.8,.11))
			_box(body,fit,Vector3(.84,1.04,0),Vector3(.32,.8,.16))
			_box(body,fit,Vector3(.13,2.33,0),Vector3(.42,.54,.16))
			_box(body,fit,Vector3(.41,2.52,0),Vector3(.26,.16,.2))
			_box(body,fit,Vector3(.13,1.66,-.06),Vector3(.59,.07,.07))
		"wall_doorway","wall_window":
			var window := key == "wall_window"
			var half_width := .56 if window else .37
			var top := 2.076 if window else 2.084
			for side in [-1,1]:
				_box(body,fit,Vector3(side*(1+half_width)/2,1.3,0),Vector3(1-half_width,2.6,.22))
			_box(body,fit,Vector3(0,(top+2.6)/2,0),Vector3(2*half_width,2.6-top,.22))
			if window:
				_box(body,fit,Vector3(0,.478,0),Vector3(1.12,.956,.22))
				_box(body,fit,Vector3(0,1.516,0),Vector3(.052,1.12,.052))
		"crate_supply":
			_box(body,fit,Vector3(0,.355,0),Vector3(1.05,.71,.74))
		"stove_camp":
			_box(body,fit,Vector3(0,.35,-.03),Vector3(.62,.70,.61))
			_box(body,fit,Vector3(-.072,.87,-.211),Vector3(.16,.346,.16))


const SURFACE = preload("res://shaders/k8_surface.gdshader")
const SETS = [
	[preload("res://art/k8/rough_wood_Diffuse_2k.jpg"), preload("res://art/k8/rough_wood_nor_gl_2k.jpg"), preload("res://art/k8/rough_wood_Rough_2k.jpg")],
	[preload("res://art/k8/rust_coarse_01_Diffuse_2k.jpg"), preload("res://art/k8/rust_coarse_01_nor_gl_2k.jpg"), preload("res://art/k8/rust_coarse_01_Rough_2k.jpg")],
	[preload("res://art/k8/rusty_metal_04_Diffuse_2k.jpg"), preload("res://art/k8/rusty_metal_04_nor_gl_2k.jpg"), preload("res://art/k8/rusty_metal_04_Rough_2k.jpg")],
] 
const TYPES = ["K8_wood_planks","K8_dark_wood","K8_charred_wood","K8_rust_iron","K8_cast_iron","K8_soot"]
static var shared := {}

static func rail_material() -> StandardMaterial3D:
	if not shared.has(45):
		var rail:=StandardMaterial3D.new()
		rail.albedo_texture=SETS[1][0]
		rail.normal_enabled=true
		rail.normal_texture=SETS[1][1]
		rail.uv1_triplanar=true
		rail.albedo_color=Color(.55,.52,.5)
		rail.metallic=.43
		rail.roughness=.9
		shared[45]=rail
	return shared[45]

static func _surface(item:MeshInstance3D, wall:bool, chest:bool) -> void:
	for i in item.mesh.get_surface_count():
		var mat:Material=item.mesh.surface_get_material(i)
		var family:=TYPES.find(mat.resource_name)
		if family<0:
			push_warning("Unknown finish " + mat.resource_name)
			continue
		var id:=family+int(wall)*10+int(chest)*20
		if not shared.has(id):
			var m:=ShaderMaterial.new()
			m.shader=SURFACE
			var entry:Array=SETS[0 if family<3 else (1 if family==3 else 2)]
			m.set_shader_parameter("scan",entry[0])
			m.set_shader_parameter("relief",entry[1])
			m.set_shader_parameter("rough_map",entry[2])
			m.set_shader_parameter("patina",SETS[1][0])
			m.set_shader_parameter("wall",wall)
			m.set_shader_parameter("chest",chest)
			m.set_shader_parameter("family",family)
			shared[id]=m
		item.set_surface_override_material(i,shared[id])
