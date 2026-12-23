extends RefCounted
# The library is loaded once. Instances share surface buffers and PBR textures.
const ASSET=preload("res://art/field.glb")
static var meshes:Dictionary={}
const LOOT={"supplies":"Crate","plants":"Herbs","water":"Bottle","raw":"Raw","cooked":"Roast","wood":"Wood","stone":"Stone","berry":"Berries"}

static func geometry(key:String) -> Mesh:
	if meshes.is_empty():
		var library=ASSET.instantiate()
		for child in library.get_children():
			if child is MeshInstance3D: meshes[str(child.name)]=child.mesh
		library.free()
	if not meshes.has(key):
		var variants:={"Cloth":["Bandage","cdb68d"],"Plate":["Steel","88959e"],"Cord":["Rope","9e7454"],"Sabre":["Sword","c2e1ec"],"Longbow":["Bow","b9773e"],"Mail":["Vest","91a9be"],"Bracer":["Wrap","80929d"]}
		if variants.has(key):
			var variant:Mesh=meshes[variants[key][0]].duplicate()
			for i in variant.get_surface_count():
				var mat=variant.surface_get_material(i).duplicate()
				mat.albedo_color=Color(variants[key][1])
				variant.surface_set_material(i,mat)
			meshes[key]=variant
	return meshes[key]

static func part(root:Node,key:String,pos:=Vector3.ZERO,tag:="",limit:=115.0) -> MeshInstance3D:
	var piece:=MeshInstance3D.new()
	piece.name=key if tag.is_empty() else tag
	piece.mesh=geometry(key)
	piece.position=pos
	piece.visibility_range_end=limit
	root.add_child(piece)
	return piece

static func camper(root:Node3D,index:int):
	var jacket:=part(root,"Jacket")
	var tint:Color=[Color.WHITE,Color("99e3ff"),Color("ffda83"),Color("d6acfc")][index%4]
	part(root,"Head",Vector3.UP*1.58,"Face")
	for s in [-1,1]:
		var suffix:="L" if s<0 else "R"
		var arm:=part(root,"Sleeve"+suffix,Vector3(s*.242,1.367,0),"Arm%d"%s)
		arm.rotation.z=s*0.076
		var thigh:=part(root,"Thigh"+suffix,Vector3(s*.107,.875,0),"Leg%d"%s)
		part(thigh,"Shin"+suffix,Vector3.DOWN*.405,"Knee")
		if index%4!=0:
			for piece in [jacket,arm]:
				var material=piece.mesh.surface_get_material(0).duplicate()
				material.albedo_color=tint
				piece.set_surface_override_material(0,material)

static func loot(root:Node3D,kind:String):
	part(root,LOOT[kind],Vector3.ZERO,"",68)

# Alabalık hem kıyıdaki sürüde hem ızgarada aynı oranları kullanır.
static func trout(parent:Node3D,roasted:=false)->Node3D:
	var s:=preload("res://scripts/shapes.gd")
	var body:=Node3D.new()
	parent.add_child(body)
	var back:=Color("aa5531") if roasted else Color("457780")
	var fin:=Color("713927") if roasted else Color("cc8352")
	s.rock(body,Vector3.ZERO,Vector3(.42,.135,.116),back)
	s.rock(body,Vector3(.01,-.029,0),Vector3(.36,.094,.115),Color("edb777") if roasted else Color("c2ddd1"))
	for signum in [-1,1]:
		s.rock(body,Vector3(.124,.014,signum*.046),Vector3.ONE*.023,Color("17181a"))
		s.rock(body,Vector3(-.211,signum*.033,0),Vector3(.135,.061,.028),fin).rotation.z=-signum*.54
		s.rock(body,Vector3(.016,-.012,signum*.061),Vector3(.107,.016,.046),fin).rotation.y=signum*.4
	s.rock(body,Vector3(-.042,.062,0),Vector3(.09,.073,.019),fin).rotation.z=.43
	return body

class Animal extends StaticBody3D:
	const S=preload("res://scripts/shapes.gd")
	# Ad, can, gövde, omuz, koşu hızı, et, post
	const TYPES:={
		"deer":["Geyik",3,Vector3(.58,.69,1.38),1.06,7.2,3,2],
		"hare":["Tavşan",1,Vector3(.31,.32,.52),.24,5.8,1,1],
		"boar":["Yaban domuzu",4,Vector3(.69,.75,1.32),.66,5.3,3,1],
		"bear":["Ayı",8,Vector3(1.03,1.18,1.94),1.04,4.8,5,3],
		"bird":["Kuzgun",1,Vector3(.22,.25,.44),.21,7.,1,0]
	}
	var species:String
	var hp:int
	var home:Vector3
	var goal:Vector3
	var yaw:=0.
	var speed:=0.
	var timer:=0.
	var anger:=0.
	var warning:=0.
	var recovery:=0.
	var avoid:=0
	var phase:=0.
	var track:=0.
	var rng:=RandomNumberGenerator.new()
	var rig:=Node3D.new()
	var head:=Node3D.new()
	var limbs:Array[Node3D]=[]
	var wings:Array[Node3D]=[]

	func setup(kind:String,at:Vector3,seed_value:int):
		species=kind
		rng.seed=seed_value
		goal=at
		home=at
		position=at
		yaw=rng.randf_range(-PI,PI)
		rotation.y=yaw
		phase=rng.randf()*TAU
		set_meta("kind","animal")
		collision_layer=64
		collision_mask=0
		var spec:Array=TYPES[kind]
		hp=spec[1]
		var span:Vector3=spec[2]
		var h:float=spec[3]
		S.collider(self,Vector3(0,(h+span.y*.5)*.5,-span.z*.1),Vector3(span.x,h+span.y*.5,span.z*1.26))
		add_child(rig)
		rig.add_child(head)
		var fur:Color={"deer":Color("b26a38"),"hare":Color("a78b72"),"boar":Color("684637"),"bear":Color("51372b"),"bird":Color("26303e")}[kind]
		var dark:=fur.darkened(.34)
		var pale:=Color("e4ca9e") if kind in ["deer","hare"] else fur.lightened(.19)
		S.rock(rig,Vector3.UP*h,span,fur)
		S.rock(rig,Vector3(0,h-span.y*.21,.02),span*Vector3(.85,.56,.82),pale)
		var r:=span.x*.36
		var rise:=span.y*(.9 if kind=="deer" else .39 if kind in ["bird","hare"] else .12)
		head.position=Vector3(0,h+rise,-span.z*.49)
		if kind=="deer":
			S.rock(rig,Vector3(0,h+.31,-.51),Vector3(.37,.91,.42),fur).rotation.x=-.51
		if kind in ["bear","boar"]:
			S.rock(rig,Vector3(0,h+.13,-span.z*.23),span*Vector3(.93,1.,.64),fur)
		S.rock(head,Vector3.ZERO,Vector3(r*1.93,r*1.87,r*2.12),fur)
		S.rock(head,Vector3(0,-r*.32,-r*.89),Vector3(r*1.3,r,r*1.36),pale)
		S.rock(head,Vector3(0,-r*.25,-r*1.48),Vector3(r*.96,r*.61,r*.46),Color("211a1b"))
		S.collider(self,head.position+Vector3.FORWARD*r*.34,Vector3(r*1.9,r*1.8,r*2.65))
		S.rock(rig,Vector3(0,h+.05,span.z*.49),span.x*Vector3(.46,.52,.43),pale if kind!="bird" else dark)
		for side in [-1,1]:
			S.rock(head,Vector3(side*r*.72,r*.14,-r*.61),Vector3.ONE*r*.34,Color("120f0b"))
			if kind=="bird":
				var wing:=Node3D.new()
				rig.add_child(wing)
				wing.position=Vector3(side*.056,h+.04,.01)
				S.rock(wing,Vector3(side*.23,0,.04),Vector3(.54,.063,.23),dark)
				wings.append(wing)
				continue
			var length:=r*(2.35 if kind=="hare" else .74 if kind=="bear" else 1.2)
			S.rock(head,Vector3(side*r*.68,r*.63+length*.32,.02),Vector3(r*.54,length,r*.53),dark).rotation.z=-side*.4
			if kind=="deer":
				for j in 3:
					var pos:=Vector3(side*(.116+j*.086),.25+j*.132,.018+j*.042)
					S.cone(head,pos,.031,.018,.192,Color("dbbb82")).rotation.z=-side*.6
					S.cone(head,pos+Vector3(0,.055,-.06),.022,.001,.193,Color("dbbb82")).rotation.x=-.72
			elif kind=="boar":
				S.cone(head,Vector3(.146*side,-.046,-.264),.04,.002,.225,Color("fff1ce")).rotation.z=-side*.37
			for front in [-1,1]:
				var leg:=Node3D.new()
				rig.add_child(leg)
				limbs.append(leg)
				leg.position=Vector3(side*span.x*.28,h*.93,span.z*.295*front)
				var width:=span.x*(.18 if kind=="deer" else .26)
				S.rock(leg,Vector3.DOWN*h*.235,Vector3(width*1.6,h*.68,width*1.92),fur)
				S.box(leg,Vector3.DOWN*h*.63,Vector3(width,h*.54,width),dark)
				S.box(leg,Vector3(0,-h*.864,-width*.22),Vector3(width*1.12,h*.14,width*1.54),Color("302726"))

	func animate(dt:float):
		var moving:=minf(1.,speed/2.)
		phase+=dt*(1.6+speed*2.45)
		var step:=sin(phase)*moving
		rig.position.y=absf(step)*(.15 if species=="hare" else .045)
		head.rotation.x=sin(phase)*.05-.52*minf(1.,warning*4.)-.45*(1.-moving)*maxf(0.,sin(phase*.49))
		for j in limbs.size():
			limbs[j].rotation.x=step*.55*(1. if j in [0,3] else -1.)
		for j in wings.size():
			wings[j].rotation.z=(1 if j==0 else -1)*(.96*sin(phase) if speed>0. else 1.26)
