extends RefCounted
const LIBRARY=preload("res://art/salvage.glb")
static var library:={}

static func geometry(key:String)->Mesh:
	if library.is_empty():
		var parts=LIBRARY.instantiate()
		for part in parts.get_children():
			if part is MeshInstance3D: library[str(part.name)]=part.mesh
		parts.free()
		library["Litter"]=preload("res://scripts/forest_detail.gd").litter()
	return library[key]

static func piece(parent:Node,key:String,at:=Vector3.ZERO,first_person:=false)->MeshInstance3D:
	var part:=MeshInstance3D.new()
	part.mesh=geometry(key)
	part.position=at
	part.name=key
	if first_person:
		part.layers=1<<10
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		part.visibility_range_end=83.
	parent.add_child(part)
	return part

const S=preload("res://scripts/shapes.gd")
static var finishes:={}

static func worn(tint:Color,style:=0)->ShaderMaterial:
	var key:=Vector2i(tint.to_rgba32(),style)
	if not finishes.has(key):
		var mat:=ShaderMaterial.new()
		mat.shader=preload("res://shaders/salvage.gdshader")
		mat.set_shader_parameter("paint",tint)
		mat.set_shader_parameter("style",style)
		mat.set_shader_parameter("grain",preload("res://art/Understory.png"))
		mat.set_shader_parameter("pits",preload("res://art/outcrop_Schist.png"))
		finishes[key]=mat
	return finishes[key]

static func refinish(root:Node,key:String):
	for child in root.get_children():
		if not child is MeshInstance3D or not child.material_override is StandardMaterial3D: continue
		var base:StandardMaterial3D=child.material_override
		if base.shading_mode==BaseMaterial3D.SHADING_MODE_UNSHADED: continue
		var style:=0
		if child.mesh is BoxMesh:
			var size:Vector3=child.mesh.size
			if size.y>3. and maxf(size.x,size.z)>2.5: style=1
			if size.x>4. and size.z>4. and size.y<.2: style=2
		elif not child.mesh is CylinderMesh: continue
		var color:=base.albedo_color
		if key=="facility" and style==2: color=Color("606462")
		child.material_override=worn(color,style)

static func letters(parent:Node,at:Vector3,legend:String,scale_m:float,ink:=Color("fff1c7"),angle:=0.)->Label3D:
	var plate:=Label3D.new()
	plate.text=legend
	plate.font_size=86
	plate.outline_size=3
	plate.position=at
	plate.pixel_size=scale_m/86.
	plate.modulate=ink
	plate.rotation.z=angle
	plate.double_sided=false
	plate.visibility_range_end=42.
	parent.add_child(plate)
	return plate

static func lamp(parent:Node,p:Vector3,color:Color,energy:float,radius:float)->OmniLight3D:
	var light:=OmniLight3D.new()
	light.position=p
	light.light_color=color
	light.light_energy=energy
	light.omni_range=radius
	light.distance_fade_enabled=true
	light.distance_fade_begin=23.
	light.distance_fade_length=12.
	parent.add_child(light)
	return light

static func ore_cart(root:Node3D):
	var cart:=Node3D.new()
	root.add_child(cart)
	cart.position=Vector3(1.47,.01,-.56)
	cart.rotation=Vector3(.04,-.21,-.12)
	var rust:=Color("834932")
	var iron:=Color("34302d")
	S.box(cart,Vector3(0,.39,0),Vector3(.99,.14,1.58),iron)
	for side in [-1,1]:
		var panel:=S.box(cart,Vector3(side*.5,.76,0),Vector3(.054,.71,1.55),rust)
		panel.rotation.z=-side*.17
		S.box(cart,Vector3(0,.76,.76*side),Vector3(1.08,.71,.06),rust)
		S.box(cart,Vector3(.56*side,1.1,0),Vector3(.08,.08,1.62),iron)
		for end in [-1,1]:
			S.cone(cart,Vector3(.45*side,.21,.5*end),.2,.2,.13,iron).rotation.z=PI*.5
			S.cone(cart,Vector3(.52*side,.21,.5*end),.062,.062,.08,rust).rotation.z=PI*.5
			S.box(cart,Vector3(.53*side,.76,.59*end),Vector3(.06,.7,.073),iron).rotation.z=-side*.17
	for i in 9:
		S.rock(cart,Vector3((i%3-1)*.31,1.03+.06*sin(i),(.0+floori(i/3.)-1)*.45),Vector3(.45,.35,.54),iron)
	refinish(cart,"mine")
	letters(cart,Vector3(0,.77,.8),"M  /  06",.19)

static func controls(room:Node):
	var desk:=Node3D.new()
	room.add_child(desk)
	desk.position=Vector3(-3.62,.04,-2.8)
	desk.rotation.y=.39
	var iron:=Color("353f40")
	S.box(desk,Vector3(0,.46,0),Vector3(1.96,.92,.81),iron)
	S.box(desk,Vector3(0,.95,.11),Vector3(2.13,.12,1.1),Color("77796a"))
	for x in [-.5,.5]:
		S.box(desk,Vector3(x,1.34,-.21),Vector3(.95,.69,.21),iron)
		S.box(desk,Vector3(x,1.35,-.094),Vector3(.83,.52,.024),Color("0e2623"))
		for j in 11:
			var h:=.055+.28*absf(sin(j*.61+x))
			S.box(desk,Vector3(x+(j-5)*.068,1.15+h*.5,-.076),Vector3(.04,h,.009),Color("64baa0"))
		for j in 6:
			S.cone(desk,Vector3(x+(j-2.5)*.132,1.036,.32),.044,.041,.061,Color("bc542d") if j==0 else iron)
	letters(desk,Vector3(0,.72,.412),"B06   /   BASINÇ",.123)
	refinish(desk,"facility")
	var valve:=Vector3(-5.11,1.27,.83)
	line_between(room,valve+Vector3(-1.65,0,0),valve,.104,iron)
	S.cone(room,valve,.164,.164,.077,Color("973d29")).rotation.z=PI*.5
	var vapor:=CPUParticles3D.new()
	vapor.position=valve+Vector3.RIGHT*.055
	vapor.amount=20
	vapor.lifetime=1.39
	vapor.direction=Vector3.RIGHT
	vapor.gravity=Vector3(.03,1.38,0)
	vapor.initial_velocity_min=.48
	vapor.initial_velocity_max=.98
	vapor.scale_amount_curve=Curve.new()
	vapor.scale_amount_curve.add_point(Vector2(0,.15))
	vapor.scale_amount_curve.add_point(Vector2(1,1.3))
	var quad:=QuadMesh.new()
	var mist:=StandardMaterial3D.new()
	mist.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mist.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
	mist.vertex_color_use_as_albedo=true
	var haze:=GradientTexture2D.new()
	haze.fill=GradientTexture2D.FILL_RADIAL
	haze.fill_from=Vector2(.5,.5)
	haze.fill_to=Vector2(1,.5)
	haze.gradient=Gradient.new()
	haze.gradient.colors=PackedColorArray([Color.WHITE,Color(1,1,1,0)])
	mist.albedo_texture=haze
	quad.material=mist
	vapor.mesh=quad
	vapor.color_ramp=Gradient.new()
	vapor.color_ramp.colors=PackedColorArray([Color(.78,.91,1,.33),Color(1,1,1,0)])
	vapor.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	room.add_child(vapor)

static func facility(room:Node):
	controls(room)
	piece(room,"Bank")
	piece(room,"Hatch",Vector3(0,.034,-7.61))
	letters(room,Vector3(-1.21,1.668,-7.39),"TECRİT",.324)
	letters(room,Vector3(1.21,1.668,-7.39),"B  /  06",.324)
	for side in [-1,1]:
		var fan:=piece(room,"Vent",Vector3(4.65*side,2.88,-7.24))
		fan.scale=Vector3.ONE*.78
		var spin:=fan.create_tween().set_loops()
		spin.tween_property(fan,"rotation:z",TAU*side,2.7 if side>0 else 4.15).as_relative()
		var side_color:=Color("ff612b") if side<0 else Color("5ccdfa")
		lamp(room,Vector3(side*4.3,2.47,-5.8),side_color,3.8,5.8)
		for i in range(4):
			var rack:=piece(room,"Rack",Vector3(side*5.172,.045,-4.88+1.22*i))
			rack.rotation.y=-side*PI*.5
		var emblem:=letters(room,Vector3(side*5.82,1.46,-.458),"0"+str(2+side),.52)
		emblem.modulate=side_color
		for i in 3:
			var pos:=Vector3(side*3.59,3.76,5.-i*5.)
			S.box(room,pos,Vector3(.57,.135,2.13),Color("141a1a"))
			for row in [-1,1]:
				var strip:=BoxMesh.new()
				strip.size=Vector3(.072,.047,1.83)
				S.mesh(room,strip,pos+Vector3(.125*row,-.097,0),side_color,true)
		for i in 6:
			var marker:=S.box(room,Vector3(side*1.206,.047,6.-2.28*i),Vector3(.36,.012,.105),Color("d2a434"))
			marker.rotation.y=side*.73
	var alarm:=lamp(room,Vector3(0,2.71,-6.55),Color("ff4620"),2.5,4.8)
	var cycle:=alarm.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	cycle.tween_property(alarm,"light_energy",.35,1.35)
	cycle.tween_property(alarm,"light_energy",3.65,.76)
	lamp(room,Vector3(0,2.72,1.28),Color("90baca"),2.35,8.)
	for i in range(27):
		var sheet:=S.box(room,Vector3(2.74*sin(i*1.41),.049+.0005*i,6.5*cos(i*2.32)),Vector3(.22,.002,.299),Color("9e997b"))
		sheet.rotation.y=i*1.9
		sheet.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func signpost(root:Node3D,caption:String,sub:String,danger:String):
	piece(root,"Trail")
	letters(root,Vector3(0,1.938,.169),caption,.239)
	letters(root,Vector3(0,1.592,.168),sub,.141)
	letters(root,Vector3(0,1.271,.174),danger,.162,Color("fff3d0"),-.045)
	lamp(root,Vector3(0,2.17,.61),Color("ffb75a"),1.46,3.7)
	S.collider(root,Vector3(0,1.41,0),Vector3(1.76,2.82,.22))

static func line_between(root:Node,a:Vector3,b:Vector3,r:float,color:Color)->Node3D:
	var wire:=S.cone(root,(a+b)*.5,r,r,a.distance_to(b),color)
	wire.basis=Basis(Quaternion(Vector3.UP,a.direction_to(b)))
	return wire

static func campsite(f):
	var terrain:Node=f.get_node("Terrain")
	var post:=StaticBody3D.new()
	post.name="Trailhead"
	terrain.add_child(post)
	post.position=Vector3(-3.82,0,-4.68)
	post.rotation.y=.47
	streamer(post,Vector3(.64,2.51,.0),Color("9d3023"),.89)
	signpost(post,"KÖZ   /   06","ANA   KAMP","GECE   ÇIKMA")
	f.obstacles["Trailhead"]=post.position
	var last:Vector3=Vector3.ZERO
	for i in range(5):
		var point:Vector3=f.valley.seat(Vector3(8.+i*.69,0,-9.-i*17.))
		for j in 9:
			if f.clear_at(point*Vector3(1,0,1),1.35): break
			point=f.valley.seat(point+Vector3.RIGHT*1.5)
		var pole:=StaticBody3D.new()
		terrain.add_child(pole)
		pole.position=point
		f.obstacles["LinePost%d"%i]=point*Vector3(1,0,1)
		var support:=piece(pole,"Utility")
		support.visibility_range_end=122.
		S.collider(pole,Vector3.UP*4.5,Vector3(.31,9.,.31))
		if i>0:
			for side in [-1,1]:
				var offset:=Vector3(1.72*side,9.14,0)
				var prev:=last+offset
				for j in range(1,10):
					var t:=j/9.
					var end:Vector3=last.lerp(point,t)+offset-Vector3.UP*(4.*t*(1.-t)*(1.67+side*.39))
					line_between(terrain,prev,end,.022,Color("262222"))
					prev=end
		last=point
	var kit_rng:=RandomNumberGenerator.new()
	kit_rng.seed=f.current_seed+4370
	for kind in ["Reeds","Litter"]:
		var cells:={}
		for j in (5500 if kind=="Reeds" else 1450):
			var span:=13. if j<670 else 41.
			var p:=Vector3(kit_rng.randf_range(-span,span),0,kit_rng.randf_range(-span,span))
			var road:float=f.path_distance(p)
			var patch:=sin(p.x*.86)*cos(p.z*.72)
			if kind=="Reeds" and (road<1.42 or patch<-.52 or p.length()<2.64): continue
			if kind=="Litter" and road<.63 and j%4: continue
			var size:=kit_rng.randf_range(.54,1.32)*(.91+.31*patch)
			p=f.valley.seat(p)
			if p.length()<5.: size*=.57
			var cell:=Vector2i(floori(p.x/13.),floori(p.z/13.))
			if not cells.has(cell): cells[cell]=[]
			var basis:Basis=f.valley.slope(p)*Basis(Vector3.UP,kit_rng.randf()*TAU)
			cells[cell].append(Transform3D(basis.scaled_local(Vector3.ONE*size),p))
		for cell in cells:
			var mm:=MultiMesh.new()
			mm.transform_format=MultiMesh.TRANSFORM_3D
			mm.mesh=geometry(kind)
			mm.instance_count=cells[cell].size()
			for j in mm.instance_count: mm.set_instance_transform(j,cells[cell][j])
			var batch:=MultiMeshInstance3D.new()
			batch.multimesh=mm
			batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if kind=="Reeds": batch.material_override=f.get_node("Sky").leaf_surface(0)
			batch.visibility_range_end=[17.,28.,42.][f.lod_quality]
			f.meadow_cells.append(batch)
			f.thin(batch)
			terrain.add_child(batch)

static func streamer(root:Node,at:Vector3,tint:Color,scale:float):
	var surface:=QuadMesh.new()
	surface.size=Vector2(1.68,.41)
	surface.center_offset=Vector3(.84,0,0)
	surface.subdivide_width=27
	surface.subdivide_depth=6
	var cloth:=ShaderMaterial.new()
	cloth.shader=preload("res://shaders/signal_cloth.gdshader")
	cloth.set_shader_parameter("canvas",preload("res://art/salvage_Canvas_grain.png"))
	cloth.set_shader_parameter("dye",tint)
	surface.material=cloth
	var flag:=MeshInstance3D.new()
	flag.mesh=surface
	flag.position=at
	flag.scale=Vector3.ONE*scale
	flag.visibility_range_end=58.
	flag.extra_cull_margin=.5
	root.add_child(flag)

static func airfield(root:Node):
	var steel:=Color("65665e")
	var boom:=Node3D.new()
	root.add_child(boom)
	boom.position=Vector3(-8.32,.55,1.25)
	boom.rotation=Vector3(-.12,-.39,.39)
	S.cone(boom,Vector3.ZERO,.55,.21,4.4,steel).rotation.x=PI*.5
	for j in 4:
		var r:=.535-.077*j
		S.cone(boom,Vector3(0,0,-1.65+j),r,r,.21,Color("a63520")).rotation.x=PI*.5
	S.box(boom,Vector3(0,.43,1.83),Vector3(.099,1.32,.78),steel).rotation.x=.33
	S.cone(boom,Vector3(.15,.79,2.),.14,.14,.35,steel).rotation.z=PI*.5
	S.box(boom,Vector3(.32,.79,2.),Vector3(.046,.16,2.24),Color("272722")).rotation.x=.29
	for j in 6:
		var fragment:=S.box(boom,Vector3(.54*cos(j),-.36,-2.23-.32*j),Vector3(.55,.085,.55),steel)
		fragment.rotation=Vector3(.24*sin(j),j,.38*cos(j))
	refinish(boom,"helipad")
	var foot:=Vector3(-7.65,0,-5.72)
	line_between(root,foot,foot+Vector3.UP*4.42,.058,steel)
	var sock:=Node3D.new()
	sock.name="Windsock"
	root.add_child(sock)
	sock.position=foot+Vector3.UP*4.18
	for side in [-1,1]:
		line_between(sock,Vector3.ZERO,Vector3(.44,.28*side,0),.015,steel)
	for i in 6:
		var strip:=CylinderMesh.new()
		strip.bottom_radius=.28-i*.029
		strip.top_radius=strip.bottom_radius-.029
		strip.height=.345
		strip.cap_top=false
		strip.cap_bottom=false
		strip.radial_segments=12
		var fabric:=StandardMaterial3D.new()
		fabric.albedo_color=Color("de491e") if i%2==0 else Color("ded4b9")
		fabric.albedo_texture=preload("res://art/salvage_Canvas_grain.png")
		fabric.cull_mode=BaseMaterial3D.CULL_DISABLED
		strip.material=fabric
		var panel:=MeshInstance3D.new()
		panel.mesh=strip
		panel.rotation.z=-PI*.5
		panel.position.x=.61+.34*i
		sock.add_child(panel)

static func radio(root:Node):
	var steel:=Color("7a7d79")
	for y in [6.,12.,18.]:
		for side in [-1,1]:
			line_between(root,Vector3(-1.6,y,side*1.6),Vector3(1.6,y,side*1.6),.059,steel)
			line_between(root,Vector3(1.6*side,y,-1.6),Vector3(1.6*side,y,1.6),.059,steel)
		for j in 4:
			S.box(root,Vector3(1.89,y+.09,j-.99),Vector3(.99,.085,.95),steel)
	for side in [-1,1]:
		line_between(root,Vector3(1.25+.26*side,0,1.82),Vector3(1.25+.26*side,19.95,1.82),.039,steel)
		line_between(root,Vector3(side*1.59,16.,0),Vector3(side*7.8,.02,-3.),.023,steel)
		for z in [-1,1]:
			for j in range(3):
				S.box(root,Vector3(side*1.6,.16+.18*j,z*1.6),Vector3(.9-.14*j,.18,.9-.14*j),Color("6c6b63"))
	for j in 48:
		line_between(root,Vector3(.99,.32+j*.41,1.82),Vector3(1.51,.32+j*.41,1.82),.025,steel)
	for j in 3:
		var y:=3.5+j*5.5
		var mast:=Vector3(-1.6,y,1.6)
		line_between(root,mast,mast+Vector3(-1.3,0,0),.07,steel)
		var mount:=mast+Vector3(-1.3,0,0)
		S.box(root,mount,Vector3(.41,2.49,.28),Color("bfbaa3"))
		for dz in [-.09,.09]:
			line_between(root,mount+Vector3(dz,-1.18,0),mast+Vector3(0,-2.1,0),.029,Color("231f1a"))
		streamer(root,Vector3(1.6,y+.8,1.6),Color("bf3a20"),1.21)
	for y in [1.98,2.51,3.04]:
		S.box(root,Vector3(0,y,1.72),Vector3(1.48,.49,.08),Color("624e31"))
	letters(root,Vector3(0,2.52,1.773),"RÖLE  06",.249)
	letters(root,Vector3(0,2.,1.773),"YÜKSEK GERİLİM",.129,Color("ffb457"))
	var gauge:=Node3D.new()
	root.add_child(gauge)
	gauge.position=Vector3(-3,1.13,2.51)
	S.box(gauge,Vector3.ZERO,Vector3(1.08,.67,.11),Color("272628"))
	S.box(gauge,Vector3(0,.036,.06),Vector3(.95,.47,.02),Color("d7c99d"))
	letters(gauge,Vector3(0,-.254,.058),"SİNYAL     •     dB",.087)
	for j in 13:
		var angle:float=(j-6)*.153
		var tick:=S.box(gauge,Vector3.UP.rotated(Vector3.BACK,angle)*.39+Vector3(0,-.18,.074),Vector3(.015,.067 if j%3==0 else .039,.008),Color("952f1c") if j<3 else Color("272628"))
		tick.rotation.z=angle
	var needle:=Node3D.new()
	gauge.add_child(needle)
	needle.position=Vector3(0,-.18,.086)
	S.box(needle,Vector3.UP*.183,Vector3(.019,.366,.012),Color("b72315"))
	S.cone(needle,Vector3.ZERO,.039,.039,.02,steel).rotation.x=PI*.5
	var sweep:=needle.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	for value in [.52,.38,.68,-.75,-.54]:
		sweep.tween_property(needle,"rotation:z",value,.312)
	var beacon:=lamp(root,Vector3(0,25.8,0),Color("ff3c16"),8.,7.)
	var cycle:=beacon.create_tween().set_loops()
	cycle.tween_property(beacon,"light_energy",.18,.71)
	cycle.tween_interval(.64)
	cycle.tween_property(beacon,"light_energy",8.,.21)

static func abandoned(house:Node3D,door:int):
	var wood:=StandardMaterial3D.new()
	wood.albedo_color=Color("946437")
	wood.albedo_texture=preload("res://art/frontier_Cedar_grain.png")
	wood.normal_enabled=true
	wood.normal_texture=preload("res://art/frontier_Cedar_relief.png")
	wood.roughness=.93
	for side in [-1,1]:
		for j in range(3):
			if door==0 and side==1 and j>0: continue
			var board:=S.box(house,Vector3(side*2.34,1.18+j*.413,3.242+.04*j),Vector3(2.04,.175,.041),Color.WHITE)
			board.material_override=wood
			board.rotation.z=sin(side+j*2.03+door)*.32
			for s in [-1,1]:
				S.cone(board,Vector3(.835*s,.02,.026),.022,.02,.017,Color("33302a")).rotation.x=PI*.5
	var placard:=S.box(house,Vector3(0,2.71,3.21),Vector3(1.9,.41,.08),Color("763121"))
	placard.rotation.z=.064*door
	letters(placard,Vector3(0,0,.044),["REVİR","ORMAN EVİ","ATÖLYE"][door+1],.24)
	var decor:=Node3D.new()
	house.add_child(decor)
	decor.position=Vector3(3.28,0,-1.47)
	decor.rotation.y=-PI*.5
	var frame:=Color("414946")
	if door<0:
		S.box(decor,Vector3(0,.62,0),Vector3(2.02,.18,.88),Color("bcbba0"))
		S.box(decor,Vector3(-.72,.78,0),Vector3(.48,.14,.65),Color("ebe3cd"))
		for end in [-1,1]:
			for side in [-1,1]:
				line_between(decor,Vector3(.98*end,0,.42*side),Vector3(.98*end,1.,.42*side),.035,frame)
			line_between(decor,Vector3(.98*end,1.,-.42),Vector3(.98*end,1.,.42),.035,frame)
		for size in [Vector3(.56,.15,.045),Vector3(.15,.56,.045)]:
			S.box(house,Vector3(-1.62,2.71,3.24),size,Color("eee5cd"))
	elif door>0:
		S.box(decor,Vector3(0,.92,0),Vector3(2.17,.14,.93),Color("83563c"))
		for end in [-1,1]:
			S.box(decor,Vector3(.92*end,.45,0),Vector3(.12,.9,.77),frame)
		S.box(decor,Vector3(0,1.62,-.52),Vector3(2.15,.95,.068),Color("664431"))
		for j in 5:
			var x:float=(j-2)*.351
			S.box(decor,Vector3(x,1.57,-.43),Vector3(.045,.51,.048),Color("ba8a51")).rotation.z=.14*sin(j)
			S.box(decor,Vector3(x,1.84,-.43),Vector3(.24,.108,.09),frame)
	else:
		S.box(decor,Vector3(0,.58,0),Vector3(1.81,1.16,.48),Color("643e29"))
		for i in 4:
			var page:=S.box(decor,Vector3((i-1.5)*.38,1.42,0),Vector3(.32,.46,.054),Color("d8bc80"))
			page.rotation.z=.08*cos(i)
			S.rock(page,Vector3(0,.055,.038),Vector3(.13,.16,.02),frame)
			S.box(page,Vector3(0,-.104,.039),Vector3(.218,.138,.01),frame)
	refinish(decor,"village")
	streamer(house,Vector3(2.99,3.17,3.34),Color("a54e24"),.79)
	if door!=0:
		var light:=lamp(house,Vector3(1.96*door,1.73,2.28),Color("ff914c"),.82,3.8)
		var pulse:=light.create_tween().set_loops()
		pulse.tween_property(light,"light_energy",.18,.54)
		pulse.tween_property(light,"light_energy",1.12,.14)
		pulse.tween_interval(1.84+.47*door)

static func verge(f):
	var rng:=RandomNumberGenerator.new()
	rng.seed=f.current_seed^136704
	var floor_parts:=[f.litter_mesh("stone"),f.litter_mesh("cone"),geometry("Litter"),f.stream.sites.meshes.FernPlant]
	for sector in range(-5,2):
		var sets:=[[],[],[],[]]
		for j in 135:
			var z:=sector*16.+rng.randf()*16.
			var kind:=j%4
			var lateral:float=rng.randf_range(1.48,3.81) if kind==3 else rng.randf_range(.93,1.86)
			var point:=Vector3(-sin(z*.34)*1.2+lateral*(1. if rng.randf()>.5 else -1.),0,z)
			point=f.valley.seat(point)
			var sz:Vector3=[Vector3(.165,.09,.13),Vector3.ONE,Vector3.ONE*.55,Vector3.ONE*.63][kind]*rng.randf_range(.54,1.36)
			var basis:Basis=f.valley.slope(point)*Basis(Vector3.UP,rng.randf()*TAU)
			sets[kind].append(Transform3D(basis.scaled_local(sz),point+Vector3.UP*.009))
		for k in 4:
			var mm:=MultiMesh.new()
			mm.transform_format=MultiMesh.TRANSFORM_3D
			mm.use_colors=true
			mm.mesh=floor_parts[k]
			mm.instance_count=sets[k].size()
			for idx in mm.instance_count:
				mm.set_instance_transform(idx,sets[k][idx])
				mm.set_instance_color(idx,[Color("897b68").srgb_to_linear(),Color("795331").srgb_to_linear(),Color.WHITE,Color.WHITE][k])
			var layer:=MultiMeshInstance3D.new()
			layer.multimesh=mm
			layer.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if k==3: layer.material_override=f.get_node("Sky").leaf_surface(0)
			layer.visibility_range_end=29.
			f.get_node("Terrain").add_child(layer)
