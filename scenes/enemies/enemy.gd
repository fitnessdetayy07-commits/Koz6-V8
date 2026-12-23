extends CharacterBody3D
const S = preload("res://scripts/shapes.gd")
var hp := 3:
	set(value):
		var hurt:=value<hp and hp>0 and is_node_ready() and is_inside_tree()
		hp=value
		if hurt and (figure or has_node("Wolf")): react_to_loss()
var stagger:=Vector3.ZERO
var flinch:=0.

func react_to_loss():
	var away:=kick
	away.y=0.
	if away.length_squared()<.01:
		var players=get_node_or_null("../../Players")
		var nearest:=INF
		if players:
			for actor in players.get_children():
				var dist:=global_position.distance_squared_to(actor.global_position)
				if dist<nearest:
					nearest=dist
					away=global_position-actor.global_position
	away.y=0.
	if away.is_zero_approx(): away=global_basis.z
	away=away.normalized()
	stagger=global_basis.inverse()*away
	flinch=.29
	if hp>0: return
	# The authority may free the enemy immediately. Keep only visual meshes.
	var world:=get_parent().get_parent()
	if not world or int(world.get_meta("fall_count",0))>=4: return
	var pivot:=Node3D.new()
	world.add_child(pivot)
	world.set_meta("fall_count",int(world.get_meta("fall_count",0))+1)
	pivot.tree_exiting.connect(func():
		world.set_meta("fall_count",maxi(0,int(world.get_meta("fall_count",1))-1))
	,CONNECT_ONE_SHOT)
	var start:=global_position
	var center:=start+Vector3.UP*.54
	pivot.global_position=center
	for src in find_children("*","MeshInstance3D",true,false):
		if not src.visible or not src.mesh: continue
		var copy:=MeshInstance3D.new()
		copy.mesh=src.mesh
		copy.material_override=src.material_override
		for i in src.mesh.get_surface_count():
			copy.set_surface_override_material(i,src.get_surface_override_material(i))
		pivot.add_child(copy)
		copy.global_transform=src.global_transform
	var axis:=Vector3.UP.cross(away).normalized()
	var tumble:=pivot.create_tween()
	tumble.tween_method(func(t:float):
		var y:=maxf(.27,.54+.55*t-4.9*t*t)
		pivot.global_position=start+away*(.31*(1.-exp(-7.*t)))+Vector3.UP*y
		pivot.global_basis=Basis(axis,1.42*smoothstep(0.,.39,t))
	,0.,.48,.48)
	tumble.tween_property(pivot,"position:y",-1.7,.35).as_relative().set_delay(.45)
	tumble.tween_callback(pivot.queue_free)

# W kimliği bütün eşlerde aynı olduğundan ek RPC alanı gerekmez.
const TYPES = ["shadow","wolf","scout","heavy"]
const SPEED = {"wolf":2.95,"scout":4.7,"heavy":2.1,"shadow":3.65}
const BITE = {"wolf":16,"scout":13,"heavy":24,"shadow":18}
const TINT = {"scout":Color("e4ab62"),"heavy":Color("946856"),"shadow":Color("382955")}
static var coats := {}
var archetype := ""
const BESTIARY := {
	"wolf":["Kurt",3,"Ateşe dön"],"scout":["Öncü",3,"Mesafeni koru"],
	"heavy":["Yıkıcı",3,"Duvarları koru"],"shadow":["Gölge",3,"Meşaleyle uzaklaştır"],
	"watcher":["İzleyici",3,"Gözünü ayırma"],"screamer":["Çığlıkçı",3,"Vurarak sustur"],
	"crawler":["Sürüngen",2,"Yana kaç"],"blind":["Kör Avcı",5,"Çömel ve sessiz kal"],
	"alpha":["Alfa Kurt",6,"Sürüyü dağıt"],"mother":["Ana Taklitçi",9,"Birlikte kal"]
}
const SPECIAL := {"watcher":[4.4,14],"screamer":[2.65,11],"crawler":[3.45,14],
	"blind":[4.25,23],"alpha":[3.75,22],"mother":[3.8,26]}
var figure:Node3D
var limbs:=[]
var ability:=0.
var charge:=0.
var rush:=0.
var heading:=Vector3.ZERO
var rally:=0.
var alert:=0.
var noise:=Vector3.ZERO
var focus_id:=-1
var route:=""
var waypoint:=Vector3.ZERO
var breach_target:Node3D
var next_ambush:=0.
var hide_until:=0.
var next_commit:=0.
var commit_until:=0.
const Hunt=preload("res://scripts/hunt_pack.gd")

func title()->String:
	return "%s · %d/%d"%[BESTIARY[archetype][0],hp,BESTIARY[archetype][1]]

func make_figure():
	var skin:Color={"watcher":Color("253640"),"screamer":Color("803d43"),"crawler":Color("503b46"),"blind":Color("675949"),"mother":Color("372a48")}[archetype]
	var bone:=Color("dbcea7")
	var low:=archetype=="crawler"
	var crown:=archetype=="mother"
	var width:=.42 if archetype in ["blind","mother"] else .27
	var h:=.63 if low else (2.48 if crown else (2.19 if archetype=="watcher" else 1.92))
	S.collider(self,Vector3.UP*h*.5,Vector3(width*2.,h,1.46 if low else .64))
	figure=Node3D.new()
	add_child(figure)
	S.cone(figure,Vector3.UP*h*.59,width*.52,width,h*.4,skin).scale.z=2.4 if low else .75
	var dark:=skin.darkened(.42)
	if crown:
		S.cone(figure,Vector3.UP*.88,.56,.23,1.47,dark)
		S.cone(figure,Vector3.UP*1.81,.57,.27,.4,skin.lightened(.13)).scale.z=.74
		for j in 7:
			var a:=TAU*j/7.
			S.cone(figure,Vector3(sin(a)*.47,.41,cos(a)*.47),.024,.15,.76,skin).rotation.z=.17*sin(a)
	elif low:
		S.rock(figure,Vector3(0,.36,0),Vector3(.58,.52,1.24),dark)
		for j in 4:
			S.cone(figure,Vector3(0,.66,j*.21-.21),.092,0,.26,bone).rotation.x=.6
	elif archetype=="blind":
		S.cone(figure,Vector3.UP*1.32,.53,.43,.48,dark).scale.z=.7
		S.cone(figure,Vector3.UP*.84,.36,.31,.24,Color("412727"))
	elif archetype=="watcher":
		S.cone(figure,Vector3.UP*1.19,.23,.36,1.17,dark)
		S.cone(figure,Vector3.UP*1.85,.37,.09,.69,skin)
	else:
		S.rock(figure,Vector3(0,1.43,-.12),Vector3(.61,.52,.53),dark)
		for j in 3:
			S.cone(figure,Vector3(0,1.31+j*.1,-.35),.086,.102,.044,Color("ff5028"),true)
	var face:=Vector3(0,h*.88,-.56 if low else -.095)
	S.rock(figure,face,Vector3(.39,.46,.39),skin.lightened(.12))
	S.cone(figure,face+Vector3(0,-.04,-.145),.087,.147,.32,bone)
	if archetype=="blind":
		S.box(figure,face+Vector3(0,.01,-.18),Vector3(.39,.116,.2),Color("401e20"))
	elif archetype=="screamer":
		S.rock(figure,face+Vector3(0,-.104,-.25),Vector3(.148,.29,.1),Color("23090c"))
	for side in [-1,1]:
		if not low:
			for rib in 3:
				var y:=h*(.72-.054*rib)
				var z:=-width*(.76-.055*rib)
				if archetype=="watcher": z=-.34
				if archetype=="blind": z=-.36
				if crown: z=-.43+.083*rib
				S.box(figure,Vector3(side*width*.36,y,z),Vector3(width*.67,.037,.06),bone.darkened(.35)).rotation.z=side*.38
		if archetype!="blind":
			S.rock(figure,face+Vector3(side*.064,.034,-.246),Vector3(.116,.135,.06),dark)
			S.cone(figure,face+Vector3(side*.064,.034,-.262),.032,.018,.068,Color("ffa342"),true)
		if crown or archetype=="watcher":
			for j in (3 if crown else 1):
				S.cone(figure,face+Vector3(side*(.13+.09*j),.24-.054*j,0),.062,0,.61-.085*j,bone).rotation.z=-side*(.34+.27*j)
		for arm in [false,true]:
			var joint:=Node3D.new()
			figure.add_child(joint)
			limbs.append(joint)
			joint.position=Vector3(side*width*(1. if arm else .52),h*(.75 if arm else .45),(-.43 if arm else .4) if low else 0.)
			var length:=joint.position.y*(.84 if arm else 1.)
			S.cone(joint,Vector3.DOWN*length*.5,.048,.106,length,skin)
			if arm and not low:
				S.rock(joint,Vector3.DOWN*.055,Vector3(.41,.39,.46) if archetype=="blind" else Vector3(.26,.26,.29),dark)
				S.cone(joint,Vector3.DOWN*length*.72,.066,.097,length*.34,dark)
			S.cone(joint,Vector3.DOWN*length,.015,.069,.22,bone).rotation.x=.71
			joint.rotation.z=side*(.48 if low else .14)


var contact_wait := 0.0
var slowed := 0.0
var kick := Vector3.ZERO
var cooldown := 0.0
var goal := Vector3.ZERO
var yaw := 0.0
var gait := 0.0
var stride_speed := 0.0
var previous_yaw := 0.0
var bank := 0.0
var windup := 0.0
var recoil_pose := 0.0
const MAX_BANK := PI/15.0
var legs := []
const Art=preload("res://scripts/models.gd")
var neck:MeshInstance3D
var brush:MeshInstance3D
var motion:=0.0
var breath:=0.0
var prev := Vector3.ZERO

func style_pack():
	if archetype=="": archetype=TYPES[str(name).trim_prefix("W").to_int()%TYPES.size()]
	if archetype=="alpha":
		for side in [-1,1]:
			for j in 4:
				S.cone($Wolf,Vector3(side*.22,1.13,-.53+.2*j),.13,.0,.46-.06*j,Color("443a39")).rotation.x=.61
			S.rock(neck,Vector3(side*.109,.059,-.159),Vector3(.073,.05,.073),Color("bd4d19"))
		return
	if archetype=="wolf": return
	for part in get_children():
		if not part is MeshInstance3D: continue
		for i in part.mesh.get_surface_count():
			var source=part.mesh.surface_get_material(i)
			if not source is BaseMaterial3D: continue
			var key := [archetype,source]
			if not coats.has(key):
				var mat=source.duplicate()
				mat.albedo_color=TINT[archetype]
				if archetype=="shadow":
					mat.emission_enabled=true
					mat.emission=Color(.033,.006,.07)
				coats[key]=mat
			part.set_surface_override_material(i,coats[key])
	if archetype=="heavy":
		$Wolf.scale=Vector3(1.28,1.15,1.04)
		neck.scale*=1.16
		for child in get_children():
			if child is CollisionShape3D:
				child.shape.size=Vector3(1.13,1.4,1.88)
				child.position.y=.7

func _ready():
	collision_mask |= 256
	goal=position
	previous_yaw=rotation.y
	prev=position
	set_meta("kind","wolf")
	set_meta("persistent",false)
	if archetype in SPECIAL:
		hp=BESTIARY[archetype][1]
		if archetype!="alpha":
			make_figure()
			return
		scale=Vector3.ONE*1.23
	S.collider(self,Vector3.UP*0.62,Vector3(0.87,1.23,1.77))
	Art.part(self,"Wolf")
	neck=Art.part(self,"WolfHead",Vector3(0,.986,-.645))
	brush=Art.part(self,"Brush",Vector3(0,.73,.525))
	for i in 4:
		legs.append(Art.part(self,"Paw"+str(i),Vector3(-.129 if i<2 else .129,.689,.383 if i%2 else -.419)))
	style_pack()

func blocked_by_structure(target: Node3D) -> bool:
	var offset := Vector3.UP*.62
	var query := PhysicsRayQueryParameters3D.create(global_position+offset,target.global_position+offset,256)
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()

var retreat_left:=0.
var fled:=false
func hunt(game,delta: float):
	cooldown-=delta
	contact_wait-=delta
	slowed-=delta
	ability-=delta
	alert-=delta
	rally-=delta
	rush-=delta
	var pace:float=SPECIAL[archetype][0] if archetype in SPECIAL else SPEED[archetype]
	var damage:int=SPECIAL[archetype][1] if archetype in SPECIAL else BITE[archetype]
	var target
	var nearest := INF
	var best_score := INF
	for id in game.stats:
		if game.stats[id].down>0: continue
		var p = game.session.get_player(id)
		var dist := position.distance_to(p.position)
		if game.stats[id].get("explore",false): continue
		# Re-evaluate point-blank contacts at physics rate, including a silent blind hunter.
		if dist>1.75 and id!=focus_id: continue
		if dist>1.65 and archetype=="blind" and float(game.hearing.get(id,0.))<dist: continue
		var score:float=dist
		if score<best_score:
			best_score=score
			nearest=dist
			target=p
	var dir := Vector3.ZERO
	if target:
		dir=position.direction_to(target.position)
		if archetype=="blind":
			noise=target.position
			alert=3.
		if nearest>3.2 and route in ["flank","ambush"]:
			dir=position.direction_to(waypoint)
		if route=="wait" and nearest>6.:
			dir=Vector3.ZERO
			cooldown=maxf(cooldown,.32)
		if route=="ambush": pace*=1.31
		if route=="press": pace*=1.12
	elif alert>0.:
		if route=="siege" and Hunt.usable(breach_target):
			dir=position.direction_to(breach_target.position)
		elif position.distance_to(noise)>1.:
			dir=position.direction_to(noise)
		else:
			rotation.y+=delta*1.58
	var scared := false
	for fire in game.fires.get_children():
		if fire.heat()>0 and position.distance_to(fire.position)<(2.7 if archetype=="shadow" else 5.4):
			scared=true
			dir=fire.position.direction_to(position)
			break
	dir.y=0
	windup=0.0
	if archetype=="shadow" and target and nearest<7. and game.stats[int(str(target.name))].torch:
		scared=true
		dir=-position.direction_to(target.position)
	if not fled and hp==1 and target and archetype in ["wolf","scout","blind"] and not has_meta("raider"):
		retreat_left=2.6
		fled=true
	if retreat_left>0.:
		retreat_left=maxf(0.,retreat_left-delta)
		scared=true
		dir=(target.position if target else noise).direction_to(position)
		dir.y=0.
	if scared:
		charge=0.
		rush=0.
	elif target:
		var id:=int(str(target.name))
		var watched:bool=(-target.basis.z).dot(-dir)>.67
		if archetype=="watcher" and watched and not blocked_by_structure(target):
			dir=Vector3.ZERO
			cooldown=maxf(cooldown,.46)
		if archetype=="mother" and game.companion(id):
			pace*=.6
			damage=13
		if archetype=="screamer" and nearest<7. and ability>0.: dir=-dir
		if archetype in ["screamer","alpha","crawler","shadow","mother"] and route not in ["wait","flank"] and ability<=0. and charge<=0. and nearest>1.8 and nearest<16. and not blocked_by_structure(target):
			match archetype:
				"screamer","alpha":
					charge=1.65
					game.tell(id,title()+" · Seslenmeden vur!")
				"crawler","shadow","mother":
					if nearest<9.:
						charge=.74
						heading=dir.normalized()
						game.tell(id,title()+" · Yana kaç!")
	if charge>0.:
		dir=Vector3.ZERO
		charge=maxf(0.,charge-delta)
		windup=1.
		cooldown=maxf(cooldown,.38)
		if charge<=0.:
			ability=12.
			if archetype in ["screamer","alpha"]:
				game.pack_call(self,target.position if target else position)
			else: rush=.55
	if rush>0.:
		dir=heading
		pace=10.
	if rally>0.: pace*=1.22
	var reach: float = 1.75+.36*pace
	if not scared and target and nearest<reach and cooldown<.36 and not Hunt.obstruction(self,target.position,256|24):
		var victim: Dictionary=game.stats[int(str(target.name))]
		var exposed: bool = victim.get("bite_guard",0.)<=0. and not victim.practice and not victim.warm and not victim.sheltered
		if exposed and (nearest>=1.75 or cooldown>0):
			windup=(1.0-smoothstep(1.75,reach,nearest))*(1.0-smoothstep(0.0,.36,cooldown))
		elif exposed:
			if victim.hp<victim.get("max_hp",100)*.35: damage=maxi(1,roundi(damage*.7))
			var dealt:int=game.bite(int(str(target.name)),position,damage)
			if dealt==0: flinch=.36
			cooldown=1.45
			kick=-dir*3
	velocity=dir.normalized()*(5.2 if scared else pace)*(.4 if slowed>0 else 1.0)+kick
	kick=kick.move_toward(Vector3.ZERO,delta*22)
	if dir.length_squared()>0.01:
		rotation.y=lerp_angle(rotation.y,atan2(-dir.x,-dir.z),minf(1,delta*9))
	move_and_slide()
	if get_slide_collision_count()>0:
		for i in get_slide_collision_count():
			var obj = get_slide_collision(i).get_collider()
			if obj and obj.name=="Ground": continue
			if archetype=="watcher" and dir.is_zero_approx(): continue
			rush=0.
			kick=Vector3(dir.z,0,-dir.x)*3.5
			if scared or not obj or not obj.has_meta("structure") or obj.state.hp<=0: continue
			if obj.state.get("open",false): continue
			if route=="siege" and obj==breach_target:
				kick=Vector3.ZERO
				if contact_wait>0. and contact_wait<.38: windup=1.-contact_wait/.38
			if obj.structure_type in ["base","loft","stairs","roof"]: continue
			var spike: bool = obj.structure_type=="spikes"
			if spike: slowed=1.5
			if contact_wait>0: continue
			contact_wait=1.0
			obj.damage_structure(35 if archetype=="heavy" else 10)
			if spike:
				hp-=1
				if hp<=0:
					game.drops(position,"raw",2)
					game.enemies.remove_child(self)
					queue_free()
					return
			break
	position=game.forest.valley.seat(position.clamp(-Vector3.ONE*game.limit,Vector3.ONE*game.limit))

func _process(delta):
	if not multiplayer.is_server():
		position=position.lerp(goal,minf(1,delta*17))
		rotation.y=lerp_angle(rotation.y,yaw,minf(1,delta*16))
	flinch=maxf(0.,flinch-delta)
	var recoil:=stagger*sin(PI*flinch/.29)
	var step:=position.distance_to(prev)
	var dt := maxf(.001,delta)
	var blend := 1.0-exp(-13.0*delta)
	stride_speed=lerpf(stride_speed,minf(step/dt,7.0),blend)
	if figure:
		prev=position
		breath+=delta
		gait+=step*3.8
		var swing:=minf(1.,stride_speed*.36)*sin(gait)
		figure.position.x=.12*recoil.x
		figure.position.z=.12*recoil.z
		figure.rotation.z=-.24*recoil.x
		figure.position.y=.022*sin(breath*3.)+.046*absf(swing)
		figure.rotation.x=lerpf(figure.rotation.x,-.12+.43*windup+.31*recoil.z,blend)
		for j in limbs.size():
			limbs[j].rotation.x=swing*(.5 if j in [0,3] else -.5)+(windup*1.6+.19 if j%2 else 0.)
		return
	var stride: float = (1.15+.12*stride_speed)*$Wolf.scale.z
	var frequency := stride_speed/stride
	gait=fposmod(gait+TAU*frequency*delta,TAU)
	var turn := angle_difference(previous_yaw,rotation.y)/dt
	previous_yaw=rotation.y
	bank=lerpf(bank,clampf(turn*stride_speed*.025,-MAX_BANK,MAX_BANK),blend)
	recoil_pose=lerpf(recoil_pose,windup,1.0-exp(-22.0*delta))
	var bound:=smoothstep(3.0,5.8,stride_speed)
	var heave:=motion*(.026*cos(2.*gait)+.048*bound*sin(gait))
	var resting:=.009*(1.-motion)*sin(3.*breath)
	var terrain_pitch:=0.0
	var forest=get_parent().get_parent().get_node_or_null("Forest")
	if forest:
		var up:Vector3=forest.valley.normal_at(position)
		terrain_pitch=clampf(up.dot(global_basis.z),-.24,.24)
	$Wolf.rotation.x=lerpf($Wolf.rotation.x,terrain_pitch+.036*bound*sin(gait+.46),blend)
	$Wolf.rotation.z=bank-.24*recoil.x
	$Wolf.position=Vector3(.65*sin(bank),-.05*recoil_pose+heave+resting,.085*recoil_pose)+recoil*.11
	neck.position=Vector3(-.33*sin(bank),.986+.62*terrain_pitch+.055*recoil_pose+heave*.62+resting,-.645+.21*recoil_pose)+recoil*.18
	neck.rotation.z=bank*.65
	prev=position
	breath+=delta
	motion=minf(1.0,stride_speed*.33)
	neck.rotation.x=.23*recoil_pose+.035*sin(breath*3)+.062*motion*sin(2*gait)
	neck.rotation.y=.13*(1.0-motion)*sin(breath*1.3)
	brush.position.y=.73-.51*terrain_pitch+heave*.78+resting
	brush.rotation.y=.18*sin(3*breath)+.16*motion*sin(gait)
	brush.rotation.x=-.32*motion+.07*sin(2*breath)
	var amplitude := lerpf(.38,.62,smoothstep(1.0,5.0,stride_speed))*motion
	for i in 4:
		var phase:=gait+(PI if i in [1,2] else 0.0)
		var rear:=i%2==1
		phase+=bound*((1.24 if rear else -.54)+(.29 if i>=2 else 0.))
		var recovery:=maxf(0.,-cos(phase))
		legs[i].rotation.x=sin(phase+.12*sin(phase*2.))*amplitude
		var ground_offset:=0.0
		if forest:
			var foot:=global_transform*Vector3(legs[i].position.x,0,legs[i].position.z)
			ground_offset=clampf(forest.valley.height(foot)-forest.valley.height(position),-.15,.15)
		legs[i].position.y=.689+ground_offset+(.067+.056*bound)*motion*recovery+heave*.33-.075*motion*pow(sin(phase),2)
