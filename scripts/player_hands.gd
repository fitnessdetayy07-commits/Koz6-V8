extends Node3D
const Art=preload("res://scripts/models.gd")
const Detail=preload("res://scripts/hand_detail.gd")
var finger_angles:=PackedFloat32Array([.8,.7,.6,.5,1.,1.,1.,1.])
var wrist_load:=0.
var carried:=0.
var bow:MeshInstance3D
var release_time:=0.0
var time := 0.0
var gait := 0.0
var walking := 0.0
var running := 0.0
var sway := Vector2.ZERO
var turn_lag := Vector2.ZERO
var old_look := Vector2.ZERO
var old_fall := 0.0
var landing := 0.0
var settle := 0.0
var actor: CharacterBody3D
var swing_duration := .42
var swing := 0.0
var tools:={}
var active_tool:="axe"
const ANTICIPATION := .18
const PULLBACK := -.21
const CONTACT := .40
var stop_start := 0.0
var stop_length := 0.0
const Kit=preload("res://scripts/salvage.gd")
var digits:Array[Node3D]=[]
var cords:Array[MeshInstance3D]=[]
var needle:Node3D
var arrow:Node3D
var tag:Node3D
var inspection:=0.
var exchange:=0.
var contact_played:=false
var recoil:=0.
var prior_swing:=0.
var combo:=0
var chain_left:=0.
var guard:=0.
var last_hp:=-1.
var surface_wear:={}
var wear_key:=""
var inertia:=Vector2.ZERO
var inertia_speed:=Vector2.ZERO
var food_tick:=-1
var bite:=0.
var ration:MeshInstance3D
var drink:=false
var grip_blend:=0.
var air:=0.
var sleeves:Array[Node3D]=[]

func inspect():
	if release_time<=0. and swing<=0. and bite<=0. and reach_left<=0. and actor.equipped:
		inspection=1.85

func make_rig():
	tools.axe.mesh=Kit.geometry("Breaker")
	tag=Kit.piece(tools.axe,"Lanyard",Vector3(.032,.215,.025),true)
	for side in [-1,1]:
		var hand:Node3D=$LeftHand if side<0 else $RightHand
		var suffix:="L" if side<0 else "R"
		var glove:=Kit.piece(hand,"Sleeve"+suffix,Vector3.ZERO,true)
		glove.name="Glove"+suffix
		sleeves.append(Kit.piece(self,"Arm"+suffix,Vector3.ZERO,true))
		for i in 4:
			var phalanx:=Kit.piece(hand,"Digit",Vector3((i-1.5)*.026,.013,-.159),true)
			phalanx.scale.z=[.86,1.,1.06,.92][i]
			Kit.piece(phalanx,"Tip",Vector3(0,0,-.037),true)
			digits.append(phalanx)
	var dial:=Kit.piece($LeftHand,"Dial",Vector3(0,.074,-.029),true)
	dial.rotation.x=.47
	needle=Kit.piece(dial,"North",Vector3.ZERO,true)
	bow=Kit.piece(self,"Recurve",Vector3.ZERO,true)
	arrow=Kit.piece(bow,"Broadhead",Vector3.ZERO,true)
	for i in 2:
		var cord:=MeshInstance3D.new()
		var mesh:=CylinderMesh.new()
		mesh.height=1.
		mesh.radial_segments=7
		mesh.rings=0
		mesh.top_radius=.0024
		mesh.bottom_radius=.0024
		var wax:=StandardMaterial3D.new()
		wax.albedo_color=Color("dac799")
		mesh.material=wax
		cord.mesh=mesh
		cord.layers=1<<10
		cord.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bow.add_child(cord)
		cords.append(cord)
	bow.hide()
	ration=MeshInstance3D.new()
	ration.layers=1<<10
	ration.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	$LeftHand.add_child(ration)
	ration.hide()
	receiver=Motion.prop($LeftHand,true,true)
	satchel=Motion.prop($LeftHand,false,true)

func consume(data:Dictionary):
	if tools.has("sword"):
		var blade=Art.geometry("Sabre" if data.get("sabre",false) else "Sword")
		if tools.sword.mesh!=blade: tools.sword.mesh=blade
	var serial:int=data.get("food_serial",0)
	if serial>food_tick and food_tick>=0 and release_time<=0. and swing<=0:
		var food:String=data.get("last_food","")
		if food in ["berry","cooked","bottle","burnt"]:
			drink=food=="bottle"
			ration.mesh=Kit.geometry("Flask") if drink else Art.geometry({"burnt":"Burnt","cooked":"Roast","berry":"Berries"}[food])
			ration.scale=Vector3.ONE*(.46 if drink else (.16 if food=="berry" else .32))
			ration.position=Vector3(0,-.059 if drink else .021,-.181)
			inspection=0.
			reach_left=0.
			bite=1.23 if drink else .91
			ration.show()
	food_tick=serial

func animate_bow(delta:float):
	release_time=maxf(0.,release_time-delta)
	var t:=1.-release_time/.64
	var lift:=smoothstep(0.,.29,t)*(1.-smoothstep(.77,1.,t))
	var load_arrow:=1.-smoothstep(.0,.29,t)
	var pull:=smoothstep(.29,.675,t)*(1.-smoothstep(.675,.75,t))
	var kick:=smoothstep(.676,.74,t)*(1.-smoothstep(.74,.93,t))
	var wobble:=sin(maxf(t-.75,0.)*92.)*(1.-smoothstep(.75,.95,t))
	bow.position=Vector3(-.255+.135*lift,-.77+.687*lift+.025*kick,-.555-.197*pull)
	bow.rotation=Vector3(.115*kick+.026*wobble,.11*lift,.93-.64*lift)
	var nock:=Vector3(-.026,0,.14+.36*pull-.024*kick+.014*wobble)
	bow.scale=Vector3(1,1.-.088*pull,1.+.56*pull)
	for i in 2:
		var edge:=Vector3(0,-.69 if i==0 else .69,.14)
		var center:=nock/bow.scale
		var line:=edge-center
		cords[i].transform=Transform3D(Basis(Quaternion(Vector3.UP,line.normalized())).scaled_local(Vector3(1,line.length(),1)),(center+edge)*.5)
	arrow.visible=t<.782
	var feed:=Vector3(.34,-.19,.15)*load_arrow
	arrow.position=(nock+feed+Vector3.FORWARD*maxf(t-.675,0.)*13.)/bow.scale
	arrow.scale=Vector3.ONE/bow.scale
	arrow.rotation.y=-.19+.61*load_arrow
	arrow.rotation.x=.13
	var left:Node3D=$LeftHand
	var right:Node3D=$RightHand
	left.rotation=left.rotation.lerp(Vector3(.43,-.42,.16),lift)
	left.position=left.position.lerp(bow.position-left.basis*Vector3(.018,.0,-.158),lift)
	var fingers:Vector3=bow.transform*(Vector3(-.026,0,.14+.36*smoothstep(.29,.675,t))+feed/bow.scale)
	right.rotation=right.rotation.lerp(Vector3(.7,.99,.62),lift)
	right.position=right.position.lerp(fingers-right.basis*Vector3(-.036,.008,-.194)+Vector3(.065*kick,0,.023*kick),lift)
	grip_blend=lift
	if release_time<=0:
		bow.hide()
		$ToolHolder.visible=actor.equipped and (not actor.rod or not actor.rod.visible)

func articulate(dt:float,reach:float,brace:float,look:Vector2):
	# The back of each sleeve follows the elbow even at full extension.
	for i in 2:
		var hand:Node3D=$LeftHand if i==0 else $RightHand
		var sleeve:=sleeves[i]
		var elbow:=Vector3(-.425 if i==0 else .425,-.528,.052)
		var forearm:=elbow-hand.position
		var length:=forearm.length()
		var axis:=forearm.normalized()
		var side:=hand.basis.y.cross(axis).normalized()
		if side.length_squared()<.5: side=Vector3.UP.cross(axis).normalized()
		sleeve.transform=Transform3D(Basis(side,axis.cross(side),axis).scaled_local(Vector3(1,1,maxf(1.,length/.34))),hand.position)
	needle.rotation.y=-actor.rotation.y
	for i in digits.size():
		var n:=i%4
		var curl:=.44+.155*(3-n)+.068*sin(time*2.27+n*.44)
		if i<4:
			curl=lerpf(curl,.08,reach)
			curl=lerpf(curl,1.06,maxf(grip_blend,brace*.62))
			if bite>0.: curl=(1.12 if drink else .92)-.055*absf(n-1.5)
			if receiver.visible or satchel.visible: curl=1.04-.06*n
		else:
			curl=1.18 if actor.equipped else curl
			curl=lerpf(curl,.49,grip_blend)
		if i<4 and reach_left>0.:
			var grasp:=smoothstep(.37+.026*n,.63+.02*n,1.-reach_left/.42)
			curl=lerpf(curl,1.09-.04*n,grasp)
		elif i>=4 and grip_blend<.01 and (actor.equipped or (hammer and hammer.visible)):
			curl=1.01+.048*n+.105*wrist_load+.018*sin(time*2.5+n)
		finger_angles[i]=lerpf(finger_angles[i],curl,1.-exp(-dt*(28.-n*2.)))
		curl=finger_angles[i]
		var finger:=digits[i]
		finger.rotation.x=-curl
		finger.rotation.y=(1.5-n)*(.036+reach*.11)
		finger.get_child(0).rotation.x=-.16-.82*curl
	# Spring in tool space. Substeps keep it stable during frame drops.
	var force:=Vector2(.08*sin(time*2.1)+.18*walking*sin(gait),.12*walking*cos(gait))
	for i in 3:
		inertia_speed+=((force-inertia)*116.-inertia_speed*9.)*(dt/3.)
		inertia=(inertia+inertia_speed*(dt/3.)).limit_length(.88)
	tag.rotation=Vector3(inertia.x+look.y*.26,0,.28+inertia.y)

func swing_arc(t: float) -> float:
	if t < ANTICIPATION: return PULLBACK*smoothstep(0.0,ANTICIPATION,t)
	if t < CONTACT:
		var cut := (t-ANTICIPATION)/(CONTACT-ANTICIPATION)
		return lerpf(PULLBACK,1.0,cut*cut)
	if t < .51: return lerpf(1.0,1.09,smoothstep(CONTACT,.51,t))
	if t < .79: return lerpf(1.09,-.055,smoothstep(.51,.79,t))
	return lerpf(-.055,0.0,smoothstep(.79,1.0,t))

func swing_phase() -> float:
	var elapsed := swing_duration-swing
	if stop_length<=0.0 or elapsed<stop_start: return elapsed/swing_duration
	var resume := stop_start+stop_length
	var held := stop_start/swing_duration
	if elapsed<=resume: return held
	return lerpf(held,1.0,(elapsed-resume)/(swing_duration-resume))

func show_tool(k:String):
	if swing>0 or k==active_tool or not tools.has(k): return
	exchange=.31
	tools[active_tool].hide()
	tools[k].show()
	active_tool=k

func _ready():
	if not is_multiplayer_authority():
		set_process(false)
		hide()
		return
	var bounce:=OmniLight3D.new()
	bounce.position=Vector3(-.2,.32,-.38)
	bounce.omni_range=1.16
	bounce.light_color=Color("ffefda")
	bounce.light_energy=.32
	bounce.light_cull_mask=1<<10
	add_child(bounce)
	actor=get_parent().get_parent().get_parent().get_parent()
	old_look=Vector2(actor.rotation.y,actor.get_node("Head").rotation.x)
	$ToolHolder.position=Vector3(.265,-.21,-.562)
	for key in ["axe","pick","sword"]:
		var piece:=Art.part($ToolHolder,key.capitalize())
		piece.layers=1<<10
		piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		piece.visible=key=="axe"

		tools[key]=piece
	make_rig()
	Detail.gloves(self)

var reach_left:=0.

func reach_out():
	if release_time<=0 and swing<=0 and reach_left<=0 and bite<=0:
		inspection=0.
		reach_left=.42

func draw_bow():
	if release_time<=0:
		reach_left=0.
		inspection=0.
		bite=0.
		release_time=.64
		bow.show()
		$ToolHolder.hide()

func update_wear(data:Dictionary):
	var state:Dictionary=data.get("tools",{}).get(active_tool,{})
	var ratio:=clampf(float(state.get("durability",1))/maxf(1.,state.get("max_durability",1)),0.,1.)
	var key:=active_tool+str(roundi(20.*ratio))
	if wear_key==key: return
	wear_key=key
	var tool:MeshInstance3D=tools[active_tool]
	for i in tool.mesh.get_surface_count():
		var src:=tool.mesh.surface_get_material(i) as StandardMaterial3D
		if not src: continue
		var slot:=[active_tool,i]
		if not surface_wear.has(slot):
			surface_wear[slot]=src.duplicate()
			Detail.finish(surface_wear[slot],src.resource_name)
		var fresh:StandardMaterial3D=surface_wear[slot]
		if not fresh.has_meta("base_tone"):
			fresh.set_meta("base_tone",fresh.albedo_color)
			fresh.set_meta("base_rough",fresh.roughness)
			tool.set_surface_override_material(i,surface_wear[slot])
		var mat:StandardMaterial3D=surface_wear[slot]
		mat.roughness=lerpf(.97,fresh.get_meta("base_rough"),ratio)
		var tone:Color=fresh.get_meta("base_tone")
		mat.albedo_color=tone*Color("936448").lerp(Color.WHITE,ratio)

var hammer:Node3D
var hammer_time:=-1.

func _ensure_hammer():
	if not hammer:
		hammer=Node3D.new()
		$ToolHolder.add_child(hammer)
		Detail.hammer(hammer,tools.axe.mesh)

func start_hammer():
	_ensure_hammer()
	hammer_time=0.

func _hammer_pose(holder:Node3D,delta:float):
	var placing:bool=actor.builder.mode!="" and not actor.is_downed
	if hammer_time>=0.: hammer_time+=delta
	if hammer_time>=.84 or swing>0 or release_time>0 or inspection>0 or bite>0 or actor.is_downed or not actor.movement_enabled or actor.rig.assist>.01 or actor.rig.radio>.01:
		hammer_time=-1.
	if not placing and hammer_time<0.:
		if hammer and hammer.visible:
			hammer.hide()
			tools[active_tool].show()
			holder.visible=actor.equipped and release_time<=0. and actor.float_point==Vector3.ZERO
		return
	_ensure_hammer()
	tools[active_tool].hide()
	hammer.show()
	holder.show()
	if hammer_time<0.:
		holder.position=Vector3(.289,-.255+.009*sin(time*2.),-.515)
		holder.rotation=Vector3(-.47,.66,-.21)
		return
	var stroke:=mini(2,int(hammer_time/.28))
	var t:=fmod(hammer_time,.28)
	var wind:=sin(PI*clampf(t/.115,0.,1.))
	var hit:=pow(smoothstep(.065,.197,t),1.7)-smoothstep(.207,.28,t)
	var kick:=sin(PI*clampf((t-.196)/.061,0.,1.))
	var offset:float=[-.022,.016,0.][stroke]
	holder.position=Vector3(.25-(.16+offset)*hit,-.18+.05*hit+.044*wind+.018*kick,-.48-.23*hit+.049*wind)
	holder.rotation=Vector3(.16-1.74*hit+.34*wind+.19*kick,.18+offset*hit,-.22+.25*hit)

func _process(delta):
	time+=delta
	var stats:Dictionary=actor.game.stats.get(actor.multiplayer.get_unique_id(),{})
	update_wear(stats)
	var health:float=stats.get("hp",100.)
	guard=.27 if stats.get("block_time",0.)>0. else maxf(0.,guard-delta)
	if last_hp>health and health>0. and active_tool=="sword": guard=.38
	last_hp=health
	chain_left=maxf(0.,chain_left-delta)
	if swing>0. and prior_swing<=0.:
		recoil=0.
		guard=0.
		combo=(combo+1)%3 if chain_left>0. and active_tool=="sword" else 0
		chain_left=.96 if active_tool=="sword" else 0.
	swing=maxf(0,swing-delta)
	prior_swing=swing
	var cut_time:=swing_phase()
	var arc:=swing_arc(cut_time)
	if swing<=0.0: stop_length=0.0
	# Damped local motion does not move the camera or the interaction ray.
	var dt:=minf(delta,.05)
	var speed:=Vector2(actor.velocity.x,actor.velocity.z).length()
	var blend:=1.0-exp(-11.0*dt)
	var on_foot:=actor.is_on_floor()
	walking=lerpf(walking,clampf(speed/4.5,0.,1.) if on_foot else 0.,blend)
	running=lerpf(running,smoothstep(4.6,7.4,speed) if on_foot else 0.,blend)
	gait=fposmod(gait+dt*speed*lerpf(2.67,2.12,running),TAU)
	var look:=Vector2(actor.rotation.y,actor.get_node("Head").rotation.x)
	var turn:=Vector2(angle_difference(old_look.x,look.x),look.y-old_look.y)
	old_look=look
	turn_lag=(turn_lag+turn*.52).limit_length(.1)*exp(-8.*dt)
	sway=sway.lerp(turn_lag,1.0-exp(-19.*dt))
	if on_foot and old_fall < -2.0: settle=-minf(1.4,absf(old_fall)*.15)
	old_fall=actor.velocity.y
	settle+=(-220.*landing-21.*settle)*dt
	landing+=settle*dt
	var breath:=sin(time*1.63)+.25*sin(time*3.31)
	carried=lerpf(carried,actor.pack_load,1.-exp(-4.5*dt))
	var weight:float={"axe":1.0,"pick":1.27,"hammer":1.12,"bow":.58,"sword":.81}.get(active_tool,.68)
	weight*=1.+carried*.17
	wrist_load=lerpf(wrist_load,clampf(absf(arc)+running*.37,0.,1.),1.-exp(-dt*16.))
	var stride:=walking*sin(gait)
	var lift:=walking*sin(2.*gait-.56)
	var rest:=1.-clampf(absf(arc),0.,1.)
	var carry:=running*rest
	position=Vector3(.002*cos(time*1.63)+stride*.016+sway.x*.35,.004*breath+lift*(.009+.009*carry)+landing-.031-.031*carry-sway.y*.29,-.038-.013*lift)
	rotation=Vector3(.025*lift+landing+.11*carry-sway.y,-.095*carry+.024*stride+sway.x,.029*stride-.08*carry)
	if swing>0 or release_time>0:
		inspection=0.
		reach_left=0.
		bite=0.
	inspection=maxf(0.,inspection-delta)
	exchange=maxf(0.,exchange-delta)
	reach_left=maxf(0.,reach_left-delta)
	bite=maxf(0.,bite-delta)
	air=lerpf(air,clampf(actor.velocity.y*.15,-1.,1.) if not on_foot else 0.,blend)
	var swap:=sin(PI*exchange/.31)
	var phase:=1.-reach_left/.42
	var reach:=smoothstep(0.,.46,phase)*(1.-smoothstep(.55,1.,phase))
	var eat:=1.-bite/(1.23 if drink else .91)
	var mouth:=smoothstep(0.,.42,eat)*(1.-smoothstep(.66,1.,eat))
	var scan:=1.-inspection/1.85
	var study:=smoothstep(.0,.22,scan)*(1.-smoothstep(.78,1.,scan))
	var flip:=smoothstep(.26,.59,scan)*(1.-smoothstep(.71,1.,scan))
	var brace:=smoothstep(.08,.92,arc)
	if stop_length>0. and not contact_played and swing_duration-swing>=stop_start:
		contact_played=true
		recoil=.155
		inertia_speed+=Vector2(6.,-9.)
	if stop_length<=0.: contact_played=false
	recoil=maxf(0.,recoil-delta)
	var jolt:=sin((.155-recoil)*55.)*recoil
	var push:=maxf(0.,-arc)
	var action:=maxf(study,maxf(reach,mouth))
	var run:=carry*(1.-action)
	var swing_side:=.25 if active_tool=="sword" else (.025 if active_tool=="pick" else .126)
	var holder:Node3D=$ToolHolder
	holder.position=Vector3(.302-.225*arc-swing_side*brace+.23*push,-.223+.09*arc+.44*push+.2*jolt,-.586-.18*arc+.41*push)
	holder.rotation=Vector3(-.29-arc*1.28+push*.97+jolt,.91+.24*arc,-.14+arc*.72-.17*push)
	if active_tool=="axe" or active_tool=="pick":
		var follow:=smoothstep(.99,1.09,arc)
		holder.position=holder.position.lerp(Vector3(.208-.114*follow,-.082-.09*follow,-.693),brace)
		holder.rotation=holder.rotation.lerp(Vector3(-.924-.37*follow+jolt,.437+.11*follow,.23+.215*follow),brace)
	if active_tool=="axe" and contact_played:
		var embed:=smoothstep(.36,.42,cut_time)*(1.-smoothstep(.53,.7,cut_time))
		var pry:=smoothstep(.49,.68,cut_time)*(1.-smoothstep(.68,.92,cut_time))
		holder.position+=Vector3(.039*pry,.055*pry,.14*pry-.057*embed)
		holder.rotation.z+=.23*embed-.28*pry
	if active_tool=="sword":
		var slash:=sin(PI*cut_time)
		var sweep:float=[1.,-1.,0.][combo]
		holder.position.x+=sweep*slash*(.32-.67*smoothstep(.21,.59,cut_time))
		holder.rotation.z+=sweep*arc*.82
		holder.rotation.x+=arc*.54
		if combo==2:
			holder.position.y+=slash*(.24-.44*smoothstep(.22,.58,cut_time))
			holder.rotation.x-=.53*arc
		if swing<=0. and release_time<=0. and inspection<=0. and actor.equipped:
			var block:=smoothstep(0.,.26,guard)*(1.-smoothstep(.3,.38,guard))
			holder.position=holder.position.lerp(Vector3(.09,-.14,-.41),block)
			holder.rotation=holder.rotation.lerp(Vector3(-.51,.17,1.18),block)
	if active_tool!="sword" and stats.get("block_time",0.)>0.:
		holder.position=holder.position.lerp(Vector3(.09,-.14,-.41),.86)
		holder.rotation=holder.rotation.lerp(Vector3(-.51,.17,1.18),.86)
	if active_tool=="pick":
		holder.rotation.z-=.22*arc
	holder.position+=Vector3(.032*stride,-.102+.038*stride,.093*stride)*run
	holder.rotation+=Vector3(-.35-.18*stride,.17,-.69+.15*stride)*run
	holder.position+=Vector3(.05,-.105,.03)*maxf(reach,mouth)+Vector3(.03,-.188,.084)*swap
	holder.rotation.x+=.28*air-.66*swap
	holder.position=holder.position.lerp(Vector3(.095+.105*flip,-.192,-.46),study)
	holder.rotation=holder.rotation.lerp(Vector3(-.04+.09*flip,1.47-2.91*flip,.39-.46*flip),study)
	# Local secondary motion only. The view, ray and hit clock remain unchanged.
	var freedom:float=(1.-action)*(1.-swap)*rest
	if actor.equipped and release_time<=0.:
		holder.position.y-=freedom*carried*(.019+.009*absf(stride))
		holder.rotation.x-=freedom*carried*.057
		holder.position+=Vector3(.007*sin(gait-.45)*walking,.004*breath-.007*walking*absf(stride),.005*cos(gait)*walking)*weight*freedom
		holder.rotation+=Vector3(-.015*breath+.026*lift,.037*stride,-.029*stride)*weight*freedom
		if swing>0. and active_tool!="sword":
			var draw:=sin(PI*clampf(cut_time/CONTACT,0.,1.))
			var recovery:=sin(PI*smoothstep(.48,.98,cut_time))
			holder.position+=Vector3(.032*draw,-.04*recovery,.021*draw)*weight
			holder.rotation.z+=weight*(.15*recovery-.106*draw)
			if contact_played:
				holder.rotation.x+=.27*jolt*weight
	holder.rotation.z+=.37*swap
	_hammer_pose(holder,delta)
	var right:Node3D=$RightHand
	right.rotation=Vector3(.29-arc*.09+.38*push,-.08+.59*brace,.04+.38*arc-.42*run+.18*stride*run)
	right.rotation+=Vector3(.37,.39,-.45*flip)*study
	right.rotation.z+=.22*swap+.04*wrist_load
	if hammer and hammer.visible:
		right.rotation.x+=.31*(holder.rotation.x+.47)
	var grip:=Vector3(0,.018,.006)
	var palm:=Vector3(-.012,.001,-.147)
	right.position=holder.transform*grip-right.basis*palm
	var left:Node3D=$LeftHand
	left.position=Vector3(-.275+.055*run-.071*brace,-.262-.012*lift-.056*brace,-.452+.098*stride+.053*brace)
	left.position+=Vector3(-.03,.036*stride,-.038)*run+Vector3(.191,.177,-.29)*reach
	left.rotation=Vector3(.39+.21*stride+.2*air,-.32-.29*run,.19+.39*brace-.22*stride)
	left.rotation+=Vector3(-.42,.08,-.59)*reach
	if reach_left>0.:
		var retract:=sin(PI*smoothstep(.48,1.,phase))
		left.position+=Vector3(.034,.029,.044)*retract
		left.rotation.z+=.26*retract
	if swing>0. and active_tool in ["axe","pick"]:
		var support:=smoothstep(.04,.28,cut_time)*(1.-smoothstep(.61,.95,cut_time))
		left.rotation=left.rotation.lerp(Vector3(.43,-.47,-.47),support)
		left.position=left.position.lerp(holder.transform*Vector3(0,.135,0)-left.basis*Vector3(.018,.0,-.16),support)
	left.position=left.position.lerp(Vector3(-.147,-.115,-.352),study)
	left.rotation=left.rotation.lerp(Vector3(.84,-.52,.11),study)
	ration.visible=bite>0.
	if bite>0.:
		left.position=left.position.lerp(Vector3(-.161,-.159,-.21) if drink else Vector3(-.115,-.138,-.17),mouth)
		left.rotation=left.rotation.lerp(Vector3(.39,-.28,-.29) if drink else Vector3(.68,-.42,-.23),mouth)
		if drink:
			var tilt:=Basis.from_euler(Vector3(.23+1.21*mouth,.47*mouth,-.11))
			ration.basis=left.basis.inverse()*tilt.scaled_local(Vector3.ONE*.46)
			ration.position=Vector3(.043,.037,-.171)-ration.basis.y*.139
		else:
			ration.rotation=Vector3(.22,0,0)
	grip_blend=0.
	field_pose(holder,left,right,action,delta)
	if release_time>0: animate_bow(delta)
	articulate(dt,reach,brace,look)

const Motion=preload("res://scripts/body_motion.gd")
var receiver:Node3D
var satchel:Node3D
var stowed:=false
var breathing:=0.

func clear_props():
	satchel.hide()
	receiver.hide()
	ration.hide()
	bite=0.
	actor.rig.bag=false
	if stowed:
		$ToolHolder.visible=actor.equipped and release_time<=0. and actor.float_point==Vector3.ZERO
		stowed=false

func field_pose(holder:Node3D,left:Node3D,right:Node3D,action:float,dt:float):
	var rig=actor.rig
	var free:bool=actor.builder.mode=="" and hammer_time<0. and swing<=0. and release_time<=0. and reach_left<=0. and inspection<=0. and bite<=0. and not actor.is_downed
	var aid:float=rig.assist if free else 0.
	var call:float=rig.radio if free else 0.
	receiver.visible=call>.001
	satchel.visible=free and actor.game.ui.crafting.visible and aid<=0.
	var heat:float=rig.warm if free else 0.
	var hide_tool:bool=aid>.01 or satchel.visible or heat>.15
	if actor.builder.mode=="" and hammer_time<0. and (hide_tool or stowed):
		holder.visible=not hide_tool and actor.equipped and release_time<=0. and actor.float_point==Vector3.ZERO
		stowed=hide_tool
	var rest:float=rig.resting*(1.-action) if free else 0.
	breathing=lerpf(breathing,rig.pant,1.-exp(-dt*6.))
	position.y+=rest*(.015*breathing*sin(time*4.4)+.0028*rig.shiver)
	rotation.z+=rest*(.009*rig.shiver+.038*rig.injury*sin(gait)*walking)
	# Always apply carry offsets to the tool and the gripping hand together.
	var downward:=smoothstep(.96,1.48,-actor.get_node("Head").rotation.x)*rest
	left.position.x-=downward*.084
	var shift:Vector3=Vector3((.127+.102*rig.crouch)*downward,-.072*rig.impact-.07*call,-.015*rig.impact)
	holder.position+=shift
	right.position+=shift
	if not free: return
	left.position=left.position.lerp(Vector3(-.071,-.284,-.302),rig.injury*rest)
	left.rotation.z+=.68*rig.injury*rest
	if heat>.0:
		left.position=left.position.lerp(Vector3(-.052,-.184,-.288),heat)
		right.position=right.position.lerp(Vector3(.052,-.182+.013*sin(time*14.),-.31),heat)
		left.rotation.z+=1.14*heat
		right.rotation.z-=1.16*heat
	if rig.support>.01 and aid==0. and call<=0. and not satchel.visible:
		var point:Vector3=to_local(rig.stair_anchor)
		left.position=left.position.lerp((point+Vector3(0,0,.15)).limit_length(.77),rig.support)
	if receiver.visible:
		left.position=Vector3(-.334,-.565,-.24).lerp(Vector3(-.109,-.13,-.229),smoothstep(0.,1.,call))
		left.rotation=Vector3(.12,-.34,-.29)
		receiver.position=Vector3(.036,.02,-.159)
		receiver.basis=left.basis.inverse()*Basis.from_euler(Vector3(.24,.35,.08))
	if satchel.visible:
		left.position=Vector3(-.127,-.245,-.348)
		satchel.position=Vector3(.087,.004,-.134)
		satchel.basis=left.basis.inverse()*Basis.from_euler(Vector3(-.21,.21,0))
		right.position=Vector3(.095,-.192+.028*sin(time*6.),-.32)
	if aid>0.:
		var grasp:Vector3=to_local(rig.wrist)
		for side in [-1,1]:
			var hand:=left if side<0 else right
			var target:=grasp.limit_length(.72)+Vector3(.055*side,.012,.154)
			target.z=minf(-.20,target.z)
			hand.position=hand.position.lerp(target.limit_length(.74),aid)
			hand.rotation=hand.rotation.lerp(Vector3(-.09,side*.24,-side*.57),aid)
		grip_blend=aid
