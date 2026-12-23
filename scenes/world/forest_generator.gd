extends Node3D
const Outcrop = preload("res://scripts/outcrop.gd")
const Pine = preload("res://scripts/pine.gd")
const Art=preload("res://scripts/models.gd")
const S = preload("res://scripts/shapes.gd")

const Flora=preload("res://scripts/forest_detail.gd")
const Bark=preload("res://scripts/bark.gd")
const Kit=preload("res://scripts/salvage.gd")
var stream
const EXPEDITION := {
	"rail":["Terk Edilmiş Gar","Yüksek",Vector3(560,0,590)],
	"lookout":["Yangın Gözetleme İstasyonu","Orta",Vector3(-710,0,446)],
	"cordon":["Karantina Kampı","Çok yüksek",Vector3(1040,0,1290)],
	"geode":["Kristal Geçidi","Çok yüksek",Vector3(-1190,0,1120)],
	"vault":["Sığınak 11","Aşırı",Vector3(1350,0,-460)]
}
const DEPTHS:=["geode","vault"]
const LOCKS:={"R865":["R863","R864"],"R868":["R866","R867"]}
const P5 := {
	"radio":["Radyo Kulesi","Orta",Vector3(-738,0,-276)],
	"snow":["Karlı Dağ","Çok yüksek",Vector3(-762,0,-818)],
	"facility":["Yeraltı Tesisi","Aşırı",Vector3(-198,0,-892)],
	"helipad":["Helikopter Alanı","Çok yüksek",Vector3(786,0,-683)]
}
# Eski güzergâhlarla kaynak kimliklerini değiştirmeyen dış ikmal noktaları.
const OUTPOSTS := {
	"north":["Kuzey Rölesi","Yüksek",Vector3(-454,0,-1680),Color("dd9d46")],
	"east":["Doğu Deposu","Yüksek",Vector3(1640,0,324),Color("c65f43")],
	"south":["Güney Reviri","Orta",Vector3(268,0,1510),Color("5faf95")],
	"west":["Batı Atölyesi","Orta",Vector3(-1556,0,675),Color("79a4cc")]
}
const FIELD_ITEMS := {"radio_set":"Telsiz","electronics":"Elektronik parça","parka":"Kışlık giysi",
	"equipment":"Gelişmiş ekipman","documents":"Belgeler","fuel":"Yakıt","military":"Askeri malzeme"}

class Highlands extends "res://scripts/valley.gd":
	var pools:Array[Vector3]=[]
	var cuts:Array[Vector3]=[]

	func reserve(p:Vector3,r:float)->bool:
		for center in cuts:
			if absf(p.x-center.x)<14.+r and absf(p.z-center.z)<58.+r: return true
		return super.reserve(p,r)

	func below(p:Vector3)->float:
		for center in cuts:
			var d:=(p-center).abs()
			if d.x<8. and d.z<24. and d.y<6.:
				return 1.-smoothstep(18.,24.,d.z)
		return 0.

	func shore(p:Vector3)->int:
		for j in pools.size():
			var offset:=p-pools[j]
			if absf(offset.y)>2.5: continue
			var radius:=Vector2(offset.x,offset.z*1.25).length()
			if radius>=4.9 and radius<=9.: return j
		return -1

	func in_pool(p:Vector3,extra:=0.)->bool:
		for center in pools:
			if absf(p.x-center.x)>6.+extra: continue
			if Vector2(p.x-center.x,(p.z-center.z)*1.25).length_squared()<=pow(6.+extra,2): return true
		return false

	func sample(x:float,z:float)->float:
		var y:=super.sample(x,z)
		for center in cuts:
			var dx:=absf(x-center.x)
			if dx>52.: continue
			var dz:=absf(z-center.z)
			if dz>94.: continue
			# Düz taban ve iki 32 m rampa. Tüm fizik karoları aynı örneği kullanır.
			var rise:=12.*clampf((dz-20.)/32.,0.,1.)
			var floor_y:=center.y+lerpf(rise,12.,smoothstep(8.,22.,dx))
			return lerpf(floor_y,y,maxf(smoothstep(23.,52.,dx),smoothstep(54.,94.,dz)))
		for center in pools:
			if absf(x-center.x)>16 or absf(z-center.z)>16: continue
			return lerpf(center.y,y,smoothstep(9.,16.,Vector2(x-center.x,z-center.z).length()))
		for key in ["snow","facility"]:
			if not zones.has(key): continue
			var at:Vector3=zones[key]
			var radius:=156. if key=="snow" else 64.
			if absf(x-at.x)>radius or absf(z-at.z)>radius: continue
			return lerpf(at.y,y,smoothstep(20.,radius,Vector2(x-at.x,z-at.z).length()))
		return y

	func extend_routes():
		for key in P5:
			var at:Vector3=seat(P5[key][2])
			if key=="snow": at.y+=38.
			if key=="facility": at.y-=9.
			zones[key]=at
		for key in OUTPOSTS: zones[key]=seat(OUTPOSTS[key][2])
		pools.append(zones.falls+Vector3.BACK*1.5)
		for center in [Vector3(136,0,62),Vector3(-296,0,384),Vector3(-1168,0,-346),Vector3(1212,0,984),Vector3(530,0,-1260)]:
			pools.append(seat(center))
		for edge in [["mine","radio"],["radio","snow"],["snow","facility"],
				["facility","cave"],["cave","helipad"],["village","helipad"]]:
			connect_path(zones[edge[0]]+Vector3.BACK*9.,zones[edge[1]]+Vector3.BACK*9.)

		for key in EXPEDITION:
			var pos:Vector3=seat(EXPEDITION[key][2])
			if key in DEPTHS:
				pos.y-=12.
				cuts.append(pos)
			zones[key]=pos
		for link in [["village","rail"],["rail","cordon"],["cordon","south"],["mine","lookout"],["lookout","west"]]:
			connect_path(zones[link[0]],zones[link[1]])
		for entry in [["geode","west","south"],["vault","helipad","east"]]:
			var at:Vector3=zones[entry[0]]
			connect_path(zones[entry[1]],at+Vector3.FORWARD*54.)
			connect_path(at+Vector3.FORWARD*54.,at+Vector3.BACK*54.)
			connect_path(at+Vector3.BACK*54.,zones[entry[2]])

	func title(key:String)->String:
		if key in EXPEDITION: return EXPEDITION[key][0]
		if key in OUTPOSTS: return OUTPOSTS[key][0]
		return P5[key][0] if key in P5 else ZONES[key]

	func dangerous(key:String)->bool:
		return (key in EXPEDITION and key!="lookout") or key in DANGER or key in ["snow","facility","helipad","north","east"]

var valley:=Highlands.new()
var trees: Array[Vector3] = []
var rng := RandomNumberGenerator.new()

class DetailStream extends "res://scripts/stream.gd":
	func populate(c:Vector2i,t:Dictionary,nearby:bool):
		super.populate(c,t,nearby)
		t.holder.child_entered_tree.connect(f.impact_budget)
		f.tune_tile(t.holder)

func _ready():
	$Terrain.child_entered_tree.connect(impact_budget)
	generate(731)

func impact_budget(node:Node):
	if not node is CPUParticles3D or not node.one_shot: return
	# Pine.fall, .94 s çarpma anında bu parçacıkları ekler.
	var cam:=get_viewport().get_camera_3d()
	var far:=cam!=null and cam.global_position.distance_squared_to(node.global_position)>900.
	node.amount=maxi(2,roundi(node.amount*(.14 if far else [.3,.55,.85,1.][$Sky.particle_level])))
	if node.mesh is SphereMesh:
		node.direction=(node.direction+Vector3($Sky.wind_vec.x,0,$Sky.wind_vec.y)*.23).normalized()
		if node.global_position.distance_to(valley.zones.snow)<95.:
			node.mesh.material.albedo_color=Color(.83,.92,1.,.46)

func tune_pair(body:Node3D):
	var pine:=body.has_node("DistantPine")
	if body.has_node("Trunk"): Bark.add(body.get_node("Trunk"),$Sky,false)
	if pine: Bark.add(body.get_node("ScotsPine"),$Sky,true)
	if not pine and not body.has_node("FarCrag"): return
	if pine: Pine.configure_lod(body,lod_quality)
	else: Outcrop.configure_lod(body,lod_quality)
	var near_mesh=body.get_node("ScotsPine" if pine else "Crag")
	var far_mesh=body.get_node("DistantPine" if pine else "FarCrag")
	if not pine:
		for rock:MeshInstance3D in [near_mesh,far_mesh]:
			rock.material_override=$Sky.stone_surface()
			rock.set_instance_shader_parameter("mineral",Outcrop.ORES.find(body.get_meta("ore_type","stone")))
			# The shader fades micro-relief continuously for both distances.
			if rock.is_in_group(&"distance_relief"): rock.remove_from_group(&"distance_relief")
	var margin:=1.8 if pine else 1.2
	# Aynı AABB ve eşik, iki yönlü geçişi eşler.
	far_mesh.custom_aabb=near_mesh.get_aabb()
	near_mesh.visibility_range_end_margin=margin
	far_mesh.visibility_range_begin_margin=margin
	far_mesh.visibility_range_end_margin=5.
	if RenderingServer.get_current_rendering_method()=="forward_plus":
		near_mesh.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		far_mesh.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF

func thin(cell:MultiMeshInstance3D):
	var mm:=cell.multimesh
	mm.visible_instance_count=ceili(mm.instance_count*[.42,.72,1.][lod_quality])
	cell.visibility_range_end_margin=2.

func tune_tile(holder:Node):
	for child in holder.get_children():
		if child is StaticBody3D: tune_pair(child)
		# Yalnız ot, eğrelti, çakıl, mantar ve kütük dekoru. Kaynak grupları 145+ m.
		elif child is MultiMeshInstance3D and child.visibility_range_end<=77.:
			thin(child)
			if not child.has_meta("full_range"): child.set_meta("full_range",child.visibility_range_end)
			child.visibility_range_end=float(child.get_meta("full_range"))*[.52,.77,1.][lod_quality]


var meadow_cells:Array[MultiMeshInstance3D]=[]
var lod_quality := 2
var local_shadows:=true

func set_local_shadows(enabled:bool):
	if local_shadows==enabled: return
	local_shadows=enabled
	if stream and stream.sites.active_zones.has("facility"):
		for node in stream.sites.active_zones.facility.get_children():
			if node.has_meta("ceiling_lamp"): node.shadow_enabled=enabled

func set_lod_quality(quality: int):
	quality=clampi(quality,0,2)
	if lod_quality==quality: return
	lod_quality=quality
	for cell in meadow_cells:
		cell.visibility_range_end=[17.,28.,42.][quality]
		thin(cell)
	scatter_lod()
	for key in nodes:
		if not key.begins_with("T_"): tune_pair(nodes[key])
	if stream:
		for tile in stream.loaded.values(): tune_tile(tile.holder)

var current_seed := -1
var batches := {}
var crowns := {}
var owner_key := ""
var obstacles := {}
var nodes := {}


# Çamların ve otların yapraklarını 32 metrelik hücrelere ayır.
func foliage(pos: Vector3, radius: float, h: float, tint: Color, rot := Vector3.ZERO):
	pos.y+=valley.height(pos)
	var cell := Vector3i(floori(pos.x/32.0),floori(pos.z/32.0),int(owner_key!=""))
	if not batches.has(cell):
		batches[cell] = []
	var basis := Basis.from_euler(rot).scaled_local(Vector3(radius,h,radius))
	if owner_key=="": pos.y+=h*.42
	batches[cell].append([Transform3D(basis,pos),tint,owner_key])

func draw_foliage():
	var shape:=Flora.grasses()
	var pine:=Art.geometry("Crown").duplicate() as Mesh
	pine.surface_set_material(0,$Sky.leaf_surface(1))
	for cell in batches:
		var parts: Array = batches[cell]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = pine if cell.z==1 else shape
		mm.instance_count = parts.size()
		for i in parts.size():
			mm.set_instance_transform(i,parts[i][0])
			mm.set_instance_color(i,parts[i][1].srgb_to_linear().lightened(0.013))
			var key: String = parts[i][2]
			if key!="":
				if not crowns.has(key):
					crowns[key]=[]
				crowns[key].append([mm,i,parts[i][0],parts[i][1]])
		var group := MultiMeshInstance3D.new()
		group.multimesh = mm
		if cell.z==0: group.material_override=$Sky.leaf_surface(0)
		group.visibility_range_end = 136.0 if cell.z==1 else [17.,28.,42.][lod_quality]
		if cell.z==0:
			meadow_cells.append(group)
			thin(group)
		if cell.z==0: group.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		$Terrain.add_child(group)
	batches.clear()

# Harita koordinatları sabit kalır. LOD çiftleri ve çarpışma şekilleri birlikte iner.
func seat_model(body: StaticBody3D, depth: float) -> void:
	for child in body.get_children():
		if child is Node3D: child.position.y -= depth

func generate(value: int,clearings:=true):
	if current_seed == value and valley.clearings == clearings:
		return
	if stream:
		stream.shutdown()
		remove_child(stream)
		stream.queue_free()
		stream=null
	valley=Highlands.new()
	valley.clearings=clearings
	current_seed = value
	scatter_cells.clear()
	for parent in [$Terrain, $Items]:
		for obj in parent.get_children():
			parent.remove_child(obj)
			obj.queue_free()
	meadow_cells.clear()
	trees.clear()
	crowns.clear()
	nodes.clear()
	obstacles.clear()
	rng.seed = value
	var style:=RandomNumberGenerator.new()
	style.seed=value+12131
	var ground := StaticBody3D.new()
	ground.name = "Ground"
	$Terrain.add_child(ground)
	var turf := MeshInstance3D.new()
	turf.mesh=valley.bake(value,ground)
	valley.extend_routes()
	$Sky.ground_splat.set_shader_parameter("summit",Vector2(valley.zones.snow.x,valley.zones.snow.z))
	turf.material_override=$Sky.ground_splat
	turf.name="Meadow"
	ground.add_child(turf)
	for i in 38:
		rng.randf_range(22,53) # Preserve the legacy harvest sequence.
	# Başlangıç açıklığı
	for i in 5:
		item(i, "wood" if i < 3 else "stone", Vector3((i-2)*1.55,0,-2.2+.115*sin(i*2.43+.21)))
	item(200,"water",Vector3(2,0,-4))
	item(201,"raw",Vector3(-2.28,0,-3.65))
	item(202,"berry",Vector3(.31,0,-4.16))
	for i in 410:
		var rmax := 36.0 if i<95 else 98.0
		var p := Vector3(rng.randf_range(-rmax,rmax),0,rng.randf_range(-rmax,rmax))
		if i==0: p=Vector3(0,0,-8)
		if p.distance_to(Vector3(5.7,0,-4))<3.2 or p.length() < 7 or valley.meadow(p) or not clear_at(p, 2.4):
			continue
		trees.append(p)
		var tree := StaticBody3D.new()
		owner_key = "P%d"%i
		tree.name = owner_key
		nodes[owner_key] = tree
		tree.set_meta("kind","pine")
		tree.position = p
		tree.collision_layer = 8
		$Terrain.add_child(tree)
		var h := rng.randf_range(0.75,1.4)
		var yaw:=style.randf()*TAU
		var tone: Color = [Color("58815b"),Color("859353"),Color("678357")][style.randi_range(0,2)]
		var spin:=style.randf()*TAU
		if i%4==0 or (i%3==2 and p.length()<48):
			Pine.add_to(tree,0.0 if i==0 else yaw,1.0 if i==0 else .84+(h-.75)*.46,lod_quality)
			for child in ["ScotsPine","DistantPine"]:
				tree.get_node(child).scale*=Bark.profile(i)
				tree.get_node(child).set_surface_override_material(2,$Sky.leaf_surface(2))
			seat_model(tree,.035)
			continue
		preload("res://scripts/harvest.gd").mark(tree, yaw)
		var trunk:=Art.part(tree,"Trunk",Vector3.ZERO,"",136)
		trunk.rotation.y=yaw
		trunk.scale.y=h*.87+.143
		S.collider(tree, Vector3.UP*2*h, Vector3(0.58,4*h,0.58))
		if p.length() > 43:
			foliage(p+Vector3.UP*(1.98+2.41*h),2.05*h,4.3*h,tone,Vector3.UP*spin)
			foliage(p+Vector3.UP*(1.98+4.41*h),1.38*h,3.8*h,tone.lightened(0.075),Vector3.UP*(spin+0.8))
			continue
		for j in 4:
			var r := (2.05-j*0.348)*Bark.profile(i).x*h*(1.+.116*sin(spin*4.+j*3.74))
			var y := 1.98+(1.78+1.08*j)*h
			foliage(p+Vector3.UP*y,r,2.93*h,tone.lightened(j*0.031),Vector3(0,spin+j*1.72,sin(i+j)*.126))
	owner_key=""
	for i in 135:
		var distance := 30.0 if i<32 else 93.0
		var p := Vector3(rng.randf_range(-distance,distance),0,rng.randf_range(-distance,distance))
		if i==0: p = Vector3(5.7,0,-4)
		if p.length()<5.5 or valley.meadow(p) or not clear_at(p,2.8):
			continue
		var obj := StaticBody3D.new()
		obj.name = "H%d"%i
		obj.position = p
		var log_type := i%3==1
		obj.collision_layer = 8 if log_type else 16
		obj.set_meta("kind","log" if log_type else "rock")
		nodes[str(obj.name)] = obj
		obstacles[str(obj.name)] = p
		$Terrain.add_child(obj)
		if log_type:
			obj.rotation.y = rng.randf()*PI
			preload("res://scripts/harvest.gd").mark(obj, obj.rotation.y)
			Art.part(obj,"Log")
			S.collider(obj,Vector3.UP*0.33,Vector3(2.68,0.66,0.6))
		else:
			Outcrop.add_to(obj, -0.74 if i==0 else i*2.398, Outcrop.ORES[i % 4],lod_quality)
			seat_model(obj,.02)
	for i in range(5, 185):
		var extent := 25.0 if i<65 else 95.0
		var p := Vector3(rng.randf_range(-extent,extent),0,rng.randf_range(-extent,extent))
		if p.length() > 6 and not valley.meadow(p) and clear_at(p, 1.35):
			item(i, ["wood","water","stone","berry","berry","wood","raw"][i%7], p)
	# Ek kaynaklar mevcut nesnelerin kimliklerini ve rastgele harita sırasını korur.
	item(203,"supplies",Vector3(-3.7,0,-0.45))
	item(204,"plants",Vector3(-3.6,0,1.55))
	for i in 24:
		var point:=Vector3(12+(i%6)*11,0,0).rotated(Vector3.UP,i*2.39996)
		if not valley.meadow(point) and clear_at(point,1.45): item(210+i,"supplies" if i%3==0 else "plants",point)
	# Independent stream, so resource IDs and layout remain stable.
	var meadow:=RandomNumberGenerator.new()
	meadow.seed=value+8629
	for i in 2700:
		var extent:=32.0 if i<1750 else 76.0
		var center:=Vector3(meadow.randf_range(-extent,extent),0,meadow.randf_range(-extent,extent))
		if valley.meadow(center) or path_distance(center)<1.32 or center.length()<2.7: continue
		var tint:=Color("7f9752").lerp(Color("c4a55d"),meadow.randf()*.67)
		var height:=meadow.randf_range(.17,.425)
		for j in 7:
			var offset:=Vector3(meadow.randf_range(.04,.6),0,0).rotated(Vector3.UP,j*2.4)
			foliage(center+offset,.056,height*meadow.randf_range(.64,1.3),tint,Vector3.UP*j)
	for i in 1360:
		var rmax := 25.0 if i<695 else 98.0
		var p := Vector3(rng.randf_range(-rmax,rmax),0,rng.randf_range(-rmax,rmax))
		if valley.meadow(p) or path_distance(p)<1.1: continue
		for j in 3:
			foliage(p+Vector3(j*0.081,0,0),0.056,0.36+0.24*sin(i+j),Color("82913e"),Vector3(0,i,(1-j)*0.67))
		foliage(p,0.078,rng.randf_range(0.32,0.76),Color("889941"),Vector3(0,0,rng.randf_range(-0.5,0.5)))
	$Sky.ground_splat.set_shader_parameter("weights",ground_weights())
	draw_foliage()
	scatter(style)
	# Delay vertical placement to preserve the original map seed and pickup IDs.
	for body in nodes.values():
		body.position=valley.seat(body.position)
		var base=body.get_node_or_null("MossBase")
		if base==null: base=body.get_node_or_null("Scree")
		if base: base.basis=valley.slope(body.position)*base.basis
		if body.get_meta("kind")=="log": body.basis=valley.slope(body.position)*body.basis
	contact_shadows()
	Kit.campsite(self)
	$Sky.ground_splat.set_shader_parameter("route_angle",valley.angle)
	$Sky.ground_splat.set_shader_parameter("lodge",Vector2(valley.lodge.x,valley.lodge.z))
	stream=DetailStream.new()
	stream.name="Frontier"
	add_child(stream)
	Kit.verge(self)
	stream.sites.child_entered_tree.connect(place_frontier)
	for i in valley.links.size():
		$Sky.ground_splat.set_shader_parameter("trail_link"+str(i),valley.links[i])
	for side in [-1,1]:
		var vein:=StaticBody3D.new()
		var ore:="iron" if side<0 else "coal"
		vein.name="Mine_"+ore
		vein.position=valley.zones.mine+Vector3(side*4.45,0,7.)
		vein.collision_layer=16
		vein.set_meta("kind","rock")
		$Terrain.add_child(vein)
		Outcrop.add_to(vein,.65*side,ore,lod_quality)
		nodes[str(vein.name)]=vein
		obstacles[str(vein.name)]=vein.position*Vector3(1,0,1)
	for body in nodes.values(): tune_pair(body)
	for number in ZONE_CACHES:
		var cache:Array=ZONE_CACHES[number]
		item(number,"supplies",valley.zones[cache[0]]+cache[1])
		var chest=$Items.get_node("R%d"%number)
		chest.set_meta("region",cache[0])
		chest.set_meta("contents",cache[2])
		if cache.size()>3: chest.set_meta("field_items",cache[3])

# Sabit R kimlikleri eski sandıklar ve 1000'den başlayan oyuncu eşyalarıyla çakışmaz.
const ZONE_CACHES := {
	860:["rail",Vector3(-3,0,-2),{"steel":2,"iron":3},{"fuel":1}],
	861:["lookout",Vector3(0,0,1),{"arrow":8,"rope":2},{"radio_set":1}],
	862:["cordon",Vector3(5,0,2),{"herb":4,"bandage":3},{"documents":1}],
	863:["geode",Vector3(-5,0,-14),{"crystal":2}],
	864:["geode",Vector3(5,0,14),{"coal":3}],
	865:["geode",Vector3(-5,0,0),{"ruby":3,"crystal":4,"steel":2}],
	866:["vault",Vector3(5,0,-14),{"arrow":6},{"electronics":1}],
	867:["vault",Vector3(-5,0,14),{"bandage":2},{"electronics":1}],
	868:["vault",Vector3(5,0,0),{"steel":2},{"equipment":1,"military":2,"documents":2}],
	850:["north",Vector3(0,0,1),{"bottle":2,"cooked":2},{"radio_set":1,"electronics":3}],
	851:["east",Vector3(0,0,1),{"arrow":12,"strap":2},{"fuel":3,"military":1}],
	852:["south",Vector3(0,0,1),{"bandage":4,"herb":5,"bottle":3},{"parka":1}],
	853:["west",Vector3(0,0,1),{"iron":3,"steel":2},{"equipment":1,"electronics":2}],
	840:["radio",Vector3(3,0,2),{"iron":1},{"radio_set":1,"electronics":4}],
	841:["snow",Vector3(-4,0,6),{"crystal":3,"ruby":2},{"parka":1}],
	842:["facility",Vector3(3,0,-3),{"pick":1,"steel":2},{"equipment":1,"documents":3}],
	843:["helipad",Vector3(7,0,4),{"bandage":3,"arrow":8},{"fuel":4,"military":2}],
	830:["mine",Vector3(-1.7,0,-2.5),{"iron":3,"ore":6,"coal":5,"pick":1}],
	831:["cave",Vector3(2.1,0,-5.1),{"crystal":5,"ruby":1,"bandage":2}],
	832:["village",Vector3(0,0,-7),{"vest":1,"wrap":1,"torch":1}],
	833:["village",Vector3(-10,0,1),{"cooked":4,"berry":6,"bottle":3,"bandage":2}]
}

var figure:Node3D

func fog_figure(key:String,at:Vector3,mask:int):
	if is_instance_valid(figure): figure.queue_free()
	figure=Node3D.new()
	figure.name="FogWalker"
	figure.set_meta("zone",key)
	figure.set_meta("persistent",false)
	figure.set_meta("hide_nametag_for_clone",true)
	$Terrain.add_child(figure)
	figure.position=at
	Art.camper(figure,mask)
	var fade:=figure.create_tween().set_parallel()
	var shade:=StandardMaterial3D.new()
	shade.albedo_color=Color("19252c")
	for part in figure.find_children("*","MeshInstance3D",true,false):
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mask==0: part.material_override=shade
		fade.tween_property(part,"transparency",1.,1.4).set_delay(1.8)
	fade.chain().tween_callback(figure.queue_free)

func solid(root:StaticBody3D, p:Vector3, span:Vector3, tint:Color):
	S.box(root,p,span,tint)
	S.collider(root,p,span)

# Local seed keeps the ridge stable when streamed back in without consuming game RNG.
func alpine_peak(root:Node, base:Vector3, height:float, index:int):
	var rng:=RandomNumberGenerator.new()
	rng.seed=619+index*97
	var tip:=Vector3(rng.randf_range(-2.,2.),height*.93,rng.randf_range(-1.,1.))
	var mesh_builder:=SurfaceTool.new()
	mesh_builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring:=PackedVector3Array()
	var rough:=FastNoiseLite.new()
	rough.seed=738+index*84
	rough.frequency=.59
	rough.fractal_type=FastNoiseLite.FRACTAL_RIDGED
	rough.fractal_octaves=4
	const SECTORS:=48
	const BANDS:=24
	for layer in BANDS+1:
		var next:=PackedVector3Array()
		for i in SECTORS:
			var t:=float(layer)/BANDS
			if layer>0 and layer<BANDS: t+=rng.randf_range(-.014,.014)
			var angle:=TAU*i/SECTORS+.063*sin(t*5.+index)
			var noise:=rough.get_noise_3d(4.*cos(angle),t*height*.53,4.*sin(angle))
			var radius:=5.94*pow(1.-t,.74)*(.85+.24*noise+.092*cos(angle*5.+t*3.))
			next.append(Vector3.DOWN.lerp(tip,t)+Vector3(cos(angle),0,sin(angle))*radius)
		if layer>0:
			for i in SECTORS:
				var k:=(i+1)%SECTORS
				for tri in [[ring[i],ring[k],next[i]],[next[i],ring[k],next[k]]]:
					var n:Vector3=(tri[2]-tri[0]).cross(tri[1]-tri[0]).normalized()
					if n.is_zero_approx(): continue
					for vertex in tri:
						# Equal vertex attributes weld neighbouring rings for continuous snow.
						var height_ratio:=clampf((vertex.y+1.)/(tip.y+1.),0.,1.)
						mesh_builder.set_color(Color(height_ratio,0,0))
						mesh_builder.add_vertex(vertex)
		ring=next
	mesh_builder.index()
	mesh_builder.generate_normals()
	var rock:=MeshInstance3D.new()
	var stone:=Kit.worn(Color.WHITE,3)
	rock.mesh=mesh_builder.commit()
	rock.material_override=stone
	rock.position=base
	root.add_child(rock)

# Sites.load_zone / stream_zones owns the body and unloads all of its children.
func place_frontier(root:Node):
	var key:String=root.get_meta("zone","")
	if key in EXPEDITION:
		if key in DEPTHS: gallery(root,key)
		else: expedition_site(root,key)
		if key!="geode": Kit.refinish(root,key)
		return
	if key in OUTPOSTS:
		place_outpost(root,key)
		Kit.refinish(root,key)
		return
	if key not in P5: return
	var steel:=Color("424d55")
	var stripe:=Color("e4a745")
	var red:=Color("b33e32")
	match key:
		"radio":
			for side in [-1,1]:
				for z in [-1,1]:
					solid(root,Vector3(1.6*side,10,1.6*z),Vector3(.24,20,.24),steel)
				for j in 6:
					var h:=1.6+j*3.2
					var tilt:=PI/4 if j%2 else -PI/4
					S.box(root,Vector3(0,h,1.6*side),Vector3(.15,4.5,.15),red).rotation.z=tilt
					S.box(root,Vector3(1.6*side,h,0),Vector3(.15,4.5,.15),red).rotation.x=tilt
			S.box(root,Vector3.UP*20,Vector3(4,.35,4),steel)
			S.cone(root,Vector3.UP*23,.14,.06,6,red)
			S.cone(root,Vector3.UP*26,.23,.2,.5,Color("ff3520"),true)
			S.cone(root,Vector3(0,15,2),1.45,.35,.65,Color("d4dadb")).rotation.x=-1.1
			solid(root,Vector3(-3,1,2),Vector3(1.4,2,.9),steel)
			for j in 4: S.box(root,Vector3(-3.4+.26*j,1.6,2.46),Vector3(.16,.1,.05),stripe)
		"snow":
			for j in 7:
				var p:=Vector3(-15+5*j,0,-12+3*cos(j))
				var h:=10.+6.*sin(1.8*j)
				alpine_peak(root,p,h,j)
				S.collider(root,p+Vector3.UP*2,Vector3(5,5,5))
			for side in [-1,1]:
				solid(root,Vector3(side*6,1,5),Vector3(.22,2,.22),stripe)
				S.box(root,Vector3(side*6,1.6,5),Vector3(.24,.33,.24),red)
				Kit.streamer(root,Vector3(side*6,1.89,5),red,.87)
				for k in range(3):
					S.cone(root,Vector3(side*6,.39+k*.09,5),.248-k*.042,.213-k*.042,.092,steel)
			for k in 31:
				var point:=Vector3(sin(k*1.83)*16.,.0,-7.9+cos(k*.72)*2.)
				var boulder:=S.rock(root,point,Vector3(1.45+.58*cos(k),1.55+.89*sin(k*.31),1.22),steel)
				boulder.material_override=Kit.worn(Color.WHITE,3)
				boulder.rotation.z=.33*sin(k)
		"facility":
			for side in [-1,1]:
				solid(root,Vector3(7*side,2,0),Vector3(.5,4,16),steel)
				solid(root,Vector3(4.5*side,2,8),Vector3(5,4,.5),steel)
				solid(root,Vector3(5.9*side,1,-3),Vector3(1.4,2,5),Color("233139"))
				for j in 6: S.box(root,Vector3(5.16*side,1.6,-5+j*.75),Vector3(.1,.08,.4),stripe)
			solid(root,Vector3(0,2,-8),Vector3(14,4,.5),steel)
			solid(root,Vector3(0,4.3,0),Vector3(15,.65,17),steel)
			S.rock(root,Vector3(0,7.12,-1),Vector3(19,5,17),Color("61635b"))
			S.box(root,Vector3.ZERO,Vector3(14,.06,16),Color("253339"))
			for side in [-1,1]:
				S.box(root,Vector3(side*1.6,.04,0),Vector3(.1,.015,16),stripe)
				S.box(root,Vector3(side*2.1,2,8.28),Vector3(.18,4,.08),stripe)
			for j in 2:
				var lamp:=OmniLight3D.new()
				lamp.position=Vector3(0,3.45,5-j*9)
				lamp.light_color=Color("f47645") if j==0 else Color("89cdff")
				lamp.light_energy=3.85
				lamp.omni_range=9
				lamp.set_meta("ceiling_lamp",true)
				lamp.shadow_enabled=local_shadows
				root.add_child(lamp)
				S.box(root,lamp.position+Vector3.UP*.32,Vector3(2,.12,.32),lamp.light_color)
		"helipad":
			S.box(root,Vector3.ZERO,Vector3(13,.08,13),steel)
			for side in [-1,1]:
				S.box(root,Vector3(1.65*side,.05,0),Vector3(.72,.02,6),Color.WHITE)
				for z in [-1,1]:
					S.cone(root,Vector3(side*6,.17,z*6),.15,.12,.3,stripe,true)
			S.box(root,Vector3.UP*.05,Vector3(3,.02,.7),Color.WHITE)
			for j in 40:
				var a:=j*TAU/40
				S.box(root,Vector3(0,.05,5).rotated(Vector3.UP,a),Vector3(.8,.02,.23),stripe).rotation.y=a
			for j in 3:
				var p:=Vector3(8,.65,j-1)
				S.cone(root,p,.43,.43,1.3,red)
				S.cone(root,p,.44,.44,.24,stripe)
				S.collider(root,p,Vector3(.8,1.3,.8))

	if key=="radio": Kit.radio(root)
	Kit.refinish(root,key)
	if key=="facility": Kit.facility(root)
	if key=="helipad": Kit.airfield(root)

func place_outpost(root:StaticBody3D,key:String):
	var paint:Color=OUTPOSTS[key][3]
	var steel:=Color("343f47")
	for side in [-1,1]:
		for z in [-2,2]:
			solid(root,Vector3(3*side,1.6,z),Vector3(.2,3.2,.2),steel)
			S.box(root,Vector3(3*side,1.4,z),Vector3(.22,.3,.22),paint)
		solid(root,Vector3(3*side,.56,0),Vector3(.15,1.12,4),paint.darkened(.45))
	solid(root,Vector3(0,1.55,-2),Vector3(6,3.1,.2),steel)
	solid(root,Vector3(0,3.24,0),Vector3(7,.24,5.6),paint)
	for j in 11:
		S.box(root,Vector3(j*.64-3.2,3.39,0),Vector3(.07,.08,5.6),steel)
	var plaque:=Label3D.new()
	plaque.text=valley.title(key).to_upper()
	plaque.font_size=52
	plaque.pixel_size=.008
	plaque.position=Vector3(0,2.46,-1.84)
	root.add_child(plaque)
	S.cone(root,Vector3(-3,4.9,-2),.09,.045,4.,steel)
	S.cone(root,Vector3(-3,7,-2),.16,.16,.25,paint,true)
	match key:
		"north":
			S.cone(root,Vector3(-3,5.3,-1.64),1.,.26,.52,Color("cec4b3")).rotation.x=-1.
			for x in [-2,2]:
				solid(root,Vector3(x,.9,-1),Vector3(1,1.8,.7),steel.lightened(.15))
				for j in 5: S.box(root,Vector3(x,.52+j*.23,-.63),Vector3(.65,.055,.04),paint)
		"east":
			for x in [-2,2]:
				for j in 3:
					var at:=Vector3(x,.6,j-1)
					S.cone(root,at,.44,.44,1.2,paint)
					S.cone(root,at,.45,.45,.21,steel)
					S.collider(root,at,Vector3(.88,1.2,.88))
		"south":
			for span in [Vector3(.26,1,.1),Vector3(1,.26,.1)]: S.box(root,Vector3(0,1.4,-1.8),span,Color("ed5546"))
			for x in [-2,2]:
				solid(root,Vector3(x,.38,0),Vector3(1,.76,2.5),Color("cec6ab"))
				S.box(root,Vector3(x,.84,-.88),Vector3(.88,.16,.48),paint)
		"west":
			solid(root,Vector3(0,.51,-1.3),Vector3(5,1.02,1),Color("79563b"))
			for j in 6: S.box(root,Vector3(j*.62-1.6,1.15,-1.3),Vector3(.48,.26,.62),steel.lightened(.25))

func clear_at(p: Vector3, radius: float) -> bool:
	if valley.in_pool(p,radius): return false
	p.y=0
	if stream and maxf(absf(p.x),absf(p.z))>99 and valley.reserve(p,radius): return false
	for pos in obstacles.values():
		if pos.distance_to(p)<radius+0.7: return false
	for tree in trees:
		if tree.distance_to(p) < radius:
			return false
	for obj in $Items.get_children():
		if (obj.position*Vector3(1,0,1)).distance_to(p) < radius:
			return false
	return true

func item(id: int, kind: String, p: Vector3):
	var obj := StaticBody3D.new()
	obj.name = "R%d" % id
	obj.position = valley.seat(p)
	obj.collision_layer = 2
	obj.add_to_group(kind)
	obj.set_meta("loot",kind)
	$Items.add_child(obj)
	if kind=="supplies":
		obj.rotation.y = .82 if id==203 else id*2.398
		preload("res://scripts/supply.gd").place(obj)
		obj.basis=valley.slope(p)*obj.basis
		seat_model(obj,.026)
		return
	preload("res://scripts/models.gd").loot(obj,kind)
	if kind=="wood":
		obj.basis=valley.slope(p)*Basis(Vector3.UP,cos(id*2.4)*.81)
		S.collider(obj,Vector3.UP*0.21,Vector3(1.1,0.42,0.40))
	else:
		S.collider(obj,Vector3.UP*0.27,Vector3(0.86,0.54,0.82))

func daylight(phase: float):
	$Sky.apply(phase)

func fell(key: String,animate: bool):
	if stream and key.begins_with("T_"): stream.cut(key)
	if not nodes.has(key): return
	var body = nodes[key]
	nodes.erase(key)
	trees.erase(body.position*Vector3(1,0,1))
	obstacles.erase(key)
	body.collision_layer=0
	for part in crowns.get(key,[]):
		part[0].set_instance_transform(part[1],Transform3D(Basis.IDENTITY,Vector3.DOWN*200))
		if animate:
			var tr: Transform3D = part[2]
			tr.origin-=body.position
			var layer:=Art.part(body,"Crown")
			layer.transform=tr
			for surface in layer.mesh.get_surface_count():
				var mat=layer.mesh.surface_get_material(surface).duplicate()
				mat.albedo_color=part[3]
				layer.set_surface_override_material(surface,mat)
	crowns.erase(key)
	if not animate:
		body.queue_free()
		return
	if body.get_meta("kind")=="pine":
		# Devrilirken dönen AABB yüzünden gövde bir kareliğine kaybolmasın.
		if body.has_node("ScotsPine"):
			body.get_node("ScotsPine").visibility_range_end=0.
			body.get_node("DistantPine").hide()
		Pine.fall(body)
		return
	var tween = body.create_tween()
	tween.tween_property(body,"position:y",body.position.y+.2,0.10)
	tween.tween_property(body,"position:y",body.position.y-2.2,0.48)
	tween.tween_callback(body.queue_free)

const MASK_SIZE := 512

func path_distance(p: Vector3) -> float:
	return absf(p.x+sin(p.z*.34)*1.2)

func ground_weights() -> Texture2D:
	var noise := FastNoiseLite.new()
	noise.seed=current_seed
	noise.frequency=.126
	noise.fractal_octaves=3
	var mask := Image.create(MASK_SIZE,MASK_SIZE,false,Image.FORMAT_RGBA8)
	var scale_px := MASK_SIZE/200.0
	# Önce ağaçların altına iğne, kayaların çevresine yosun biriktir.
	for body in nodes.values():
		var pine: bool = body.get_meta("kind")=="pine"
		if not pine and not body.has_node("FarCrag"): continue
		var center := (Vector2(body.position.x,body.position.z)+Vector2.ONE*100.0)*scale_px
		var radius := (3.9 if pine else 3.0)*scale_px
		for y in range(maxi(0,floori(center.y-radius)),mini(MASK_SIZE,ceili(center.y+radius))):
			for x in range(maxi(0,floori(center.x-radius)),mini(MASK_SIZE,ceili(center.x+radius))):
				var t := 1.0-smoothstep(.0,radius,center.distance_to(Vector2(x+.5,y+.5)))
				var pixel := mask.get_pixel(x,y)
				if pine: pixel.g=maxf(pixel.g,t)
				else: pixel.b=maxf(pixel.b,t)
				mask.set_pixel(x,y,pixel)
	for y in MASK_SIZE:
		var z := (y+.5)/scale_px-100.0
		for x in MASK_SIZE:
			var u := (x+.5)/scale_px-100.0
			var patch := noise.get_noise_2d(u,z)
			var pixel := mask.get_pixel(x,y)
			var road := 1.0-smoothstep(.47,1.35,path_distance(Vector3(u,0,z))+.27*patch)
			var moss := maxf(pixel.b,smoothstep(.05,.58,patch))
			var litter := maxf(pixel.g,.12+.55*smoothstep(.05,.55,-patch))
			var blend := Vector3(.47,litter*1.55,moss*1.24)
			blend*=(1.0-road)/(blend.x+blend.y+blend.z)
			mask.set_pixel(x,y,Color(blend.x,blend.y,blend.z,road))
	mask.generate_mipmaps()
	return ImageTexture.create_from_image(mask)

var scatter_cells: Array[MultiMeshInstance3D] = []

func scatter_lod():
	for cell in scatter_cells:
		thin(cell)
		var stone: bool = cell.get_meta("scatter")=="stone"
		cell.visibility_range_end=([10.0,14.0,18.0] if stone else [13.0,18.0,23.0])[lod_quality]
		cell.visibility_range_end_margin=1.0

func twig_segment(tool: SurfaceTool, start: Vector3, end: Vector3, base: float, tip: float):
	var segment := CylinderMesh.new()
	segment.radial_segments=6
	segment.rings=0
	segment.bottom_radius=base
	segment.top_radius=tip
	segment.height=start.distance_to(end)
	var axis := Basis(Quaternion(Vector3.UP,start.direction_to(end)))
	tool.append_from(segment,0,Transform3D(axis,(start+end)*.5))

func litter_mesh(kind: String) -> Mesh:
	if kind=="shrub": return Art.geometry("Crown")
	if kind=="stone": return Flora.pebble()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	match kind:
		"root":
			twig_segment(tool,Vector3.ZERO,Vector3(.48,.055,.10),.135,.077)
			twig_segment(tool,Vector3(.46,.053,.10),Vector3(.92,.019,-.06),.08,.044)
			twig_segment(tool,Vector3(.90,.019,-.06),Vector3(1.43,-.04,.12),.045,.012)
			twig_segment(tool,Vector3(.47,.036,.10),Vector3(.79,-.02,.43),.043,.009)
		"cone":
			for i in 6:
				var r := .024+.024*sin(PI*(i+.5)/6.0)
				var p := Vector3(i*.022,.031,0)
				twig_segment(tool,p,p+Vector3.RIGHT*.036,r,r*.5)
		"branch":
			twig_segment(tool,Vector3.ZERO,Vector3(.53,.02,.04),.033,.02)
			twig_segment(tool,Vector3(.51,.02,.04),Vector3(.82,.005,-.07),.02,.012)
			twig_segment(tool,Vector3(.36,.015,.025),Vector3(.64,.012,.24),.015,.007)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.roughness=.94
	tool.set_material(mat)
	return tool.commit()

func scatter(style: RandomNumberGenerator):
	var counts := {"root":trees.size()*4,"cone":2800,"stone":4600,"shrub":780,"branch":1250}
	var tints := {"root":"614128","cone":"754529","stone":"878171","shrub":"779753","branch":"865d39"}
	for kind in counts:
		var mesh := litter_mesh(kind)
		var cells := {}
		for i in counts[kind]:
			var span := 32.0 if i<counts[kind]*.35 else 98.0
			var p := Vector3(style.randf_range(-span,span),.008,style.randf_range(-span,span))
			var yaw := style.randf()*TAU
			var size := Vector3.ONE*style.randf_range(.65,1.25)
			match kind:
				"root":
					p=trees[i%trees.size()]
					yaw=TAU*floorf(float(i)/trees.size())*.25+style.randf_range(-.47,.47)
					if path_distance(p+Vector3.RIGHT.rotated(Vector3.UP,yaw)*size.x)<1.1: continue
				"cone":
					if not trees.is_empty():
						p=trees[style.randi_range(0,trees.size()-1)]+Vector3.RIGHT.rotated(Vector3.UP,style.randf()*TAU)*style.randf_range(.55,3.5)
				"stone": size*=Vector3(.18,.095,.14)*style.randf_range(.35,1.5)
				"shrub":
					size*=Vector3(.49,.65,.49)
					p.y=size.y*.37
			if path_distance(p)<1.1 or p.length_squared()<12.0 or maxf(absf(p.x),absf(p.z))>99.0: continue
			var cell := Vector2i(floori(p.x/16.0),floori(p.z/16.0))
			if not cells.has(cell): cells[cell]=[]
			p.y+=valley.height(p)
			var pose := Transform3D(valley.slope(p)*Basis(Vector3.UP,yaw).scaled_local(size),p)
			var tint := Color(tints[kind]).darkened(style.randf_range(.0,.32))
			cells[cell].append([pose,tint.srgb_to_linear()])
		for cell in cells:
			var parts: Array = cells[cell]
			var mm := MultiMesh.new()
			mm.transform_format=MultiMesh.TRANSFORM_3D
			mm.use_colors=true
			mm.mesh=mesh
			mm.instance_count=parts.size()
			for i in parts.size():
				mm.set_instance_transform(i,parts[i][0])
				mm.set_instance_color(i,parts[i][1])
			var group := MultiMeshInstance3D.new()
			group.set_meta("scatter",kind)
			if kind=="shrub": group.material_override=$Sky.leaf_surface(1)
			group.multimesh=mm
			group.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			$Terrain.add_child(group)
			scatter_cells.append(group)
	scatter_lod()

# Yakın nesnelerde zemine temas gölgesini tek bir MultiMesh ile güçlendir.
func contact_shadows():
	var tex:=GradientTexture2D.new()
	tex.width=64
	tex.height=64
	tex.fill=GradientTexture2D.FILL_RADIAL
	tex.fill_from=Vector2(0.5,0.5)
	tex.fill_to=Vector2(1,0.5)
	tex.gradient=Gradient.new()
	tex.gradient.offsets=PackedFloat32Array([0.0,0.34,0.64,1.0])
	tex.gradient.colors=PackedColorArray([Color("0e0903aa"),Color("0e090380"),Color("0e090331"),Color("0e090300")])
	var mat:=StandardMaterial3D.new()
	mat.albedo_texture=tex
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	var plane:=PlaneMesh.new()
	plane.size=Vector2.ONE
	plane.material=mat
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.mesh=plane
	var actors:Array=nodes.values()+$Items.get_children()
	mm.instance_count=actors.size()
	for i in actors.size():
		var body:Node3D=actors[i]
		var kind:String=body.get_meta("kind","") if body.has_meta("kind") else body.get_meta("loot","")
		var dims:Vector3={"pine":Vector3(2.9,1,2.9),"log":Vector3(4.2,1,1.6),
			"rock":Vector3(3.8,1,3.35),"wood":Vector3(1.8,1,0.85),"water":Vector3(0.82,1,0.82)}.get(kind,Vector3(1.47,1,1.32))
		mm.set_instance_transform(i,Transform3D((valley.slope(body.position)*Basis(Vector3.UP,body.rotation.y)).scaled_local(dims),body.position+Vector3.UP*.016))
		body.tree_exiting.connect(mm.set_instance_transform.bind(i,Transform3D(Basis.IDENTITY,Vector3.DOWN*4)))
	var group:=MultiMeshInstance3D.new()
	group.name="Contacts"
	group.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	group.multimesh=mm
	$Terrain.add_child(group)

func light_bar(root:Node3D,at:Vector3,span:Vector3,tint:Color):
	var mesh:=BoxMesh.new()
	mesh.size=span
	S.mesh(root,mesh,at,tint,true)

func marker(root:Node3D,at:Vector3,caption:String,tint:Color,yaw:=0.):
	var sign:=Label3D.new()
	sign.text=caption
	sign.double_sided=false
	sign.font_size=54
	sign.pixel_size=.009
	sign.modulate=tint
	sign.outline_size=12
	sign.position=at
	sign.rotation.y=yaw
	sign.visibility_range_end=62.
	root.add_child(sign)

func gallery(root:StaticBody3D,key:String):
	var crystal:=key=="geode"
	var steel:=Color("344351")
	var pale:=Color("9aabab")
	var accent:=Color("53edff") if crystal else Color("ffac42")
	var shell:=Color("413a43") if crystal else Color("49565e")
	var site=stream.sites
	# İki girişte de görüş çizgisini ve orta şeridi açık bırak.
	solid(root,Vector3(0,7.6,0),Vector3(19,5.2,48),shell)
	for j in 9:
		site.cliff(root,Vector3(0,10.,j*5.-20.),Vector3(25.,8.+sin(j),11.))
	for side in [-1,1]:
		solid(root,Vector3(8.6*side,5.,0),Vector3(1.6,11.,48),shell)
		for j in 10:
			site.cliff(root,Vector3(13.*side,6.,j*5.-22.5),Vector3(10.,14.,10.))
		for j in 4:
			var dz:float=28.+8.*j
			for x in [-1,1]:
				var y:float=(dz-20.)*.375
				S.box(root,Vector3(x*4.,y+.68,side*dz),Vector3(.18,1.55,.18),steel)
				S.cone(root,Vector3(x*4.,y+1.55,side*dz),.13,.13,.26,accent,true)
		var yaw:=0. if side==1 else PI
		S.box(root,Vector3(0,4.46,side*24.08),Vector3(13.,1.1,.23),steel)
		marker(root,Vector3(0,4.47,side*24.23),EXPEDITION[key][0].to_upper(),accent,yaw)
		marker(root,Vector3(0,4.,side*19.7),"GÜNEY  /  ÇIKIŞ" if side==1 else "KUZEY  /  ÇIKIŞ",accent,PI-yaw)
		for x in [-1,1]:
			solid(root,Vector3(x*5.8,2.,side*23.8),Vector3(3.9,5.,1.1),steel)
		for j in 6:
			var z:=j*8.-20.
			if crystal:
				site.cliff(root,Vector3(side*7.9,2.3,z),Vector3(2.9,7.4,7.8))
				for shard in 3:
					var h:=1.2+.65*shard
					var point:=Vector3(side*6.36,h*.46,z+shard*.49)
					var gem:=S.cone(root,point,.29,.17,h,[Color("3393ab"),Color("4162ae"),Color("107e91")][shard])
					gem.rotation.z=side*.13*(shard-1)
					S.cone(root,point+gem.basis.y*h*.6,.18,0,h*.21,accent,true).rotation=gem.rotation
			else:
				S.box(root,Vector3(side*7.55,2.48,z),Vector3(.43,4.94,7.93),pale.darkened(.42))
				S.box(root,Vector3(side*7.28,1.33,z),Vector3(.06,.25,7.92),accent)
				for y in [2.7,3.2]:
					S.cone(root,Vector3(side*7.,y,z),.17,.17,8.,steel).rotation.x=PI*.5
		for z in [-18,0,18]:
			var x:float=side*3.7
			if not crystal:
				solid(root,Vector3(side*6.6,2.5,z),Vector3(.49,5.,.62),steel)
				S.box(root,Vector3(x,4.82,z),Vector3(7.5,.36,.52),steel)
			light_bar(root,Vector3(x,4.53,z),Vector3(2.6,.14,.29),accent)
			site.lamp(root,Vector3(x,3.7,z),accent,12.)
	for z in [-12,12]:
		var x:=3. if z<0 else -3.
		solid(root,Vector3(x,1.77,z),Vector3(2.,3.54,1.),shell)
		light_bar(root,Vector3(x,1.7,z),Vector3(2.04,.15,1.04),accent)
	if crystal:
		for j in 12:
			var z:=-22.+4.*j
			site.cliff(root,Vector3(0,5.94,z),Vector3(16.,3.2+.5*sin(j),6.))
			for x in [-1,1]:
				var tip:=Vector3(x*(1.6+sin(j*2.+x)),4.52,z)
				S.cone(root,tip,.025,.49,1.38+.58*sin(j+x),shell)
				S.rock(root,Vector3(x*(5.75+.34*sin(j)),.11,z),Vector3(.93,.59,.88),shell)
	else:
		for j in 20:
			var z:=-19.+2.*j
			S.box(root,Vector3(0,-.034,z),Vector3(15.6,.104,1.978),steel.lightened(.13+.025*(j%2)))
			for side in [-1,1]:
				S.box(root,Vector3(side*1.52,.023,z),Vector3(.093,.009,1.47),accent)
		for side in [-1,1]:
			for j in 4:
				var z:=-15.+j*10.
				S.box(root,Vector3(side*2.6,4.76,z),Vector3(.48,.38,9.92),steel)
				light_bar(root,Vector3(side*2.6,4.55,z),Vector3(.18,.05,2.),accent)
			for j in [-1,1]:
				var post:=Vector3(side*6.6,1.3,j*6.)
				solid(root,post,Vector3(1.17,2.6,3.6),steel)
				for slot in 4:
					var face:=post+Vector3(-side*.594,0.,slot*.86-1.29)
					S.box(root,face,Vector3(.06,2.49,.8),pale.darkened(.35))
					light_bar(root,face+Vector3(-side*.04,.83,0),Vector3(.025,.09,.38),accent)
	var sign_x:float=-5. if crystal else 5.
	for side in [-1,1]:
		marker(root,Vector3(sign_x,2.18,side*.08),"MERKEZ  /  02",accent,0. if side==1 else PI)
		marker(root,Vector3(-side*sign_x,1.88,side*14.),"GÜNEY" if side==1 else "KUZEY",accent,PI if side==1 else 0.)

func expedition_site(root:StaticBody3D,key:String):
	var metal:=Color("35434a")
	var timber:=Color("895532")
	var amber:=Color("ffc16c")
	var red:=Color("a03d2c")
	var canvas:=Color("d5c197")
	match key:
		"rail":
			for side in [-1,1]:
				S.box(root,Vector3(4.+side*.85,.09,0),Vector3(.14,.16,31.),metal)
				for z in [-6.,2.,6.]:
					solid(root,Vector3(-3.+side*2.47,1.8,z),Vector3(.21,3.6,.21),timber)
			for j in 23:
				S.box(root,Vector3(4.,.025,j*1.33-14.6),Vector3(2.68,.08,.31),timber)
			solid(root,Vector3(-3,3.6,0),Vector3(7.,.29,15.),metal)
			solid(root,Vector3(4.,1.94,-5),Vector3(3.12,2.6,10.),red)
			S.box(root,Vector3(4.,3.3,-5),Vector3(3.36,.22,10.14),metal)
			for side in [-1,1]:
				for j in 9:
					S.box(root,Vector3(4.+side*1.58,1.94,-9.+j),Vector3(.1,2.55,.1),timber)
				for z in [-9.,-7.7,-2.3,-1.]:
					S.cone(root,Vector3(4.+side*.94,.57,z),.48,.48,.32,metal).rotation.z=PI*.5
			marker(root,Vector3(-3,3.1,6.1),"SON DURAK   •   06",amber)
		"lookout":
			for side in [-1,1]:
				for x in [-1,1]:
					solid(root,Vector3(2.7*x,4.,side*2.7),Vector3(.4,8.,.4),timber)
					for h in [2.,6.]:
						S.box(root,Vector3(side*2.7,h,0),Vector3(.18,.18,6.48),timber).rotation.x=x*.6
			solid(root,Vector3(0,8.,0),Vector3(7.,.52,7.),timber)
			S.box(root,Vector3(0,9.2,0),Vector3(5.,2.4,5.),red)
			light_bar(root,Vector3(0,9.8,0),Vector3(5.1,1.,5.1),amber)
			S.cone(root,Vector3(0,11.3,0),5.,.24,1.8,metal)
			S.cone(root,Vector3(0,13.,0),.1,.08,3.,metal)
			S.cone(root,Vector3(0,14.6,0),.16,.16,.28,Color.RED,true)
			marker(root,Vector3(0,7.6,3.6),"GÖZETLEME  /  03",amber)
		"cordon":
			for side in [-1,1]:
				var x:float=side*5.
				for j in [-1,1]:
					solid(root,Vector3(x+j*2.5,1.,0),Vector3(.21,2.,9.),canvas)
					S.box(root,Vector3(x+j*1.34,2.66,0),Vector3(3.18,.21,9.2),canvas).rotation.z=-j*.5
				solid(root,Vector3(x,1.,-4.45),Vector3(5.,2.,.18),canvas)
				for w in [Vector3(1.2,.29,.1),Vector3(.29,1.2,.1)]:
					S.box(root,Vector3(x,1.2,-4.3),w,red)
				solid(root,Vector3(side*3.,1.86,9.),Vector3(.32,3.72,.32),metal)
				for j in 4:
					solid(root,Vector3(side*(5.+j*3.25),.4,9.),Vector3(3.,.8,.65),metal)
			S.box(root,Vector3(0,3.48,9.),Vector3(6.4,.92,.32),red)
			marker(root,Vector3(0,3.48,9.2),"KARANTİNA",Color.WHITE)
	stream.sites.lamp(root,Vector3(0,2.6,1),amber,9.)

# Canlı finalin geçici işaretleri. Kamp yüklenirken tekrar oynatılmaz.
func finale(result:int,sound):
	var fx:=Node3D.new()
	fx.name="LastSignal"
	add_child(fx)
	fx.position=valley.zones.helipad
	var tint:Color=[Color("ffb65c"),Color("ff533d"),Color("53f4db")][result-1]
	var pulse:OmniLight3D=stream.sites.lamp(fx,Vector3.UP*2.,tint,18.)
	var anim:=fx.create_tween()
	for j in 3:
		anim.tween_property(pulse,"light_energy",6.,.32)
		anim.tween_property(pulse,"light_energy",.3,.45)
	if result==2:
		for j in 12:
			var spot:=Vector3(5.,.12,0).rotated(Vector3.UP,TAU*j/12.)
			var ember:=S.cone(fx,spot,.085,.014,.36,tint,true)
			ember.create_tween().tween_property(ember,"position:y",2.5+.2*j,2.3)
		anim.tween_interval(2.)
	else:
		var craft:=Node3D.new()
		craft.name="Craft"
		fx.add_child(craft)
		craft.position=Vector3(-9,12,-37)
		var engine:=AudioStreamPlayer3D.new()
		var pcm:=AudioStreamWAV.new()
		pcm.mix_rate=12000
		pcm.format=AudioStreamWAV.FORMAT_16_BITS
		pcm.loop_mode=AudioStreamWAV.LOOP_FORWARD
		pcm.loop_end=12000
		var samples:=PackedByteArray()
		samples.resize(24000)
		for j in 12000:
			var t:=TAU*j/12000.
			var blade:=pow(.5+.5*cos(14.*t),3.)
			samples.encode_s16(j*2,int(5800.*((.34+blade)*(sin(78.*t)+.43*sin(121.*t))+.14*sin(362.*t))))
		pcm.data=samples
		engine.stream=pcm
		engine.unit_size=10.
		engine.max_distance=65.
		engine.name="Engine"
		engine.bus="Effects"
		craft.add_child(engine)
		if not sound.muted: engine.play()
		var paint:=Color("354746")
		var dark:=Color("132023")
		S.rock(craft,Vector3.ZERO,Vector3(2.85,2.7,5.4),paint)
		S.rock(craft,Vector3(0,.28,1.16),Vector3(2.56,2.08,3.17),dark)
		S.cone(craft,Vector3(0,.2,-4.),.16,.69,5.6,paint).rotation.x=PI*.5
		S.box(craft,Vector3(0,.79,-6.45),Vector3(.18,2.,.79),paint).rotation.x=-.39
		S.cone(craft,Vector3.UP*1.46,.11,.12,1.,dark)
		for side in [-1,1]:
			S.box(craft,Vector3(side*1.27,.14,.35),Vector3(.13,1.14,1.64),dark)
			S.box(craft,Vector3(side*1.31,-.39,.35),Vector3(.12,.15,1.81),tint)
		light_bar(craft,Vector3(0,-.47,2.48),Vector3(.7,.17,.13),tint)
		var rotor:=Node3D.new()
		craft.add_child(rotor)
		rotor.position.y=1.9
		for side in [-1,1]:
			S.box(craft,Vector3(side*1.08,-1.52,0),Vector3(.13,.13,4.),dark)
			for z in [-1,1]:
				S.box(craft,Vector3(side*.9,-1.13,z),Vector3(.1,.85,.1),dark).rotation.z=side*.4
			S.box(rotor,Vector3(side*2.87,0,0),Vector3(5.7,.09,.29),dark)
			S.box(rotor,Vector3(0,0,side*2.87),Vector3(.29,.09,5.7),dark)
			S.cone(craft,Vector3(side*1.4,0,0),.12,.12,.19,tint,true)
		var spin:=rotor.create_tween().set_loops()
		spin.tween_property(rotor,"rotation:y",TAU,.28).from(0.)
		anim.tween_property(craft,"position",Vector3(0,4.8,-11.),4.).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		anim.tween_interval(3.)
		anim.tween_property(craft,"position",Vector3(0,26,64),5.).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	anim.tween_callback(fx.queue_free)
