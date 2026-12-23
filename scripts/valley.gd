extends RefCounted
# One-metre spacing shared by terrain, physics and placements.
const N:=201
var heights:=PackedFloat32Array()
const ZONES := {"mine":"Çökmüş Maden","falls":"Şelale","cave":"Gizli Mağara","village":"Terk Edilmiş Köy"}
const DANGER := ["mine","cave","village"]
var zones := {}
var links: Array[Vector4] = []

func zone_at(p: Vector3, radius:=34.0) -> String:
	for key in zones:
		var center: Vector3=zones[key]
		if Vector2(p.x-center.x,p.z-center.z).length_squared()<radius*radius: return key
	return ""

func connect_path(a:Vector3,b:Vector3):
	links.append(Vector4(a.x,a.z,b.x,b.z))


var clearings:=true
# Each center is aligned to the four-metre foundation grid.
const SITES:=[Vector2(-24,0),Vector2(24,0),Vector2(-28,-44),Vector2(28,-44),
	Vector2(-28,44),Vector2(28,44),Vector2(-72,-32),Vector2(72,-32),
	Vector2(-72,32),Vector2(72,32)]

func meadow(p:Vector3)->bool:
	if not clearings: return false
	if maxf(absf(p.x),absf(p.z))>100.:
		var dx:=absf(fposmod(p.x,128.)-64.)
		var dz:=absf(fposmod(p.z,128.)-64.)
		return maxf(dx,dz)<17.
	for c:Vector2 in SITES:
		if absf(p.x-c.x)<12.5 and absf(p.z-c.y)<12.5: return true
	return false

func flatten_sites():
	for c:Vector2 in SITES:
		var at:=int(c.x)+100+(100+int(c.y))*N
		var level:=heights[at]
		for dz in range(-20,21):
			for dx in range(-20,21):
				var i:=at+dz*N+dx
				var edge:=maxi(abs(dx),abs(dz))
				var dist:=maxf(edge,Vector2(dx,dz).length()*.73)
				heights[i]=lerpf(level,heights[i],smoothstep(10.5,20.,dist))

func bake(seed_id:int,ground:StaticBody3D) -> ArrayMesh:
	self.seed_id=seed_id
	var phase:=float(posmod(seed_id,997))*.0063
	angle=phase
	heights.resize(N*N)
	for j in N:
		var z:=float(j-100)
		for i in N:
			var x:=float(i-100)
			var radius:=Vector2(x,z).length()
			var slope:=2.14*sin(.065*x+phase)*sin(.076*z-.34)+1.15*cos(.083*z-.048*x+phase)+.37*sin(x*.184+z*.139)
			var basin:=smoothstep(11.,40.,radius)
			var crest:=smoothstep(44.,110.,radius)*(5.7+2.1*cos(.063*x+.088*z))
			heights[j*N+i]=basin*(slope+1.22)+crest
	if clearings: flatten_sites()
	wreck=Vector3.ZERO
	lodge=Vector3.ZERO
	var a:=-142.-float(posmod(seed_id,36))
	var b:=-305.-float(posmod(seed_id/41,107))
	var x:=route(a)+3.
	wreck=Vector3(x,sample(x,a),a)
	x=route(b)-3.
	lodge=Vector3(x,sample(x,b),b)
	zones.clear()
	links.clear()
	var coords:=[Vector2(-485,-535),Vector2(32,-641),Vector2(337,-799),Vector2(536,-360)]
	for i in coords.size():
		var point:Vector2=coords[i]
		zones[ZONES.keys()[i]]=Vector3(point.x,sample(point.x,point.y),point.y)
	var junction:Vector3=zones.falls+Vector3.BACK*8.
	connect_path(lodge+Vector3.BACK*5.,junction)
	for key in DANGER: connect_path(junction,zones[key]+Vector3.BACK*9.)
	var shape:=HeightMapShape3D.new()
	shape.map_width=N
	shape.map_depth=N
	shape.map_data=heights
	var collider:=CollisionShape3D.new()
	collider.shape=shape
	ground.add_child(collider)
	var plane:=PlaneMesh.new()
	plane.size=Vector2(200,200)
	plane.subdivide_width=N-2
	plane.subdivide_depth=N-2
	var data:=plane.get_mesh_arrays()
	var vertices:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=data[Mesh.ARRAY_NORMAL]
	var tangents:PackedFloat32Array=data[Mesh.ARRAY_TANGENT]
	for i in vertices.size():
		var p:=vertices[i]
		p.y=height(p)
		vertices[i]=p
		var up:=normal_at(p)
		normals[i]=up
		var axis:=Vector3(up.y,-up.x,0).normalized()
		tangents[i*4]=axis.x
		tangents[i*4+1]=axis.y
		tangents[i*4+2]=axis.z
	data[Mesh.ARRAY_VERTEX]=vertices
	data[Mesh.ARRAY_NORMAL]=normals
	data[Mesh.ARRAY_TANGENT]=tangents
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return mesh

func height(p:Vector3)->float:
	if maxf(absf(p.x),absf(p.z))>100.:
		var a:=floorf(p.x*.5)*2
		var b:=floorf(p.z*.5)*2
		var u1:=(p.x-a)*.5
		var v1:=(p.z-b)*.5
		return lerpf(lerpf(sample(a,b),sample(a+2,b),u1),lerpf(sample(a,b+2),sample(a+2,b+2),u1),v1)
	var x:=clampf(p.x+100.,0.,200.)
	var z:=clampf(p.z+100.,0.,200.)
	var i:=mini(199,int(x))
	var j:=mini(199,int(z))
	var k:=i+j*N
	var u:=x-i
	var v:=z-j
	return lerpf(lerpf(heights[k],heights[k+1],u),lerpf(heights[k+N],heights[k+N+1],u),v)

func seat(p:Vector3)->Vector3:
	p.y=height(p)
	return p

func normal_at(p:Vector3)->Vector3:
	return Vector3(height(p-Vector3.RIGHT)-height(p+Vector3.RIGHT),2.,height(p-Vector3.BACK)-height(p+Vector3.BACK)).normalized()

func slope(p:Vector3)->Basis:
	return Basis(Quaternion(Vector3.UP,normal_at(p)))

var seed_id:int
var angle:float
var wreck:Vector3
var lodge:Vector3
func route(z:float)->float:
	var t:=maxf(0.,-z-90.)
	return sin(z*.34)*-1.2+smoothstep(0,55,t)*(17.*sin(t*.022+angle)+8.*sin(t*.061+angle))
func reserve(p:Vector3,r:float)->bool:
	var a:=Vector2(p.x,p.z)
	if zone_at(p,18.+r)!="": return true
	for link in links:
		var near:=Geometry2D.get_closest_point_to_segment(a,Vector2(link.x,link.y),Vector2(link.z,link.w))
		if near.distance_squared_to(a)<r*r: return true
	return absf(p.x-route(p.z))<r or a.distance_to(Vector2(wreck.x,wreck.z))<5.+r or a.distance_to(Vector2(lodge.x,lodge.z))<7.+r or (absf(p.x-lodge.x)<5.+r and p.z>lodge.z and p.z<lodge.z+17.)
func hill_at(x:float,z:float)->float:
	return 11.+14.*sin(x*.012+angle)*cos(z*.015)+6.*cos(.026*z+angle+.021*x)+3.3*sin(.038*x-.04*z)+.77*cos(x*.11+angle)*sin(.134*z)

func sample(x:float,z:float)->float:
	var extent:=maxf(absf(x),absf(z))
	if extent<=100: return heights[int(x+100)+int(z+100)*N]
	var radius:=Vector2(x,z).length()
	var old:=2.14*sin(.065*x+angle)*sin(.076*z-.34)+1.15*cos(.083*z-.048*x+angle)+.37*sin(x*.184+z*.139)+1.22+smoothstep(44.,110.,radius)*(5.7+2.1*cos(.063*x+.088*z))
	var hill:=hill_at(x,z)
	if clearings and extent>152.:
		var dx:=fposmod(x,128.)-64.
		var dz:=fposmod(z,128.)-64.
		var edge:=maxf(absf(dx),absf(dz))
		if edge<40.:
			var dist:=maxf(edge,Vector2(dx,dz).length()*.73)
			hill=lerpf(hill_at(x-dx,z-dz),hill,smoothstep(16.,40.,dist))
	var y:=lerpf(old,hill,smoothstep(100.,175.,extent))
	for center:Vector3 in zones.values():
		if absf(z-center.z)<39. and absf(x-center.x)<39.:
			y=lerpf(center.y,y,smoothstep(19.,39.,Vector2(x-center.x,z-center.z).length()))
	for site in [wreck,lodge]:
		if absf(z-site.z)<25 and site!=Vector3.ZERO:
			y=lerpf(site.y,y,smoothstep(9.,25.,Vector2(x-site.x,z-site.z).length()))
	return y
