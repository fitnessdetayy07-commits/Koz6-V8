extends RefCounted
# V11. Local coordinates match the existing MultiMesh transforms.
static var blades: ArrayMesh
static var fronds: ArrayMesh
static var chips: ArrayMesh
static var fallen: ArrayMesh

static func litter() -> ArrayMesh:
	if fallen: return fallen
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng:=RandomNumberGenerator.new()
	rng.seed=87143
	for i in 28:
		var p:=Vector3(rng.randf_range(-.53,.53),rng.randf_range(.008,.015),rng.randf_range(-.39,.39))
		var d:=Vector3.RIGHT.rotated(Vector3.UP,rng.randf()*TAU)
		var w:=d.cross(Vector3.UP)
		var length:=rng.randf_range(.033,.071)
		var shade:=Color("553722").lerp(Color("bc894e"),rng.randf()).srgb_to_linear()
		if i>=12:
			strip(st,p-w*.002,p+w*.002,p+d*length*1.7-w*.0006,p+d*length*1.7+w*.0006,shade,shade)
			continue
		var tip:=p+d*length+Vector3.UP*.013+w*.009
		for side:float in [-1.,1.]:
			var margin:=p+w*side*length*.42+Vector3.UP*rng.randf_range(.002,.013)
			var rim:=p+d*length*.51+w*side*length*.31+Vector3.UP*.008
			var a:=p-d*length
			var b:=p+d*length*.51
			var tint:=shade*(.86+.14*side)
			for v in [a,p,margin,p,b,rim,p,rim,margin,b,tip,rim]:
				st.set_color(tint if v!=p and v!=b else tint*.69)
				st.set_uv(Vector2(v.x,v.z))
				st.add_vertex(v)
	var mat:=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.roughness=.93
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	st.set_material(mat)
	fallen=finish(st)
	return fallen

static func strip(st:SurfaceTool, a:Vector3, b:Vector3, c:Vector3, d:Vector3, root:Color, end:Color):
	for i in [0,1,2,2,1,3]:
		st.set_color(root if i<2 else end)
		st.set_uv(Vector2(i%2,1. if i>=2 else 0.))
		st.add_vertex([a,b,c,d][i])

static func finish(st:SurfaceTool) -> ArrayMesh:
	st.generate_normals()
	st.index()
	return st.commit()

static func grasses() -> ArrayMesh:
	if blades: return blades
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Nine bending blades, two triangles per segment. Keep the old 36-triangle budget.
	for i in 9:
		var direction:=Vector3.RIGHT.rotated(Vector3.UP,i*2.4)
		var across:=direction.cross(Vector3.UP)
		var h:=.58+.49*absf(sin(i*4.81+.64))
		var lean:=.69+1.08*absf(cos(i*3.67))
		var base:=direction*.19-Vector3.UP*.49
		var knee:=base+Vector3.UP*h*.56+direction*.25*lean
		var end:=base+Vector3.UP*h+direction*lean+across*.33*sin(i)
		var width:=across*(.089+.046*sin(i*1.78))
		var mid:=width*.86+direction*.037
		var tint:=Color(1.28,.89,.5) if i%4==2 else Color(.91,.96,.81)
		strip(st,base-width,base+width,knee-mid,knee+mid,tint*.54,tint*.88)
		strip(st,knee-mid,knee+mid,end-width*.035,end+width*.035,tint*.88,tint)
	blades=finish(st)
	return blades

static func fern() -> ArrayMesh:
	if fronds: return fronds
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 7:
		var axis:=Vector3.RIGHT.rotated(Vector3.UP,i*2.4)
		var side:=axis.cross(Vector3.UP)
		var h:=.32+.25*absf(sin(i*1.43+.1))
		var reach:=.64-.32*h+.11*cos(i*2.43)
		var p:=Vector3.DOWN*.027
		var shade:=Color("49502a").srgb_to_linear()
		for j in 10:
			var t:=(j+1.)*.1
			var q:=axis*reach*t+Vector3.UP*h*sin(t*2.32)+side*.067*t*t
			var width:=side*lerpf(.006,.0014,t)
			var tone:=Color("42552a").lerp(Color("a2ad56"),t*.81+.13*sin(i)).srgb_to_linear()
			strip(st,p-width,p+width,q-width,q+width,shade,tone)
			if j>0:
				for signum:float in [-1.,1.]:
					var origin:=p.lerp(q,.33+.16*signum)
					var finger:=side*signum*(.016+.126*pow(sin(PI*t*.95),.83)*(1.-.49*t))
					var curl:=Vector3.UP*(.017+.025*cos(i+j))
					var mid:=origin+finger*.56+axis*.018+curl
					var end:=origin+finger+(q-p)*.82+curl*.44
					var w:=(q-p)*(.32+.08*sin(i+j))
					strip(st,origin-w*.38,origin+w*.38,mid-w,mid+w,shade,tone)
					strip(st,mid-w,mid+w,end-w*.05,end+w*.05,tone,tone.lightened(.034))
			p=q
			shade=tone
	fronds=finish(st)
	return fronds

static func pebble() -> ArrayMesh:
	if chips: return chips
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim:=[]
	for i in 7:
		var d:=Vector3.RIGHT.rotated(Vector3.UP,i*TAU/7.)
		var p:=d*(.49+.103*sin(i*4.27))
		rim.append([p*.84-Vector3.UP*.28,p+Vector3.UP*.11*cos(i*2.98),p*.65+Vector3(.08,.29+.09*sin(i*1.7),.04)])
	for i in 7:
		var a:Array=rim[i]
		var b:Array=rim[(i+1)%7]
		for j in 2:
			strip(st,a[j],a[j+1],b[j],b[j+1],Color.WHITE,Color.WHITE)
		for p in [a[2],Vector3(.08,.41,.04),b[2]]:
			st.set_color(Color.WHITE)
			st.set_uv(Vector2(p.x,p.z))
			st.add_vertex(p)
	var mat:=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.roughness=.93
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	st.set_material(mat)
	chips=finish(st)
	return chips
