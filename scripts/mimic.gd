extends CharacterBody3D

const Models=preload("res://scripts/models.gd")
const Shapes=preload("res://scripts/shapes.gd")
enum {HIDDEN, WATCH, LURE, HUNT, FLEE}
var mind:=preload("res://scripts/mimic_mind.gd").new()
var lab_copy:=false
var force_snow:=false
var reveal:=0.
var sense_timer:=0.
var drift:=Vector3.ZERO
var spines:Array[Node3D]=[]
var state:=HIDDEN
var victim:=0
var injured:=false
var mask_id:=0
var remaining:=0.
var wait:=0.
var next_call:=0.
var night:=-1
var demo:=false
var calls:={}
var goal:=Vector3.ZERO
var yaw:=0.
var pose: Node3D
var eyes: Array[Node3D] = []
const persistent := false
const hide_nametag_for_clone := true
var bait:=Node3D.new()
var last:=Vector3.ZERO
var gait:=0.
var motion:=0.
var pursuit:=0.
var recoil_time:=0.
var previous_pose:=HIDDEN
var breathing:=0.
var footprints:=[]
var memory:Array[Dictionary]=[]
var sample_clock:=0.
var follow_yaw:=0.
var lure_clock:=0.
var trail:=0.
var heard_serial:=-1
var listen_left:=0.
var ambush_goal:=Vector3.INF
var heard_at:=Vector3.INF
var sidestep:=0.
var sync_time:=0.
@onready var game=get_parent()

func _ready():
	name="CampActor" if lab_copy else "Echo"
	collision_mask=0 if lab_copy else 1|8|16|256|512
	set_meta("kind","mimic")
	Shapes.collider(self,Vector3.UP*.91,Vector3(.55,1.82,.45))
	set_meta("persistent",persistent)
	set_meta("hide_nametag_for_clone",hide_nametag_for_clone)
	add_child(bait)
	bait.top_level=true
	Models.loot(bait,"berry")
	active(false)

func active(value:bool):
	visible=value
	collision_layer=1 if value and not lab_copy else 0
	bait.visible=false
	if not value:
		state=HIDDEN
		recoil_time=0.
		previous_pose=HIDDEN
		motion=0.
		pursuit=0.
		injured=false
		release_clone()
		for mark in footprints: mark.queue_free()
		footprints.clear()

func release_clone():
	memory.clear()
	sample_clock=0.
	lure_clock=0.
	if pose:
		remove_child(pose)
		pose.queue_free()
		pose=null
	eyes.clear()
	spines.clear()
	reveal=0.
	mask_id=0

func disguise(id:int):
	if pose and id==mask_id: return
	release_clone()
	mask_id=id
	pose=Node3D.new()
	pose.name="Clone"
	pose.set_meta("persistent",persistent)
	pose.set_meta("hide_nametag_for_clone",hide_nametag_for_clone)
	add_child(pose)
	Models.camper(pose,id)
	for signum in [-1,1]:
		var eye=Shapes.rock(pose.get_node("Face"),Vector3(.055*signum,.062,-.163),Vector3(.024,.013,.012),Color("ffcb71"))
		eyes.append(eye)
		eye.hide()
		eye.material_override=eye.material_override.duplicate()
		eye.material_override.emission_enabled=true
		eye.material_override.emission=Color("ffa541")

	# Sırtta açılan kemik çıkıntıları ve elden uzayan pençeler.
	for i in 5:
		var spike:=Shapes.cone(pose,Vector3(0,.92+i*.119,.11),.061,.003,.49,Color("c2b79a"))
		spike.rotation.x=1.12
		spike.hide()
		spines.append(spike)
	for side in [-1,1]:
		for finger in [-1,0,1]:
			var claw:=Shapes.cone(pose.get_node("Arm%d"%side),Vector3(.044*finger,-.74,0),.003,.029,.37,Color("4e241e"))
			claw.rotation.z=finger*.22
			claw.hide()
			spines.append(claw)

func begin_watch(at:Vector3):
	mind.begin(game.session.world_seed,game.day,victim,at)
	state=WATCH
	heard_serial=-1
	listen_left=0.
	ambush_goal=Vector3.INF
	heard_at=Vector3.INF
	remaining=2. if demo else 4.+mind.patience*6.
	next_call=0.
	trail=0.
	sidestep=0.
	sense_timer=0.
	sync_time=0.
	drift=Vector3.ZERO

func appear(preview:=false):
	if game.stats.is_empty(): return
	var best:=-1.
	for id in game.stats:
		if game.stats[id].down>0: continue
		if preview and id!=1: continue
		var nearest:=200.
		for other in game.stats:
			if other!=id and game.stats[other].down<=0:
				nearest=minf(nearest,game.session.get_player(id).position.distance_to(game.session.get_player(other).position))
		if game.stats[id].get("zone_id","") in game.forest.valley.DANGER: nearest+=12.
		if nearest>best:
			victim=id
			best=nearest
	if best<0: return
	var p=game.session.get_player(victim)
	var copy:=victim
	for id in game.stats:
		if id==victim: continue
		copy=id
		if game.voice.can_imitate(id) or calls.has(id): break
	var forward:Vector3=-p.basis.z
	var found:=false
	var sky=game.forest.get_node("Sky")
	var foggy: bool=sky.environment.fog_enabled and sky.environment.fog_depth_end<115.0
	var camp: Node3D
	for fire in game.fires.get_children():
		if fire.heat()>0 and fire.position.distance_to(p.position)<10.0:
			camp=fire
			break
	for i in 32:
		var angle:float=(.14*i*(1 if i%2==0 else -1)) if preview else randf_range(-PI,PI)
		var at:Vector3=p.position+forward.rotated(Vector3.UP,angle)*(8. if preview else 16.)
		if not preview and i<12:
			if camp: at=camp.position+forward.rotated(Vector3.UP,angle)*9.0
			elif foggy: at=p.position+forward.rotated(Vector3.UP,angle*.42)*13.0
			else: at=p.position-forward.rotated(Vector3.UP,angle*.28)*15.0
		var occupied:=false
		for peer in game.stats:
			if game.session.get_player(peer).position.distance_to(at)<5.: occupied=true
		if occupied: continue
		if maxf(absf(at.x),absf(at.z))>game.limit-2. or not game.forest.clear_at(at,.8): continue
		position=game.forest.valley.seat(at)
		found=true
		break
	if not found: return
	demo=preview
	disguise(copy)
	active(true)
	last=position
	look_at(Vector3(p.position.x,position.y,p.position.z))
	begin_watch(p.position)

func repel():
	if not demo and state not in [FLEE,HIDDEN]: mind.repel(victim)
	flee()

func flee():
	if state==HIDDEN or state==FLEE: return
	state=FLEE
	remaining=5.
	bait.hide()

func clear_line(p)->bool:
	var q:=PhysicsRayQueryParameters3D.create(position+Vector3.UP*1.2,p.position+Vector3.UP*(.82 if p.is_crouching else 1.2),1|8|16|256|512,[get_rid(),p.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func cave_call(origin:Vector3) -> bool:
	if not multiplayer.is_server(): return false
	var source:=mask_id
	if not game.voice.can_imitate(source):
		for peer in game.stats:
			if game.voice.can_imitate(peer):
				source=peer
				break
	if not game.voice.can_imitate(source): return false
	game.voice.broadcast(source,origin,true)
	return true

func lure():
	var origin:=position+Vector3.UP*1.56
	game.mimic_voice_cue(mask_id,origin)
	next_call=calls.get(mask_id,6.)

func listen_to(id:int,h:Dictionary):
	if state not in [WATCH,LURE] or h.serial<=heard_serial: return
	heard_serial=h.serial
	var band:int=h.band
	mind.sound(victim,h.at,game.quiet.RANGE[band],game.quiet.LABELS[band])
	if state!=WATCH or listen_left>0. or ambush_goal.is_finite() or band<2: return
	heard_at=h.at
	listen_left=.72 if band==3 else 1.15
	var side:=mind.side
	if id!=victim: side=-side
	for signum in [side,-side]:
		var point:Vector3=game.quiet.flank(position,heard_at,signum)
		if maxf(absf(point.x),absf(point.z))>game.limit-2.: continue
		if game.forest.clear_at(point,.65):
			ambush_goal=game.forest.valley.seat(point)
			break
	remaining=listen_left+2.35

func hear_chat():
	if state not in [WATCH,LURE] or demo: return
	var best:=0.
	var who:=-1
	for id in game.quiet.traces:
		var h:Dictionary=game.quiet.pulse(id)
		if h.is_empty() or h.serial<=heard_serial: continue
		var score:float=game.quiet.heard(self,id,game.forest.get_node("Sky").rain_strength,false)
		if score>best:
			best=score
			who=id
	if who>=0: listen_to(who,game.quiet.traces[who])

func perceive(p,data:Dictionary,dt:float):
	sense_timer-=dt
	if sense_timer>0.: return
	var elapsed:=.15-sense_timer
	sense_timer=.15
	hear_chat()
	var sky=game.forest.get_node("Sky").environment
	var weather:bool=game.rain() or (sky.fog_enabled and sky.fog_depth_end<115.)
	mind.sense(victim,elapsed,position,-basis.z,p.position,clear_line(p),p.is_crouching,
		game.hearing.get(victim,0.),weather,data.get("zone_id",""))
	drift=Vector3.ZERO
	for fence in game.structures.get_children():
		if fence.structure_type!="spikes" or fence.state.hp<=0: continue
		if fence.position.distance_squared_to(position)>10.: continue
		drift=fence.position.direction_to(position)
		drift.y=0.
		break

func simulate(dt:float):
	if not game.running: return
	if not demo and game.phase<game.Visuals.DUSK:
		if visible: active(false)
		return
	if state==HIDDEN:
		if night!=game.day:
			night=game.day
			wait=randf_range(7,19) if night<=1 or randf()<.68 else INF
		wait-=dt
		if wait<=0:
			wait=INF
			appear()
		return
	if not game.stats.has(mask_id) or not game.stats.has(victim) or game.stats[victim].down>0:
		active(false)
		demo=false
		return
	var p=game.session.get_player(victim)
	var data:Dictionary=game.stats[victim]
	var dist:=position.distance_to(p.position)
	var dir:=position.direction_to(p.position)
	dir.y=0
	dir=dir.normalized()
	perceive(p,data,dt)
	var plan:=mind.tactic(position,dt,state==HUNT,state==LURE)
	var escape:=-dir
	var safe:=false
	for id in game.stats:
		var other=game.session.get_player(id)
		if game.stats[id].down>0: continue
		if id!=victim and other.position.distance_to(p.position)<6.: safe=true
		if (game.stats[id].torch and game.phase>=game.Visuals.DUSK and other.position.distance_to(position)<7.) or (id!=victim and other.position.distance_to(position)<4.):
			escape=other.position.direction_to(position)
			repel()
	for fire in game.fires.get_children():
		if fire.heat()>0 and position.distance_to(fire.position)<mind.warning_range():
			escape=fire.position.direction_to(position)
			repel()
	remaining-=dt
	next_call-=dt
	var speed:=0.
	if mind.reason=="İz kayboldu" and not demo: flee()
	if state==WATCH:
		if dist>16. or mind.reason in ["Yandan yaklaş","Kaynağı araştır"]: speed=1.9
		if remaining<=0:
			state=LURE
			remaining=18. if demo else 10.+mind.patience*10.-mind.hunger*3.
			bait.position=game.forest.valley.seat(position+dir*1.6)
			bait.show()
	if state==LURE:
		if next_call<=0: lure()
		var gap:=10. if demo else mind.lure_distance(victim)
		speed=-1.45 if dist<gap else (1.8 if dist>gap+5. else 0.)
		if injured and remaining>13.: speed=0.
		elif safe and dist<13.:
			# Gerçek takım arkadaşının ters yönüne çekil.
			var partner=game.session.get_player(mask_id)
			if partner:
				var away:Vector3=partner.position.direction_to(p.position)
				away.y=0.
				dir=(dir-away*.86).normalized()
				speed=-1.7
		if not safe and mind.cue=="Görüş" and (dist<mind.attack_range() or position_trap(p) or remaining<=0):
			state=HUNT
			remaining=10.
			bait.hide()
		elif remaining<=0 or (safe and dist<5.): flee()
	if state==HUNT:
		if safe or remaining<=0 or data.warm or data.sheltered: flee()
		elif dist<1.85 and clear_line(p):
			if not demo and not data.practice:
				data.hp=maxf(0.,data.hp-maxi(1,24-game.armor(victim)))
				game.Survival.wound(data,game.stores[victim].get("bandage",0))
			game.tell(victim,"Taklitçi! Ateşin yanına dön.")
			flee()
		else: speed=5.25+.55*mind.hunger
	if state!=FLEE and (not safe or mind.cue!="Görüş"):
		dir=plan
		if mind.reason=="Sahte kaçış": speed=2.8
		elif mind.reason=="Yandan yaklaş" and state==LURE: speed=1.8
		elif mind.reason=="Kaynağı araştır": speed=2.25+mind.curiosity
		if drift!=Vector3.ZERO and dir.dot(drift)<.1:
			dir=(dir+drift*1.6+drift.rotated(Vector3.UP,mind.side*PI*.5)).normalized()
			mind.reason="Kazıktan kaçın"
	if state==WATCH and heard_at.is_finite():
		listen_left=maxf(0.,listen_left-dt)
		if listen_left>0.:
			mind.reason="Ses dinliyor"
			dir=position.direction_to(heard_at)
			speed=0.
		elif ambush_goal.is_finite():
			mind.reason="Sesin yanına pusu"
			dir=position.direction_to(ambush_goal)
			speed=0. if position.distance_to(ambush_goal)<.32 else 2.1
			if speed==0.: dir=position.direction_to(heard_at)
	if state==FLEE:
		if remaining<=0:
			active(false)
			demo=false
			return
		dir=escape
		speed=5.9
	sidestep-=dt
	if sidestep>0: dir=dir.rotated(Vector3.UP,1.15)
	var facing:Vector3=-dir if state==FLEE or mind.reason=="Sahte kaçış" else dir
	if facing.is_zero_approx(): facing=-basis.z
	rotation.y=lerp_angle(rotation.y,atan2(-facing.x,-facing.z),minf(1.,dt*9.))
	velocity=dir*speed
	velocity.y=0
	move_and_slide()
	for i in get_slide_collision_count():
		if absf(get_slide_collision(i).get_normal().y)<.6: sidestep=.48
	position=game.forest.valley.seat(position.clamp(Vector3.ONE*(-game.limit+1),Vector3.ONE*(game.limit-1)))

func position_trap(p)->bool:
	return bait.visible and bait.position.distance_to(p.position)<1.35

func _physics_process(dt):
	if not game.running: return
	if multiplayer.is_server():
		var before:=state
		simulate(dt)
		sync_time-=dt
		if before!=state or sync_time<=0:
			sync_time=.1 if visible else 1.
			for id in game.stats:
				if id!=1: mirror.rpc_id(id,state,mask_id,position,rotation.y,bait.position,injured)
	elif visible:
		position=position.lerp(goal,minf(1.,dt*16))
		rotation.y=lerp_angle(rotation.y,yaw,minf(1.,dt*15))

@rpc("authority","call_remote","unreliable_ordered")
func mirror(mode:int,id:int,at:Vector3,angle:float,trap:Vector3,hurt:=false):
	if mode==HIDDEN:
		if visible: active(false)
		return
	if not visible:
		active(true)
		position=at
		last=at
		rotation.y=angle
	state=mode
	injured=hurt
	disguise(id)
	goal=at
	yaw=angle
	bait.visible=mode==LURE
	bait.position=trap

# Store only transient visual samples. Never move the collision body to the source.
func delayed_pose(source,dt:float)->Dictionary:
	sample_clock+=dt
	var turn:=0.
	if source:
		if memory.is_empty(): follow_yaw=source.rotation.y
		turn=clampf(angle_difference(follow_yaw,source.rotation.y),-.84,.84)
		follow_yaw=lerp_angle(follow_yaw,source.rotation.y,1.-exp(-3.*dt))
	if source and (memory.is_empty() or sample_clock-memory.back().stamp>=.033):
		memory.append({"stamp":sample_clock,"turn":turn,"stance":source.clone_stance(),
			"left":source.get_node("Visuals/Arm-1").rotation.x,
			"right":source.get_node("Visuals/Arm1").rotation.x})
	while not memory.is_empty() and sample_clock-memory[0].stamp>1.: memory.pop_front()
	while memory.size()>1 and memory[1].stamp<=sample_clock-.58: memory.pop_front()
	if memory.is_empty() or memory[0].stamp>sample_clock-.58: return {}
	return memory[0]

func snow_print(mark:Node3D):
	var boot:=Shapes.rock(mark,Vector3(0,.019,0),Vector3(.155,.019,.29),Color("576471"))
	var change:=mark.create_tween()
	change.tween_interval(.36)
	change.tween_property(boot,"scale",Vector3(.108,.018,.137),.63)
	for i in [-1,0,1]:
		var claw:=Shapes.rock(mark,Vector3(.062*i,.021,-.107),Vector3(.003,.011,.012),Color("363c49"))
		claw.rotation.y=-.31*i
		change.parallel().tween_property(claw,"scale",Vector3(.033,.013,.226),.63)

func _process(dt):
	if not visible or mask_id==0: return
	var step:=position.distance_to(last)
	last=position
	gait=fposmod(gait+step*(-3.6 if state==FLEE else 3.6),TAU)
	trail+=step
	if trail>.87:
		trail=0
		var mark:=Node3D.new()
		add_child(mark)
		mark.top_level=true
		mark.global_transform=global_transform
		if force_snow or position.distance_to(game.forest.valley.zones.snow)<84.:
			mark.global_basis=game.forest.valley.slope(position)*Basis(Vector3.UP,rotation.y)
			snow_print(mark)
		else:
			for i in [-1,0,1]:
				Shapes.rock(mark,Vector3(i*.048,.018,.035*abs(i)),Vector3(.019,.009,.14),Color("281817"))
		footprints.append(mark)
		if footprints.size()>12: footprints.pop_front().queue_free()
	motion=lerpf(motion,minf(.76,step/maxf(.001,dt)*.2),1.-exp(-dt*13.))
	pursuit=lerpf(pursuit,1. if state==HUNT else 0.,1.-exp(-dt*9.))
	breathing=fposmod(breathing+dt*(1.8+2.4*pursuit),TAU)
	var swing:=sin(gait)*motion
	var source=game.session.get_player(mask_id)
	var delayed:Dictionary={}
	if state in [WATCH,LURE]: delayed=delayed_pose(source,dt)
	else: memory.clear()
	var stance:Vector3=delayed.get("stance",Vector3(1,0,0))
	var hunting:=state==HUNT or state==FLEE
	if previous_pose==HUNT and state==FLEE: recoil_time=.42
	previous_pose=state
	recoil_time=maxf(0.,recoil_time-dt)
	var lash:=sin(PI*recoil_time/.42)
	var peek:=smoothstep(.24,.85,sin(breathing*.79)) if state==LURE and not injured else 0.
	var head:=pose.get_node("Face") as Node3D
	var turn:float=delayed.get("turn",0.) if not injured and stance.z> -1. else 0.
	# One silent double beckon per lure. No extra audio or network events.
	lure_clock=lure_clock+dt if state==LURE else 0.
	var call:=smoothstep(.18,.58,lure_clock)*(1.-smoothstep(1.72,2.14,lure_clock))
	if injured or stance.z< -1.: call=0.
	var pull:=.5-.5*cos(TAU*clampf((lure_clock-.58)/.57,0.,2.))
	var glance:=clampf(turn+.66*peek,-.87,.87)*(1.-call)
	head.rotation.y=lerpf(head.rotation.y,glance-.32*lash,1.-exp(-12.*dt))
	if injured and not hunting:
		stance=Vector3(.83,.58,-1.13)
		swing*=.25
	reveal=maxf(0.,reveal-dt)
	for eye in eyes: eye.visible=hunting or reveal>0.
	for i in spines.size():
		var bone:=spines[i]
		var amount:=smoothstep(.035*i,.5+.035*i,pursuit)
		bone.visible=amount>.025
		bone.scale.y=.01+amount*(1.+.13*sin(breathing*3.+i))
		if i<5: bone.position.z=.12+.17*amount
	var blend:=1.0-exp(-dt*15.0)
	pose.scale.y=lerpf(pose.scale.y,1.0 if hunting else stance.x,blend)
	pose.get_node("Face").rotation.x=lerpf(pose.get_node("Face").rotation.x,lerpf(stance.y,1.13,pursuit),blend)
	pose.get_node("Face").rotation.z=-.13*pursuit+.024*sin(breathing)
	pose.rotation.x=lerpf(pose.rotation.x,lerpf(.14,-1.24,pursuit) if hunting else stance.z,blend)
	var low:=not hunting and stance.z< -1.0
	var height:=.31 if low else .034*absf(swing)+.005*sin(breathing)
	pose.position.y=lerpf(pose.position.y,height+.875*(1.-cos(pose.rotation.x))*pursuit-.31*pursuit,blend)
	var twitch:=pow(maxf(0.,sin(breathing)),24.) if state==WATCH else 0.
	head.rotation.z+=.48*twitch+.19*sin(breathing*2.)*float(injured)
	pose.rotation.z=.051*swing+.19*lash+.13*float(injured)*sin(breathing)
	pose.rotation.y=.42*lash+.135*peek
	pose.position.z=-.19*lash+.44*pursuit
	for s in [-1,1]:
		var thigh:=pose.get_node("Leg%d"%s) as Node3D
		var knee:=maxf(0.,s*cos(gait))*motion*(.92+.42*pursuit) if not low else 0.
		knee=lerpf(knee,1.59+.33*s*cos(gait),pursuit)
		thigh.rotation.x=s*swing*(1.-.43*pursuit)+.52*knee+1.24*pursuit
		thigh.get_node("Knee").rotation.x=-knee
		var arm:=pose.get_node("Arm%d"%s) as Node3D
		arm.scale.y=1.+.36*pursuit
		var rest:float=-1. if injured and s==1 and not hunting else .05-s*swing
		if injured and not hunting and s<0: rest=1.57+.48*sin(breathing*1.8)
		if not delayed.is_empty() and not injured:
			rest=lerpf(rest,delayed.left if s<0 else delayed.right,.78)
		if s>0: rest=lerpf(rest,1.39+.81*pull,call)
		arm.rotation.x=lerpf(arm.rotation.x,lerpf(rest,1.24-.73*s*swing,pursuit),blend)
		arm.rotation.z=s*(.04+.21*pursuit+.015*sin(breathing))-.42*lash
		arm.rotation.y=s*.18*pursuit+.53*lash
		if s>0:
			arm.rotation.y-=call*(.41-.36*pull)
			arm.rotation.x=lerpf(arm.rotation.x,1.87,lash)
