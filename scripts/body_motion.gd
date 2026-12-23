extends RefCounted
# Cosmetic pose only. Every joint is below Visuals, never below the aim pivot.
const Kit=preload("res://scripts/salvage.gd")
const Art=preload("res://scripts/models.gd")
const S=preload("res://scripts/shapes.gd")
const Build=preload("res://scripts/build_system.gd")
const VIEW=1<<10
var p
var body:Node3D
var local:bool
var bib:MeshInstance3D
var waist:MeshInstance3D
var feet:={}
var normals:={}
var locked:={}
var stride:=Vector3.ZERO
var yaw:=0.
var crouch:=0.
var drop:=0.
var airborne:=0.
var impact:=0.
var fall:=0.
var pelvis:=0.
var clock:=0.
var injury:=0.
var chill:=0.
var pant:=0.
var warm:=0.
var shiver:=0.
var climb:=0.
var assist:=0.
var target_id:=0
var wrist:=Vector3.ZERO
var lift:=0.
var resting:=0.
var packet:={}
var bag:=false
var radio_time:=0.
var radio:=0.
var meal:=0.
var serial:=-1
var carried:MeshInstance3D
var view_tool:="axe"
var held:MeshInstance3D
var handset:Node3D
var pouch:Node3D
var stair_anchor:=Vector3.ZERO
var support:=0.
var interrupted:=0.
static var parts:={}

# Keep original UVs, materials and normals. Separate the rigid sole and the cuff
# once per shared source mesh, rather than rebuilding vertices each frame.
static func split(joint:MeshInstance3D,cut:float,label:String)->MeshInstance3D:
	var src:=joint.mesh
	if not parts.has(src):
		var halves:=[ArrayMesh.new(),ArrayMesh.new()]
		for i in src.get_surface_count():
			var a:=src.surface_get_arrays(i)
			var ids:PackedInt32Array=a[Mesh.ARRAY_INDEX]
			var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
			var lists:=[PackedInt32Array(),PackedInt32Array()]
			for j in range(0,ids.size(),3):
				var avg:float=(v[ids[j]].y+v[ids[j+1]].y+v[ids[j+2]].y)/3.
				var k:=int(avg<cut)
				for n in 3: lists[k].append(ids[j+n])
			for k in 2:
				if lists[k].is_empty(): continue
				a[Mesh.ARRAY_INDEX]=lists[k]
				var m:ArrayMesh=halves[k]
				m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
				m.surface_set_material(m.get_surface_count()-1,src.surface_get_material(i))
		parts[src]=halves
	joint.mesh=parts[src][0]
	var end:=MeshInstance3D.new()
	end.name=label
	end.mesh=parts[src][1]
	joint.add_child(end)
	return end

static func prop(parent:Node3D,is_radio:bool,view:bool)->Node3D:
	var root:=Node3D.new()
	root.name="Receiver" if is_radio else "FieldPouch"
	parent.add_child(root)
	var col:=Color("333a34") if is_radio else Color("796047")
	var size:=Vector3(.073,.143,.048) if is_radio else Vector3(.22,.14,.084)
	S.box(root,Vector3.ZERO,size,col)
	if is_radio:
		S.cone(root,Vector3(-.023,.116,0),.006,.004,.11,Color("1d201e"))
		S.cone(root,Vector3(.02,.08,0),.011,.011,.022,Color("a56c3c"))
		S.box(root,Vector3(0,.033,.026),Vector3(.049,.026,.006),Color("99ab79"))
		for j in 6: S.box(root,Vector3(0,.002-.008*j,.026),Vector3(.05,.003,.005),Color("161c18"))
	else:
		S.box(root,Vector3(0,.036,.048),Vector3(.218,.076,.021),Color("726b48"))
		for side in [-1,1]:
			S.box(root,Vector3(.067*side,0,.059),Vector3(.022,.134,.01),Color("362f25"))
			S.box(root,Vector3(.067*side,-.01,.066),Vector3(.031,.021,.007),Color("ac8558"))
	for piece in root.get_children():
		piece.material_override=Kit.worn(piece.material_override.albedo_color,0)
		if view:
			piece.layers=VIEW
			piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.hide()
	return root

func bind(actor):
	p=actor
	body=p.get_node("Visuals")
	local=p.is_multiplayer_authority()
	yaw=p.rotation.y
	for side in [-1,1]:
		var arm=body.get_node("Arm%d"%side)
		var fore=split(arm,-.283,"Forearm")
		if arm.get_surface_override_material(0): fore.set_surface_override_material(0,arm.get_surface_override_material(0))
		S.rock(arm,Vector3(0,-.28,0),Vector3(.172,.185,.177),Color("6e3b28"))
		var shin=body.get_node("Leg%d/Knee"%side)
		split(shin,-.282,"Boot")
		S.rock(shin,Vector3(0,-.29,0),Vector3(.15,.122,.15),Color("403328"))
		locked[side]=false
		normals[side]=Vector3.UP
	var palm=body.get_node("Arm-1/Forearm")
	handset=prop(palm,true,false)
	pouch=prop(palm,false,false)
	carried=Kit.piece(body.get_node("Arm1/Forearm"),"Breaker",Vector3(0,-.608,-.123))
	carried.rotation.x=-1.42
	held=MeshInstance3D.new()
	palm.add_child(held)
	held.hide()
	if local:
		for k in ["Face","Jacket","Arm-1","Arm1"]:
			var m=body.get_node(k)
			m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			for child in m.find_children("*","GeometryInstance3D",true,false):
				child.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		bib=Art.part(body,"Jacket",Vector3.ZERO,"CoatView")
		waist=S.rock(body,Vector3(0,.839,.136),Vector3(.424,.219,.308),Color("343932"))
		waist.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		waist.layers=VIEW
		for side in [-1,1]:
			var hip=body.get_node("Leg%d"%side)
			hip.layers=1<<11
			for n in hip.find_children("*","GeometryInstance3D",true,false): n.layers=1<<11
		bib.layers=VIEW
		bib.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bib.set_surface_override_material(0,body.get_node("Jacket").get_surface_override_material(0))
		p.camera.cull_mask|=VIEW

func network_state(d:Dictionary)->Array:
	var info:Array=p.game.helpers.get(int(str(p.name)),[])
	var who:=0
	if not info.is_empty() and Time.get_ticks_msec()-info[1]<300:
		var patient=p.game.players.get_node_or_null(str(info[0]))
		if patient and patient.is_downed and patient.position.distance_to(p.position)<3.2 and not p.is_downed:
			who=info[0]
	target_id=who
	return [roundi(d.hp),roundi(d.heat),roundi(d.stamina),d.get("food_serial",0),d.get("last_food",""),who,bag,view_tool]

func unpack(a:Array):
	if a.size()<7: return
	packet={"hp":a[0],"heat":a[1],"stamina":a[2],"food_serial":a[3],"last_food":a[4]}
	target_id=a[5]
	bag=a[6]
	if a.size()>7: view_tool=a[7]

func conditions(dt:float):
	clock+=dt
	var d:Dictionary=p.game.stats.get(int(str(p.name)),{}) if local or p.multiplayer.is_server() else packet
	var w:=1.-exp(-7.*dt)
	injury=lerpf(injury,1.-smoothstep(12.,46.,d.get("hp",100.)),w)
	chill=lerpf(chill,1.-smoothstep(12.,47.,d.get("heat",86.)),w)
	pant=lerpf(pant,1.-smoothstep(6.,36.,d.get("stamina",100.)),w)
	if local:
		bag=p.game.ui.crafting.visible
		var choice:String=p.hands.active_tool if p.equipped and p.builder.mode=="" and p.hands.release_time<=0. else ""
		if view_tool!=choice:
			view_tool=choice
			if not p.multiplayer.is_server(): p.game.submit(p.position,p.rotation.y,"view/tool/"+choice,false)
		p.camera.set_cull_mask_value(12,not p.is_downed)
		if p.game.voice.talking: radio_time=.28
		if p.hands.swing>0 or p.hands.reach_left>0 or p.hands.inspection>0 or p.hands.release_time>0:
			interrupted=.18
	if p.remote_cut>0 or p.is_downed: interrupted=.23
	if p.is_downed: bag=false
	interrupted=maxf(0.,interrupted-dt)
	radio_time=maxf(0.,radio_time-dt)
	var count:int=d.get("food_serial",0)
	if serial>=0 and count>serial:
		var food:String=d.get("last_food","")
		meal=1.23 if food=="bottle" else .91
		held.mesh=Kit.geometry("Flask") if food=="bottle" else Art.geometry({"berry":"Berries","cooked":"Roast","burnt":"Burnt"}.get(food,"Roast"))
		held.scale=Vector3.ONE*(.46 if food=="bottle" else (.16 if food=="berry" else .32))
	if not d.is_empty(): serial=count
	meal=maxf(0.,meal-dt)
	var patient=p.game.players.get_node_or_null(str(target_id)) if target_id else null
	if not patient or not patient.is_downed or patient.position.distance_to(p.position)>=3.2: patient=null
	if interrupted>0. or patient:
		meal=0.
		radio_time=0.
	assist=move_toward(assist,1. if patient and interrupted<=0. else 0.,dt*4.)
	if patient:
		wrist=patient.get_node("Visuals/Arm1/Forearm").global_transform*Vector3(0,-.604,-.14)
		lift=smoothstep(.95,1.98,patient.rescue)
	elif assist<=0.: lift=0.
	radio=move_toward(radio,1. if radio_time>0. and not bag and meal<=0. else 0.,dt*3.35)
	if interrupted>0 or bag or meal>0.: radio=0.
	var idle:bool=interrupted<=0. and support<.01 and not bag and meal<=0. and radio<=0. and assist<=0. and not p.is_downed
	resting=move_toward(resting,float(idle),dt*9.)
	warm=resting*chill*(1.-smoothstep(.03,.19,p.swing))*smoothstep(-.35,.62,sin(clock*1.73))
	shiver=resting*chill*(sin(clock*33.)+.4*sin(clock*43.))

# Probe physical bodies, including floors and rock colliders. Stairs use a
# continuous collision ramp; snap its visual contact to the matching tread.
func trace(at:Vector3)->Dictionary:
	var a:=Vector3(at.x,p.global_position.y+.57,at.z)
	var q:=PhysicsRayQueryParameters3D.create(a,a-Vector3.UP*1.49,p.collision_mask,[p.get_rid()])
	var hit:Dictionary=p.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or hit.normal.y<.48: return {}
	var b=hit.collider
	if b.get_parent()==p.game.structures and b.get("structure_type")=="stairs":
		var v:Vector3=b.to_local(hit.position)
		if v.x>.30 and v.x<1.88 and v.z>=-1. and v.z<=1.1 and v.y<-.04:
			var j:=clampi(roundi((1.025-v.z)/.15),0,13)
			v.y=-Build.HEIGHT+(j+.5)*Build.HEIGHT/14.
			hit.position=b.to_global(v)
			hit.normal=Vector3.UP
			hit.stair=true
	return hit

func solve_legs(dt:float,travel:Vector3):
	var w:=1.-exp(-16.*dt)
	var horizontal:=Vector3(travel.x,0,travel.z)
	var speed:=horizontal.length()/maxf(dt,.001)
	var sprint:=smoothstep(4.5,7.5,speed)
	var turn:=absf(angle_difference(yaw,p.rotation.y))
	yaw=p.rotation.y
	stride=stride.lerp(horizontal.normalized()*(.28+.086*sprint)*smoothstep(.05,3.4,speed),w)
	crouch=lerpf(crouch,float(p.is_crouching),w)
	drop=lerpf(drop,float(p.is_downed),1.-exp(-7.*dt))
	var vy:float=p.velocity.y if local else travel.y/maxf(dt,.001)
	var grounded:bool=p.is_on_floor() if local and p.is_physics_processing() else true
	var stair:=false
	var low:=0.
	for side in [-1,1]:
		var phase:float=p.pace+(PI if side<0 else 0.)
		var lift_step:=maxf(0.,cos(phase))*smoothstep(.01,.24,p.swing)
		var at:Vector3=p.global_transform*(Vector3(.133*side,0,-.123 if local else .011)+stride*sin(phase)*(1.-.38*injury if side<0 else 1.))
		var hit:=trace(at)
		if not local and (hit.is_empty() or p.position.y-hit.position.y>.22): grounded=false
		if hit.has("stair"):
			stair=true
			if support<.01: stair_anchor=hit.position
		if not hit.is_empty() and grounded:
			at=hit.position
			normals[side]=normals[side].lerp(hit.normal,w).normalized()
			low=minf(low,at.y-p.global_position.y)
		else: at.y=p.global_position.y
		var stance:bool=lift_step<.06 and grounded and turn<.11 and not p.is_downed
		if stance and locked[side] and feet[side].distance_squared_to(at)<.033: at=feet[side]
		locked[side]=stance
		at.y+=lift_step*(.126+.08*sprint)
		feet[side]=at
	if grounded and fall< -2.8: impact=maxf(impact,smoothstep(2.8,11.,-fall))
	fall=vy
	impact=move_toward(impact,0.,dt*2.8)
	airborne=lerpf(airborne,float(not grounded),w)
	climb=lerpf(climb,float(stair and speed>.1),w)
	# Search the next tread, without changing floor angles or snap.
	var brace:=false
	if stair and speed>.1:
		var forward:Vector3=p.global_position-p.global_basis.z*.41-p.global_basis.x*.19
		var q:=PhysicsRayQueryParameters3D.create(forward+Vector3.UP*1.08,forward-Vector3.UP*.2,p.collision_mask,[p.get_rid()])
		var tread:Dictionary=p.get_world_3d().direct_space_state.intersect_ray(q)
		if not tread.is_empty() and tread.position.y>p.global_position.y+.28:
			stair_anchor=tread.position+Vector3.UP*.064
			brace=true
	support=lerpf(support,float(brace),w)
	pelvis=lerpf(pelvis,clampf(low,-.145,0.)-.051-.035*p.swing-.02*injury*maxf(0.,sin(p.pace)),w)
	var aid:=assist*(1.-.5*lift)
	var sink:=maxf(.363*crouch,.295*aid)
	body.scale=Vector3.ONE
	var supine:=1.53-.415*smoothstep(.9,1.99,p.rescue)
	# Pivot about the seated hips, so the boots remain grounded during a lift.
	body.position=Vector3(.028*sin(p.pace)*p.swing,lerpf(pelvis-sink-.17*impact,.386-.875*cos(supine),drop),lerpf(.07*crouch,-.875*sin(supine),drop))
	body.rotation.x=lerpf(-.106*p.swing-.064*crouch-.32*aid-.047*pant*resting-.31*support,supine,drop)
	body.rotation.z+=.042*injury*resting+.006*shiver
	if local:
		bib.visible=drop<.1 and not p.is_downed
		waist.visible=bib.visible
		bib.scale=Vector3(1.,.87-.21*crouch,1.)
		bib.position=Vector3(0,.106+.137*crouch,.272+.018*crouch+.14*aid+.081*p.swing)
	for side in [-1,1]:
		var thigh=body.get_node("Leg%d"%side)
		thigh.position.z=.134 if local else 0.
		var shin=thigh.get_node("Knee")
		var boot=shin.get_node("Boot")
		var ankle:Vector3=feet[side]+normals[side]*.136
		ankle=ankle.lerp(p.global_transform*Vector3(.15*side,.235+.12*side*signf(vy),.17*side),airborne)
		ankle=ankle.lerp(thigh.global_position+p.global_basis*Vector3(.071*side,-.241,-.673),drop)
		var axis:Vector3=ankle-thigh.global_position
		var r:=clampf(axis.length(),.12,.739)
		var along:=axis.normalized()
		var pole:Vector3=-p.global_basis.z+side*.19*p.global_basis.x
		var h:float=(r*r+.405*.405-.334*.334)/(2.*r)
		var bend:Vector3=along*h+pole.slide(along).normalized()*sqrt(maxf(0.,.405*.405-h*h))
		thigh.global_basis=p.global_basis*Basis(Quaternion(Vector3.DOWN,p.global_basis.inverse()*bend.normalized()))
		var lower:Vector3=ankle-shin.global_position
		shin.global_basis=p.global_basis*Basis(Quaternion(Vector3.DOWN,p.global_basis.inverse()*lower.normalized())).scaled_local(Vector3(1,clampf(lower.length()/.334,.88,1.19),1))
		var up:Vector3=normals[side].lerp(Vector3.UP,airborne).normalized()
		boot.global_basis=Basis.looking_at(-p.global_basis.z.slide(up),up)
		boot.global_basis=boot.global_basis.slerp(p.global_basis*Basis(Vector3.RIGHT,1.44),drop)
		boot.global_position=ankle+boot.global_basis.y*.334

func arms():
	var down_help:=smoothstep(0.,.34,p.rescue)*drop
	var helper=null
	if down_help>0.:
		for other in p.game.players.get_children():
			if other!=p and other.rig.target_id==int(str(p.name)):
				helper=other
				break
	var hand_busy:=assist>0. or interrupted>0.
	var using_bag:=bag and not hand_busy and meal<=0.
	carried.visible=not view_tool.is_empty() and p.remote_cut<=0. and not p.is_downed and assist<.01 and warm<.15 and not using_bag and p.float_point==Vector3.ZERO
	if carried.visible:
		carried.mesh=Kit.geometry("Breaker") if view_tool=="axe" else Art.geometry(view_tool.capitalize())
	held.visible=not local and meal>0.
	handset.visible=not local and radio>0.
	pouch.visible=not local and using_bag
	var mouth:=0.
	if meal>0.:
		var t:=1.-meal/(1.23 if held.mesh==Kit.geometry("Flask") else .91)
		mouth=smoothstep(0.,.42,t)*(1.-smoothstep(.66,1.,t))
	for side in [-1,1]:
		var arm=body.get_node("Arm%d"%side)
		var fore=arm.get_node("Forearm")
		var toward:=Vector3(.264*side,.75,-.137)
		var weight:=0.
		if resting>0.:
			toward=Vector3(.067*side,1.04,-.239).lerp(Vector3(.065*side,1.374,-.331),warm)
			weight=maxf(warm,resting*injury*(1. if side<0 else .56))
		if side<0 and support>.03 and not hand_busy:
			toward=body.to_local(stair_anchor)
			weight=support
		if using_bag:
			toward=Vector3(.082*side,1.01+.05*sin(clock*6.)*side,-.337)
			weight=1.
		if side>0 and carried.visible and weight<.05 and not hand_busy:
			toward=Vector3(.293,1.02+.087*sin(p.pace)*p.swing-.105*impact,-.473)
			weight=.86
		if side<0 and (meal>0. or radio>0.):
			toward=Vector3(-.23,.92,-.185).lerp(Vector3(-.072,1.494,-.254),maxf(mouth,radio))
			weight=1.
		if side>0 and helper:
			toward=body.to_local(helper.global_position+Vector3.UP*(1.04+.42*smoothstep(1.,2.,p.rescue)))
			weight=down_help
		var base:Vector3=arm.global_position
		var goal:Vector3=(arm.global_transform*Vector3(0,-.61,-.13)).lerp(body.to_global(toward),weight)
		if assist>0.: goal=goal.lerp(wrist+p.global_basis.x*(.056*side),assist)
		var line:Vector3=goal-base
		var reach:=clampf(line.length(),.12,.635)
		var elbow:Vector3=line.normalized()*reach*.5+(p.global_basis*Vector3(side*.55,-1,.8)).slide(line.normalized()).normalized()*sqrt(maxf(.0001,.322*.322-reach*reach*.25))
		var rest:Basis=arm.global_basis.orthonormalized()
		var pivot:=Vector3(0,-.283,0)
		var mix_amount:=maxf(weight,assist)
		var upper:=Basis(Quaternion(Vector3.DOWN,body.global_basis.inverse()*elbow.normalized()))
		arm.global_basis=rest.slerp((body.global_basis*upper).orthonormalized(),mix_amount)
		var mid:Vector3=arm.to_global(pivot)
		var lower:=Basis(Quaternion(Vector3(0,-.327,-.13).normalized(),body.global_basis.inverse()*(goal-mid).normalized()))
		fore.global_basis=arm.global_basis.orthonormalized().slerp((body.global_basis*lower).orthonormalized(),mix_amount)
		fore.global_position=mid-fore.global_basis*pivot
		if side<0:
			var palm:Vector3=fore.to_global(Vector3(0,-.61,-.13))
			for obj in [held,handset,pouch]:
				if obj.visible:
					obj.global_position=palm+body.global_basis*Vector3(.045,.02,-.045)
					obj.global_rotation=body.global_rotation
			if held.visible and held.mesh==Kit.geometry("Flask"): held.rotate_object_local(Vector3.RIGHT,mouth*1.11)
