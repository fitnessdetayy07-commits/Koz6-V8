extends Node3D
const S=preload("res://scripts/shapes.gd")
const ASSET=preload("res://art/frontier.glb")
const TABLES={"wreck":["water","supplies","stone","wood","raw"],"lodge":["plants","supplies","berry","water","wood"]}
var meshes:={}
var handles:={}
var switches:={}
var clock:=0.
var cabin:=StaticBody3D.new()
var truck:=StaticBody3D.new()
var lamps:MeshInstance3D
var light:=SpotLight3D.new()
var smoke:=CPUParticles3D.new()
var sparks:=CPUParticles3D.new()
var lit:=false
var leak:=CPUParticles3D.new()
var rng:=RandomNumberGenerator.new()
@onready var forest=get_parent().get_parent()

func part(parent,key:String)->MeshInstance3D:
	var node:=MeshInstance3D.new()
	node.mesh=meshes[key]
	node.visibility_range_end=168
	parent.add_child(node)
	return node

func handle(key:String,point:Vector3,label:String,mesh:String,size:Vector3,offset:=Vector3.ZERO):
	var obj:=StaticBody3D.new()
	obj.position=point
	obj.collision_layer=1
	obj.set_meta("site",key)
	obj.set_meta("label",label)
	cabin.add_child(obj)
	if mesh!="":
		part(obj,mesh)
		obj.set_meta("rest",point.z)
	S.collider(obj,offset,size)
	handles[key]=obj
	switches[key]=false
	return obj

func toggle(key:String,opened:bool,animate:bool):
	var obj=handles[key]
	switches[key]=opened
	var door:=key=="door"
	var prop:="rotation:y" if door else "position:z"
	var travel:float=-1.65 if door else .49
	var rest:float=0. if door else obj.get_meta("rest",obj.position.z)
	var target:=rest+(travel if opened else 0.)
	var remaining:=absf((target-float(obj.get_indexed(NodePath(prop))))/travel)
	if obj.has_meta("anim"):
		var prev=obj.get_meta("anim")
		if prev and prev.is_valid(): prev.kill()
	if animate and remaining>.001:
		var t=obj.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		obj.set_meta("anim",t)
		var duration:float=(.43 if door else .34)*sqrt(remaining)
		t.tween_property(obj,prop,target,duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	else: obj.set_indexed(NodePath(prop),target)
	obj.set_meta("label",("Kapıyı" if door else "Çekmeceyi")+(" kapat" if opened else " aç"))

func loot(zone:String,point:Vector3,base:int):
	var choices:Array=TABLES[zone].duplicate()
	if rng.randf()<.56: choices[4]="plants" if zone=="wreck" else "raw"
	for i in 5:
		var pick:=rng.randi_range(0,choices.size()-1)
		var kind:String=choices.pop_at(pick)
		var offset:Vector3
		if zone=="wreck": offset=[Vector3(-2,0,2),Vector3(-1.9,0,-1),Vector3(2,0,1),Vector3(1.8,0,-2),Vector3(.15,0,3.9)][i]
		else: offset=[Vector3(-2,0,1.9),Vector3(1.9,0,-1.26),Vector3(-1.85,0,-1.5),Vector3(3,0,-.12),Vector3(-3,0,1.08)][i]
		forest.item(base+i,kind,point+offset)

func wreck_damage():
	var kit=preload("res://scripts/salvage.gd")
	var rust:=Color("703d2b")
	var edge:=Vector3(-1.04,.58,2.29)
	for i in 4:
		var slat:=S.box(truck,edge+Vector3(.26*i,.078*i,0),Vector3(.53,.088,.12),rust)
		slat.rotation=Vector3(.21*i,.12*sin(i),.43-.13*i)
		slat.material_override=kit.worn(rust)
	kit.line_between(truck,edge,edge+Vector3(-.15,-.28,-.05),.035,Color("211e1c"))
	var oil:=StandardMaterial3D.new()
	oil.albedo_color=Color("191f1c")
	oil.roughness=.12
	oil.metallic=.42
	for i in 5:
		var puddle:=S.rock(truck,Vector3(-1.19-.1*i,.016,2.24+.16*i),Vector3(.53+.19*cos(i),.024,.78-.09*i),Color.WHITE)
		puddle.material_override=oil
		puddle.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	leak.mesh=BoxMesh.new()
	leak.mesh.size=Vector3(.022,.049,.022)
	leak.mesh.material=oil
	leak.amount=4
	leak.lifetime=.32
	leak.position=edge+Vector3(-.15,-.28,-.05)
	leak.gravity=Vector3(0,-6.,0)
	leak.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	truck.add_child(leak)

func _ready():
	var library=ASSET.instantiate()
	for node in library.get_children():
		if node is MeshInstance3D: meshes[str(node.name)]=node.mesh
	library.free()
	var v=forest.valley
	rng.seed=v.seed_id+72481
	truck.position=v.wreck
	cabin.position=v.lodge
	add_child(truck)
	add_child(cabin)
	part(truck,"Wreck")
	wreck_damage()
	lamps=part(truck,"Lamps")
	S.collider(truck,Vector3(0,1,0),Vector3(2.18,2,4.6))
	truck.add_child(light)
	light.position=Vector3(.74,.91,2.35)
	light.rotation=Vector3(-.12,PI,0)
	light.spot_range=16
	light.spot_angle=31
	light.light_color=Color("ffdda4")
	light.light_energy=5
	for fx in [smoke,sparks]:
		var hot:bool=fx==sparks
		truck.add_child(fx)
		fx.position=Vector3(-.58,1.25,1.61)
		fx.amount=18 if hot else 34
		fx.lifetime=.71 if hot else 3.6
		fx.direction=Vector3.UP
		fx.spread=57 if hot else 18
		fx.gravity=Vector3(0,-7,0) if hot else Vector3(.21,.21,0)
		fx.initial_velocity_min=1.4 if hot else .35
		fx.initial_velocity_max=3.4 if hot else .76
		fx.scale_amount_min=.5
		fx.scale_amount_max=1.4
		var geo:=QuadMesh.new()
		geo.size=Vector2(.019,.085) if hot else Vector2(.91,.93)
		var mat:=StandardMaterial3D.new()
		mat.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
		mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo=true
		var grad:=Gradient.new()
		grad.colors=PackedColorArray([Color("ffb239") if hot else Color("39363076"),Color("442b2200")])
		fx.color_ramp=grad
		if not hot:
			var texture:=GradientTexture2D.new()
			texture.fill=GradientTexture2D.FILL_RADIAL
			texture.fill_from=Vector2(.5,.5)
			texture.fill_to=Vector2(.99,.5)
			texture.gradient=Gradient.new()
			texture.gradient.colors=PackedColorArray([Color.WHITE,Color(1,1,1,0)])
			mat.albedo_texture=texture
		else:
			mat.emission_enabled=true
			mat.emission=Color("ff8214")
			mat.emission_energy_multiplier=3.
		geo.material=mat
		fx.mesh=geo
		fx.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part(cabin,"Lodge")
	for s in [-1,1]:
		S.collider(cabin,Vector3(4*s,1.77,0),Vector3(.2,3.55,6))
		S.collider(cabin,Vector3(2.34*s,1.77,3),Vector3(3.36,3.55,.2))
		var oc:=OccluderInstance3D.new()
		var box:=BoxOccluder3D.new()
		box.size=Vector3(.79,3.38,.085)
		oc.occluder=box
		cabin.add_child(oc)
		oc.position=Vector3(s*3.55,1.77,3)
	var signboard:=Label3D.new()
	signboard.text="ORMAN   •   06"
	signboard.font_size=63
	signboard.pixel_size=.0036
	signboard.outline_size=3
	signboard.modulate=Color("ffe6ac")
	signboard.position=Vector3(0,2.64,3.238)
	cabin.add_child(signboard)
	var porch:=OmniLight3D.new()
	porch.position=Vector3(.84,2.25,3.56)
	porch.light_color=Color("ffc886")
	porch.light_energy=1.65
	porch.omni_range=4.5
	cabin.add_child(porch)
	S.box(cabin,Vector3(.84,2.18,3.24),Vector3(.22,.35,.13),Color("48382a"))
	S.mesh(cabin,CylinderMesh.new(),Vector3(.84,2.18,3.36),Color("ffdc8c"),true).scale=Vector3(.115,.115,.115)
	S.collider(cabin,Vector3(0,1.77,-3),Vector3(8,3.55,.2))
	S.collider(cabin,Vector3(0,2.89,3),Vector3(1.35,1.32,.2))
	S.collider(cabin,Vector3(-3.26,.37,-1.39),Vector3(1.25,.77,2.48))
	S.collider(cabin,Vector3(2.86,.56,1.58),Vector3(.91,1.13,.83))
	S.collider(cabin,Vector3(2.63,1.11,-2.51),Vector3(1.62,2.23,.76))
	S.collider(cabin,Vector3(0,.45,-2.39),Vector3(2.32,.92,.94))
	for y in [.26,1.86]:
		S.cone(cabin,Vector3(-.64,y,3.08),.031,.031,.19,Color("392e25"))
	handle("door",Vector3(-.63,0,3),"Kapıyı aç","Door",Vector3(1.25,2.2,.14),Vector3(.63,1.1,0))
	for i in 2:
		handle("drawer"+str(i),Vector3(i-.5,.652,-1.87),"Çekmeceyi aç","Drawer",Vector3(.95,.31,.58),Vector3(0,0,-.22))
	var paper=handle("note",Vector3(.23,.977,-2.19),"Devriye defterini oku","",Vector3(.46,.06,.32))
	S.box(paper,Vector3.ZERO,Vector3(.46,.014,.32),Color("ded0a5"))
	for i in 8: S.box(paper,Vector3(-.02,.009,-.105+i*.029),Vector3(.31+.05*sin(i),.003,.006),Color("69563d"))
	for i in 2:
		var photo=handle("photo"+str(i),Vector3(-.65+i*.57,1.36,-2.875),"Eski fotoğrafı incele","",Vector3(.49,.39,.054))
		S.box(photo,Vector3.ZERO,Vector3(.49,.39,.05),Color("cec2a6"))
		S.box(photo,Vector3(0,.015,.028),Vector3(.428,.299,.006),Color("8a7a5e"))
		for j in 8:
			S.cone(photo,Vector3(-.169+j*.047,-.051,.033),.039,.001,.117+.07*sin(i*2+j),Color("3a342d")).scale.z=.06
		for j in i+1:
			S.rock(photo,Vector3(j*.082,.012,.039),Vector3(.047,.061,.012),Color("292219"))
			S.box(photo,Vector3(j*.082,-.07,.04),Vector3(.064,.102,.007),Color("28251f"))
	var glow:=OmniLight3D.new()
	glow.light_color=Color("ffcd88")
	glow.omni_range=5.4
	glow.light_energy=1.32
	cabin.add_child(glow)
	glow.position=Vector3(0,2.4,-1)
	loot("wreck",v.wreck,800)
	loot("lodge",v.lodge,810)
	distance_update([])

var active_zones := {}
var granite: StandardMaterial3D
var silhouette: Node3D

func stream_zones(points:Array):
	for key in forest.valley.zones:
		var center:Vector3=forest.valley.zones[key]
		var distance:=INF
		for p in points: distance=minf(distance,p.distance_to(center))
		if active_zones.has(key):
			if distance>195.0:
				var old:Node=active_zones[key]
				active_zones.erase(key)
				remove_child(old)
				old.queue_free()
		elif distance<165.0:
			load_zone(key)

func load_zone(key:String):
	if active_zones.has(key): return
	var root:=StaticBody3D.new()
	root.name=key
	root.position=forest.valley.zones[key]
	root.set_meta("zone",key)
	active_zones[key]=root
	add_child(root)
	match key:
		"mine","cave": tunnel(root,key=="cave")
		"falls": cascade(root)
		"village": village(root)

func cliff(root:Node3D,p:Vector3,span:Vector3):
	if not granite:
		granite=StandardMaterial3D.new()
		granite.albedo_color=Color("59534b")
		granite.albedo_texture=preload("res://art/field_granite_grain.png")
		granite.normal_texture=preload("res://art/field_granite_relief.png")
		granite.normal_enabled=true
		granite.uv1_triplanar=true
		granite.uv1_world_triplanar=true
		granite.uv1_scale=Vector3.ONE*.31
		granite.roughness=.85
	var stone:=S.rock(root,p,span,Color.WHITE)
	stone.material_override=granite
	stone.rotation=Vector3(.12*sin(p.x),sin(p.z)*.16,.16*cos(p.z))

func lamp(root:Node3D,p:Vector3,tint:Color,reach:float):
	var glow:=OmniLight3D.new()
	glow.light_color=tint
	glow.position=p
	glow.omni_range=reach
	glow.light_energy=2.2
	root.add_child(glow)
	return glow

func tunnel(root:StaticBody3D,cave:bool):
	for side in [-1,1]:
		for j in 6:
			cliff(root,Vector3(5.55*side,1.1,3.-2*j),Vector3(5.7,8.2+sin(j),5.4))
		S.collider(root,Vector3(5.25*side,2.,-2),Vector3(4.7,4.,13.))
		for j in 5:
			cliff(root,Vector3((7.6+j*1.16)*side,.45,3.-j*.74),Vector3(5.1,7.3-j*1.28,5.2))
		for j in 4:
			cliff(root,Vector3((3.7+j*.86)*side,.18,5.1),Vector3(1.74,1.1+j*.72,1.63))
	for j in 5:
		cliff(root,Vector3(0,5.4,2.-2.4*j),Vector3(15.,5.,6.4))
	var rear:=S.box(root,Vector3(0,2.,-8.),Vector3(10,6,1.7),Color.WHITE)
	rear.material_override=granite
	cliff(root,Vector3(0,1,-9),Vector3(14,10,5.8))
	S.collider(root,Vector3(0,2,-8),Vector3(6,4,2))
	S.collider(root,Vector3(0,4.35,-2),Vector3(9,2.4,13))
	if cave:
		for i in 21:
			var x:float=(2.48 if i%2 else -2.48)+sin(i)*.27
			var p:=Vector3(x,0,3.-i*.42)
			var h:=.52+1.1*absf(sin(i*7.1))
			var shard:=S.cone(root,p+Vector3.UP*h*.44,.22,.008,h,Color("52dfdc") if i%3 else Color("ac80fa"))
			shard.rotation.z=.42*sin(i)
			var mat:=shard.material_override.duplicate() as StandardMaterial3D
			mat.roughness=.14
			mat.emission_enabled=true
			mat.emission=mat.albedo_color*.6
			shard.material_override=mat
		for level in 3:
			for i in 7:
				var at:=Vector3(-2.51+.16*level,.4+.42*level+.17*sin(i),2.1-i*1.2)
				var vein:=S.rock(root,at,Vector3(.57,.32,1.49),[Color("243855"),Color("336880"),Color("569798")][level])
				vein.rotation.x=.16*cos(i)
				var tip:=S.cone(root,at+Vector3(.18,.18,0),.13,.012,.48+.17*sin(i),Color("8aece4"),true)
				tip.rotation.z=-.88+.24*cos(i)
		cliff(root,Vector3(2.1,.61,-3.3),Vector3(2.9,3.2,2.4))
		S.collider(root,Vector3(2.1,.8,-3.3),Vector3(2.,1.9,1.65))
		lamp(root,Vector3(-1,1.9,-4),Color("68cfff"),8.)
		pool(root,Vector3(-.65,.045,-1.7),Vector2(1.8,3.2))
		spray(root,Vector3(-.8,.12,-1),false)
		return
	for j in 4:
		var z:=3.85-2.9*j
		for side in [-1,1]:
			S.box(root,Vector3(side*2.45,1.5,z),Vector3(.36,3.1,.42),Color("6c4125")).rotation.z=.05*side
		S.box(root,Vector3(0,2.96,z),Vector3(5.6,.34,.5),Color("714228"))
	preload("res://scripts/salvage.gd").ore_cart(root)
	for i in 17:
		S.box(root,Vector3(0,.045,7.-i*.74),Vector3(1.93,.09,.28),Color("4d3225"))
	for side in [-1,1]:
		S.box(root,Vector3(.63*side,.125,1.2),Vector3(.085,.095,12.7),Color("79685b"))
	for i in 9:
		cliff(root,Vector3(2.2*cos(i*2.4),.45+.3*(i%3),-5.6+.35*sin(i)),Vector3(2.,2.65,1.85))
	S.collider(root,Vector3(0,1,-5.65),Vector3(5.8,2.1,2.))
	S.box(root,Vector3(.6,1.05,-4.5),Vector3(5.7,.32,.29),Color("593521")).rotation.z=.42
	S.mesh(root,CylinderMesh.new(),Vector3(1.8,2.5,4.),Color("ffc365"),true).scale=Vector3(.22,.19,.22)
	lamp(root,Vector3(1.8,2.35,4.2),Color("ff9d4f"),8.)

func pool(root:Node3D,p:Vector3,radii:Vector2):
	var surface:=preload("res://scripts/water_surface.gd").new()
	surface.name="Runoff"
	var disk:=CylinderMesh.new()
	disk.top_radius=1.
	disk.bottom_radius=1.
	disk.height=.025
	disk.radial_segments=48
	surface.mesh=disk
	surface.position=p
	surface.scale=Vector3(radii.x,1,radii.y)
	var torrent:bool=root.get_meta("zone","")=="falls"
	surface.configure(forest.get_node("Sky"),radii,Vector2(.06,1.) if torrent else Vector2(.84,.37),torrent)
	root.add_child(surface)

func spray(root:Node3D,p:Vector3,foam:bool):
	var fx:=smoke.duplicate() as CPUParticles3D
	fx.name="Foam" if foam else "Mist"
	root.add_child(fx)
	fx.position=p
	fx.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX
	fx.emission_box_extents=Vector3(1.8,.05,.4) if foam else Vector3(1.,.04,.62)
	fx.color_ramp=Gradient.new()
	fx.color_ramp.colors=PackedColorArray([Color("efffffbc" if foam else "96d6df47"),Color("c2efef00")])
	fx.gravity=Vector3(0,-3,0) if foam else Vector3(.17,.12,.04)
	fx.amount=90 if foam else 27
	fx.lifetime=.83 if foam else 2.6
	fx.initial_velocity_min=.9 if foam else .1
	fx.initial_velocity_max=2.1 if foam else .32
	fx.preprocess=fx.lifetime
	fx.restart()
	fx.emitting=true

func cascade(root:StaticBody3D):
	for i in 9:
		cliff(root,Vector3((i-4)*2.65,3.,-5.6),Vector3(6.8,14.+3.*cos(i*1.4),6.4))
	cliff(root,Vector3(0,5.6,-5.1),Vector3(9.,11.6,6.1))
	for i in 26:
		var a:=TAU*i/26.
		var s:=.7+.4*cos(i*4.3)
		cliff(root,Vector3(5.6*cos(a),-.08,1.+4.5*sin(a)),Vector3(1.8*s,s*.91,1.6*s))
	S.collider(root,Vector3(0,4,-5.5),Vector3(25,10,5.4))
	for s in [-1,1]:
		for i in 4: cliff(root,Vector3(s*(4.+i),.35,1.-i),Vector3(2.7,2.2+i*.82,3.))
	var sheet:=QuadMesh.new()
	sheet.size=Vector2(4.4,9.6)
	sheet.subdivide_depth=18
	var water:=S.mesh(root,sheet,Vector3(0,4.8,-1.9),Color.WHITE)
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://shaders/falls.gdshader")
	water.name="Cascade"
	mat.set_shader_parameter("grain",preload("res://art/outcrop_Loam_grain.png"))
	water.material_override=mat
	pool(root,Vector3(0,.06,1),Vector2(5.7,4.6))
	spray(root,Vector3(0,.18,-.04),true)
	spray(root,Vector3(0,.18,.35),false)
	var signpost:=Node3D.new()
	root.add_child(signpost)
	signpost.position=Vector3(4.8,0,5.)
	for i in 3:
		var key:String=forest.valley.DANGER[i]
		var target:Vector3=forest.valley.zones[key]-root.position
		var plaque:=Label3D.new()
		plaque.text=("← " if target.x<0 else "→ ")+forest.valley.ZONES[key]
		plaque.font_size=42
		plaque.pixel_size=.005
		plaque.position=Vector3(0,2.1-.32*i,.09)
		signpost.add_child(plaque)
		S.box(signpost,plaque.position-Vector3.BACK*.1,Vector3(2.7,.31,.14),Color("452d20"))
	S.box(root,Vector3(4.8,1.2,4.87),Vector3(.18,2.4,.16),Color("67422f"))

func village(root:StaticBody3D):
	for side in [-1,1]:
		for i in 5:
			var x:float=side*(4.6+i*1.73)
			S.box(root,Vector3(x,.53,7.),Vector3(.16,1.32,.16),Color("4c3225")).rotation.z=.12*sin(i)
			if i<4 and i!=2:
				for h in [.38,.87]:
					S.box(root,Vector3(x+.86*side,h,7.),Vector3(1.85,.13,.11),Color("73482b")).rotation.z=.08*cos(i)
		S.collider(root,Vector3(side*8.1,.5,7.),Vector3(7.,1.,.2))
		for j in 4:
			var stump:=part(root,"Stump")
			stump.position=Vector3(side*(5.+j*2.3),0,10.+sin(j))
			stump.rotation.y=j
	for offset in [Vector3(0,0,-7),Vector3(-10,0,1),Vector3(10,0,-1)]:
		var house:=StaticBody3D.new()
		root.add_child(house)
		house.position=offset
		part(house,"Lodge")
		preload("res://scripts/salvage.gd").abandoned(house,signi(int(offset.x)))
		for s in [-1,1]:
			S.collider(house,Vector3(4*s,1.7,0),Vector3(.2,3.4,6))
			S.collider(house,Vector3(2.34*s,1.7,3),Vector3(3.36,3.4,.2))
		S.collider(house,Vector3(0,1.7,-3),Vector3(8,3.4,.2))
		if offset.x==0:
			lamp(house,Vector3(2.45,2.,.7),Color("ff9438"),5.)
			silhouette=Node3D.new()
			house.add_child(silhouette)
			silhouette.position=Vector3(2.61,0,2.6)
			silhouette.set_meta("persistent",false)
			silhouette.set_meta("hide_nametag_for_clone",true)
			S.rock(silhouette,Vector3(0,1.78,0),Vector3(.35,.46,.34),Color("090809"))
			S.box(silhouette,Vector3(0,1.03,0),Vector3(.57,1.1,.33),Color("090809"))
			add_gaze(silhouette)
			silhouette.hide()

func add_gaze(head:Node3D):
	for side in [-1,1]:
		var glint:=S.rock(head,Vector3(.061*side,1.795,.164),Vector3(.022,.012,.013),Color("d9c49a"))
		glint.material_override=glint.material_override.duplicate()
		glint.material_override.emission_enabled=true
		glint.material_override.emission=Color("bd9165")
		glint.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func tree_glance(root:Node3D):
	var watcher:=Node3D.new()
	root.add_child(watcher)
	watcher.set_meta("persistent",false)
	watcher.set_meta("hide_nametag_for_clone",true)
	watcher.position=Vector3(0,-.18,-.41)
	S.rock(watcher,Vector3(0,1.78,0),Vector3(.32,.43,.34),Color("151316"))
	S.rock(watcher,Vector3(0,1.36,0),Vector3(.43,.54,.32),Color("151316"))
	add_gaze(watcher)
	var move:=watcher.create_tween()
	move.tween_property(watcher,"position:x",.51,.83).set_trans(Tween.TRANS_SINE)
	move.parallel().tween_property(watcher,"rotation:z",-.07,.83)
	move.tween_interval(.93)
	move.tween_property(watcher,"position:x",-.11,.23)
	move.tween_callback(watcher.queue_free)

func blackout():
	if not active_zones.has("facility"): return
	var room:Node3D=active_zones.facility
	if room.has_meta("outage"): return
	room.set_meta("outage",true)
	var circuit:=room.create_tween()
	var lamps:=room.find_children("*","Light3D",true,false)
	var temporary:=lamps.is_empty()
	if temporary:
		lamps.append(lamp(room,Vector3(0,2.55,0),Color("a9cce3"),8.))
		circuit.tween_interval(.45)
	for duration in [.14,.08,1.84,.12,.22]:
		circuit.tween_callback(func():
			for light in lamps:
				if is_instance_valid(light) and light.visible:
					light.set_meta("tripped",true)
					light.hide()
				elif is_instance_valid(light) and light.has_meta("tripped"):
					light.remove_meta("tripped")
					light.show())
		circuit.tween_interval(duration)
	circuit.tween_callback(func():
		for light in lamps:
			if is_instance_valid(light) and light.has_meta("tripped"):
				light.remove_meta("tripped")
				light.show()
		room.remove_meta("outage"))
	if temporary:
		circuit.tween_interval(.42)
		circuit.tween_callback(lamps[0].queue_free)

func window_event():
	load_zone("village")
	if silhouette.visible: return
	silhouette.position.x=3.62
	silhouette.rotation.y=-.41
	silhouette.show()
	var tween:=silhouette.create_tween()
	tween.tween_property(silhouette,"position:x",2.61,.65)
	tween.parallel().tween_property(silhouette,"rotation:y",.1,.78)
	tween.tween_property(silhouette,"rotation:y",-.28,.86)
	tween.tween_interval(.74)
	tween.tween_property(silhouette,"position:x",3.65,.42)
	tween.tween_callback(silhouette.hide)
	tween.tween_property(silhouette,"position:x",2.61,0.)

var shores:={}
func stream_shores(points:Array):
	var pools:Array=forest.valley.pools
	for j in range(1,pools.size()):
		var center:Vector3=pools[j]
		var dist:=INF
		for p in points: dist=minf(dist,p.distance_squared_to(center))
		if shores.has(j):
			if dist>150.*150.:
				shores[j].queue_free()
				shores.erase(j)
			continue
		if dist>118.*118.: continue
		var bank:=Node3D.new()
		add_child(bank)
		bank.position=center
		shores[j]=bank
		var bed:=S.cone(bank,Vector3.UP*.012,1.,.93,.055,Color("665940"))
		bed.mesh.radial_segments=44
		bed.scale=Vector3(6.67,1.,5.34)
		var shingle:=ShaderMaterial.new()
		shingle.shader=preload("res://shaders/shingle.gdshader")
		shingle.set_shader_parameter("chips",preload("res://art/field_granite_grain.png"))
		shingle.set_shader_parameter("soil",preload("res://art/Understory.png"))
		bed.material_override=shingle
		var edge_rng:=RandomNumberGenerator.new()
		edge_rng.seed=forest.valley.seed_id+718*j
		var stones:=MultiMesh.new()
		stones.transform_format=MultiMesh.TRANSFORM_3D
		stones.mesh=preload("res://scripts/models.gd").geometry("Stone")
		stones.instance_count=179
		for n in stones.instance_count:
			var a:=n*2.399
			var tr:=Basis(Vector3.UP,a).scaled_local(Vector3(.42,.21,.35)*edge_rng.randf_range(.15,1.18))
			var edge:=Vector3(6.17*cos(a),0,4.95*sin(a))*edge_rng.randf_range(.94,1.18)
			stones.set_instance_transform(n,Transform3D(tr,edge))
		var clumps:=MultiMeshInstance3D.new()
		clumps.multimesh=stones
		clumps.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		clumps.visibility_range_end=38.
		bank.add_child(clumps)
		pool(bank,Vector3.UP*.046,Vector2(6.,4.8))
		var dice:=RandomNumberGenerator.new()
		dice.seed=forest.valley.seed_id ^ (j*1871)
		for k in 34:
			var angle:=TAU*k/34.
			var rim:=Vector3(cos(angle)*6.,0,sin(angle)*4.8)
			if k%8<2:
				S.rock(bank,rim*1.02,Vector3(.44,.12,.29),Color("88785f"))
				continue
			if k%3:
				var r:=dice.randf_range(.27,.82)
				S.rock(bank,rim,Vector3(r,.46*r,r*.81),Color("69604b"))
			else:
				for l in 5:
					var base:=rim+Vector3(dice.randf_range(-.31,.31),0,dice.randf_range(-.22,.22))
					var h:=dice.randf_range(.42,1.18)
					S.cone(bank,base+Vector3.UP*h*.5,.035,.009,h,Color("788744")).rotation.z=dice.randf_range(-.3,.3)
					if l%2: S.cone(bank,base+Vector3.UP*h,.05,.042,.23,Color("744327"))
		for k in 3:
			var pivot:=Node3D.new()
			bank.add_child(pivot)
			pivot.rotation.y=TAU*k/3.
			var trout:=preload("res://scripts/models.gd").trout(pivot)
			trout.position=Vector3(0,.057,2.1+k*.78)
			var circle:=pivot.create_tween().set_loops()
			circle.tween_property(pivot,"rotation:y",TAU,14.+3.*k).as_relative()

func distance_update(points:Array):
	stream_zones(points)
	stream_shores(points)
	var car:=false
	var hut:=false
	for p in points:
		if p.distance_to(truck.position)<168: car=true
		if p.distance_to(cabin.position)<168: hut=true
	truck.visible=car
	cabin.visible=hut
	set_process(car)
	smoke.emitting=car
	leak.emitting=car
	if not car: sparks.emitting=false

func _process(dt):
	clock+=dt
	var on:=fmod(clock,5.9)<1.69 and sin(clock*17.)>-.79
	if on!=lit or light.visible!=on:
		lit=on
		lamps.visible=on
		light.visible=on
		sparks.emitting=not on and fmod(clock,5.9)<1.7
	if fmod(clock,5.9)>1.7: sparks.emitting=false
