extends RefCounted

const Visuals = preload("res://scripts/world_visuals.gd")
const LOAM_RELIEF = preload("res://art/outcrop_Loam_relief.png")
const DETAIL = preload("res://art/outcrop.glb")
const PROXY = preload("res://art/outcrop_far.glb")
static var crag: Mesh
static var scree: Mesh
static var proxy: Mesh
const ORES = ["stone", "iron", "coal", "sulfur"]
const TINTS = {"iron": Color("cf8261"), "coal": Color("383844"), "sulfur": Color("ffe359")}
const LOOT = {"stone": {"ore":4, "coal":3}, "iron": {"ore":7}, "coal": {"coal":7}, "sulfur": {"sulfur":5}}
static var materials := {}
static var veins: NoiseTexture2D

static func iron_veins() -> NoiseTexture2D:
	if veins: return veins
	veins=Visuals.surface_noise(827,.022)
	var ramp := Gradient.new()
	var rock := Color(.55/.85,.55/.85,.55/.85)
	ramp.offsets=PackedFloat32Array([.0,.40,.49,.52,.60,1.0])
	ramp.colors=PackedColorArray([rock,rock,Color.WHITE,Color.WHITE,rock,rock])
	veins.color_ramp=ramp
	return veins
static var hull: ConvexPolygonShape3D

static var vein_shader:Shader

# Only the confirmed harvest path advances this local, per-rock overlay.
static func fracture(body:Node3D,point:Vector3,normal:Vector3,delay:float):
	var detail:=body.get_node("Crag") as MeshInstance3D
	var mat:=detail.material_overlay as ShaderMaterial
	if not mat:
		if not vein_shader:
			vein_shader=Shader.new()
			vein_shader.code="""
shader_type spatial;
render_mode unshaded, depth_draw_never;
uniform vec3 origin;
uniform vec3 outward;
uniform float extent;
varying vec3 offset;
void vertex(){offset=VERTEX-origin;}
void fragment(){
	vec3 axis=normalize(cross(outward,abs(outward.y)<.95?vec3(0.,1.,0.):vec3(1.,0.,0.)));
	vec2 p=vec2(dot(offset,axis),dot(offset,cross(axis,outward)));
	float r=length(p);
	float a=atan(p.y,p.x+.00001)+.17*sin(33.*r)+.083*sin(91.*r);
	float d=abs(sin(a*3.0))*r;
	float width=.009+.016*extent;
	float line=1.-smoothstep(width,width+.006,d);
	ALBEDO=vec3(.034,.021,.015);
	ALPHA=.92*line*(1.-smoothstep(extent,extent+.045,length(offset)));
}
"""
		mat=ShaderMaterial.new()
		mat.shader=vein_shader
		mat.set_shader_parameter("origin",detail.to_local(point))
		mat.set_shader_parameter("outward",(detail.global_basis.inverse()*normal).normalized())
		mat.set_shader_parameter("extent",0.)
		detail.material_overlay=mat
		body.get_node("FarCrag").material_overlay=mat
	var count:=mini(5,int(detail.get_meta("fissures",0))+1)
	detail.set_meta("fissures",count)
	var grow:=detail.create_tween()
	grow.tween_property(mat,"shader_parameter/extent",.16*count,.12).set_delay(delay)

static func add_to(body: StaticBody3D, yaw: float, ore: String = "stone", quality:=2):
	body.set_meta("ore_type", ore)
	body.set_meta("fracture",fracture)
	preload("res://scripts/harvest.gd").mark(body, yaw)
	if crag == null:
		var model = DETAIL.instantiate()
		var low = PROXY.instantiate()
		crag = model.get_node("Crag").mesh
		scree = model.get_node("Scree").mesh
		proxy = low.get_node("Crag").mesh
		proxy.surface_set_material(0, crag.surface_get_material(0))
		hull = proxy.create_convex_shape(true, true)
		model.free()
		low.free()
	body.rotation.y = yaw
	for part in [["Crag",crag],["Scree",scree],["FarCrag",proxy]]:
		var instance := MeshInstance3D.new()
		instance.name = part[0]
		instance.mesh = part[1]
		if instance.mesh == proxy:
			instance.custom_aabb = crag.get_aabb()
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in instance.mesh.get_surface_count():
			var source := instance.mesh.surface_get_material(i) as StandardMaterial3D
			if not source or source.resource_name == "Sedge": continue
			var soil := source.resource_name == "Loam"
			var relief: Texture2D = LOAM_RELIEF if soil or not source.normal_texture else source.normal_texture
			var relief_path := relief.resource_path
			var key := [source, ore, relief_path]
			if not materials.has(key):
				var mat := source.duplicate() as StandardMaterial3D
				mat.normal_texture = relief
				Visuals.apply_pbr_defaults(mat, "soil" if soil else "stone")
				if not soil and TINTS.has(ore): mat.albedo_color = TINTS[ore]
				if ore == "iron" and not soil:
					mat.metallic=.85
					mat.metallic_texture=iron_veins()
					mat.metallic_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
				materials[key] = mat
			instance.set_surface_override_material(i, materials[key])
		Visuals.register_relief(instance)
		body.add_child(instance)
	configure_lod(body,quality)
	var hit := CollisionShape3D.new()
	hit.name = "RockHull"
	hit.shape = hull
	body.add_child(hit)

static func configure_lod(body: StaticBody3D, quality: int):
	var distance: float = [10.0,14.0,18.0][quality]
	var detail: MeshInstance3D = body.get_node("Crag")
	var proxy_mesh: MeshInstance3D = body.get_node("FarCrag")
	var ground: MeshInstance3D = body.get_node("Scree")
	detail.visibility_range_end = distance
	proxy_mesh.visibility_range_begin = distance
	proxy_mesh.visibility_range_end = 136.0
	ground.visibility_range_end = distance*.75
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
