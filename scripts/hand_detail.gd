extends RefCounted
# V9. Reuse the existing first-person material library. All parts are built once.
static func stock(mesh:Mesh, key:String) -> StandardMaterial3D:
	for i in mesh.get_surface_count():
		var mat:=mesh.surface_get_material(i) as StandardMaterial3D
		if mat and mat.resource_name==key:
			return mat.duplicate() as StandardMaterial3D
	return StandardMaterial3D.new()

static func finish(mat:StandardMaterial3D, name:String):
	match name:
		"Oiled","hide":
			mat.roughness=.73
			mat.normal_scale=1.16
			mat.albedo_color=Color("ebdfcf")
		"Canvas":
			mat.roughness=.94
			mat.normal_scale=1.24
			mat.albedo_color=Color("ded9c8")
		"Forged","steel":
			mat.metallic=.65
			mat.roughness=.54
			mat.normal_scale=1.13
		"Hickory","wood":
			mat.roughness=.84
			mat.normal_scale=1.22
			mat.albedo_color=Color("e6ceb2")

static func gloves(hands:Node3D):
	var cache:={}
	for part in hands.find_children("*","MeshInstance3D",true,false):
		var m:=part as MeshInstance3D
		if not m.mesh or not (m.layers & (1<<10)): continue
		if m.get_parent().name=="ToolHolder": continue
		for i in m.mesh.get_surface_count():
			var src:=m.mesh.surface_get_material(i) as StandardMaterial3D
			if not src or src.resource_name not in ["Oiled","Canvas","Forged"]: continue
			if not cache.has(src):
				var local:=src.duplicate() as StandardMaterial3D
				finish(local,src.resource_name)
				cache[src]=local
			m.set_surface_override_material(i,cache[src])

# Rounded octagonal sections. Coordinates in metres along local Y.
static func turned(root:Node3D, title:String, mat:Material, rings:Array, at:Vector3, tilt:=0.0, aspect:=1.0):
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count:=16
	var last:int=rings.size()-1
	for j in last:
		for i in count:
			var order: Array=[2,1,3] if j==0 else ([0,1,2] if j==last-1 else [0,1,2,2,1,3])
			for k in order:
				var row:int=j+(k>>1)
				var u:float=float(i+(k&1))/count
				var a:=u*TAU
				var scale:float=rings[row][1]
				var x:=cos(a)
				var z:=sin(a)
				var v:float=(rings[row][0]-rings[0][0])/(rings[last][0]-rings[0][0])
				st.set_uv(Vector2(u*.36,v*.72) if j>0 and j<last-1 else Vector2(x,z)*scale*4.0+Vector2(.5,.5))
				st.set_normal(Vector3(x,0,z) if j>0 and j<last-1 else (Vector3.DOWN if j==0 else Vector3.UP))
				st.add_vertex(Vector3(x*scale,rings[row][0],z*scale*aspect))
	st.index()
	st.generate_tangents()
	var mesh:=MeshInstance3D.new()
	mesh.name=title
	mesh.mesh=st.commit()
	mesh.material_override=mat
	mesh.position=at
	mesh.rotation.x=tilt
	mesh.layers=1<<10
	mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mesh)

static func hammer(root:Node3D, axe:Mesh):
	var wood:=stock(axe,"Hickory")
	var iron:=stock(axe,"Forged")
	var wrap:=stock(axe,"Canvas")
	finish(wood,"Hickory")
	finish(iron,"Forged")
	finish(wrap,"Canvas")
	wood.albedo_texture=preload("res://art/k8/rough_wood_Diffuse_2k.jpg")
	wood.normal_texture=preload("res://art/k8/rough_wood_nor_gl_2k.jpg")
	wood.albedo_color=Color("b58762")
	iron.albedo_texture=preload("res://art/k8/rusty_metal_04_Diffuse_2k.jpg")
	iron.normal_texture=preload("res://art/k8/rusty_metal_04_nor_gl_2k.jpg")
	iron.albedo_color=Color("898581")
	wrap.albedo_texture=preload("res://art/field_cloth_grain.png")
	wrap.normal_texture=preload("res://art/field_cloth_relief.png")
	wrap.albedo_color=Color("634331")
	turned(root,"AshHandle",wood,[[-.126,0],[-.126,.018],[-.12,.024],[-.095,.021],[.09,.017],[.212,.015],[.26,.021],[.33,.022],[.333,0]],Vector3.ZERO,0.,1.16)
	turned(root,"Binding",wrap,[[-.095,0],[-.095,.021],[-.09,.023],[.073,.021],[.077,.018],[.078,0]],Vector3.ZERO,0.,1.15)
	turned(root,"ForgedHead",iron,[[-.107,0],[-.107,.034],[-.101,.039],[-.082,.039],[-.072,.029],[-.048,.029],[-.036,.041],[.041,.041],[.088,.023],[.092,.02],[.092,0]],Vector3(0,.289,0),PI/2,1.03)
	turned(root,"Ferrule",iron,[[.225,0],[.225,.021],[.229,.024],[.263,.025],[.264,0]],Vector3.ZERO,0.,1.13)

