extends RefCounted
# Two relief meshes shared by all trees. Their collars follow the existing model axes.
static var library:={}
static func shape(scots:bool)->ArrayMesh:
	if library.has(scots): return library[scots]
	var tool:=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var gen:=RandomNumberGenerator.new()
	gen.seed=4931+int(scots)
	var axis:=[Vector4(0,0,0,.549),Vector4(.01,.27,.01,.411),Vector4(.041,.6,-.018,.349),Vector4(.045,1.14,-.056,.325),Vector4(-.014,1.62,-.065,.325),Vector4(-.172,2.21,.05,.295),Vector4(-.206,2.67,.079,.275),Vector4(-.123,3.13,.046,.257)]
	if not scots: axis=[Vector4(0,0,0,.5),Vector4(0,.28,0,.39),Vector4(0,.89,0,.327),Vector4(0,2.45,0,.269),Vector4(0,3.2,0,.232)]
	for i in 19:
		var y:float=.03-gen.randf()*.2
		while y<2.87:
			var size:=gen.randf_range(.19,.54)
			var phase:=gen.randf_range(-.036,.036)
			var points:=[]
			for row in 4:
				var h:=maxf(.008,y+size*[.0,.063,.935,1.][row])
				var idx:=0
				while idx<axis.size()-2 and axis[idx+1].y<h: idx+=1
				var t:Vector4=axis[idx].lerp(axis[idx+1],inverse_lerp(axis[idx].y,axis[idx+1].y,h))
				for col in 4:
					var a:float=TAU*(i+[.0,.14,.82,.99][col])/19.+.097*sin(i*2.99+h*2.7)+phase
					var edge:bool=row==0 or row==3 or col==0 or col==3
					var radius:float=t.w+(-.019 if edge else gen.randf_range(.007,.025))+.117*pow(maxf(0.,1.-h*1.68),2.)*pow(absf(sin(4.*a)),6.)
					points.append([Vector3(t.x+cos(a)*radius,h,t.z+sin(a)*radius),Vector2(a/TAU,h*.59),Color(.11 if edge else .92,1.-clampf(h*.55,0.,1.),0.)])
			for j in 3:
				for k in 3:
					for shift in [0,1,4,1,5,4]:
						var point=points[j*4+k+shift]
						tool.set_uv(point[1])
						tool.set_color(point[2])
						tool.add_vertex(point[0])
			y+=size
	tool.generate_normals()
	tool.index()
	library[scots]=tool.commit()
	return library[scots]

static func add(part:MeshInstance3D,sky,scots:bool):
	if part.has_node("Collar"): return
	if not sky.bark_material:
		sky.bark_material=ShaderMaterial.new()
		sky.bark_material.shader=preload("res://shaders/rind.gdshader")
		sky.bark_material.set_shader_parameter("plates",preload("res://art/pine_ScotsBark_color.png"))
		sky.bark_material.set_shader_parameter("lichen",preload("res://art/Understory.png"))
	var relief:=MeshInstance3D.new()
	relief.name="Collar"
	relief.mesh=shape(scots)
	relief.material_override=sky.bark_material
	relief.visibility_range_end=10.
	relief.visibility_range_end_margin=1.
	relief.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.add_child(relief)

static func profile(index:int)->Vector3:
	return [Vector3.ONE,Vector3(.86,1.13,.91),Vector3(1.19,.94,1.03)][posmod(index,3)]
