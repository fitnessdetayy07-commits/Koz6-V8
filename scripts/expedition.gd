extends RefCounted

const S=preload("res://scripts/shapes.gd")
const STEEL:=Color("404948")
const RUBBER:=Color("21201e")
const PAINT:=Color("884522")

static func model(root,kind):
	match kind:
		"atv":
			S.box(root,Vector3(0,.41,0),Vector3(.78,.26,1.72),STEEL)
			S.box(root,Vector3(0,.63,-.51),Vector3(.85,.25,.68),PAINT)
			S.box(root,Vector3(0,.66,.1),Vector3(.42,.18,.66),RUBBER)
			S.box(root,Vector3(0,.73,.67),Vector3(.91,.37,.47),Color("514934"))
			S.box(root,Vector3(0,.93,.67),Vector3(.95,.055,.5),STEEL)
			S.cone(root,Vector3(0,.88,-.39),.047,.03,.39,STEEL).rotation.x=-.27
			S.box(root,Vector3(0,1.05,-.34),Vector3(.82,.046,.057),STEEL)
			for side in [-1,1]:
				S.box(root,Vector3(side*.35,1.05,-.34),Vector3(.2,.066,.08),RUBBER)
				S.cone(root,Vector3(side*.26,.65,-.865),.087,.087,.05,Color("ffd89e"),true).rotation.x=PI*.5
				S.box(root,Vector3(side*.37,.61,.917),Vector3(.14,.07,.039),Color("ad2715"))
				for z in [-.59,.59]:
					S.box(root,Vector3(side*.49,.68,z),Vector3(.32,.064,.68),PAINT)
					var tire=S.cone(root,Vector3(side*.51,.31,z),.31,.31,.29,RUBBER)
					tire.rotation.z=PI*.5
					tire.add_to_group("quad_tire")
					S.cone(tire,Vector3(0,-side*.15,0),.16,.16,.035,STEEL)
					for n in 12:
						var angle:=n*TAU/12.
						S.box(tire,Vector3(.309*sin(angle),0,.309*cos(angle)),Vector3(.078,.3,.033),Color("302e2a")).rotation.y=angle
		"snare":
			S.box(root,Vector3.UP*.045,Vector3(.81,.09,.63),STEEL)
			for side in [-1,1]:
				var jaw=S.box(root,Vector3(side*.32,.095,0),Vector3(.085,.06,.58),Color("925534"))
				jaw.name="Jaw%d"%side
				for n in 6: S.cone(jaw,Vector3(0,.082,.095*n-.24),.043,0,.136,STEEL)
			S.cone(root,Vector3.UP*.112,.16,.16,.052,PAINT)
		"shock":
			for side in [-1,1]:
				S.box(root,Vector3(side*.89,.66,0),Vector3(.11,1.32,.13),STEEL)
				S.box(root,Vector3(side*.89,1.25,0),Vector3(.135,.13,.15),Color("dfa82a"))
			for i in 4: S.box(root,Vector3(0,.23+i*.275,0),Vector3(1.78,.027,.028),STEEL)
			S.box(root,Vector3(0,.77,0),Vector3(.24,.19,.07),Color("e7af37"))
			S.cone(root,Vector3(0,.77,.05),.046,.046,.035,Color.CYAN,true).name="SignalLED"
		"sensor":
			S.cone(root,Vector3.UP*.86,.07,.04,1.72,STEEL)
			S.box(root,Vector3.UP*1.66,Vector3(.34,.27,.34),PAINT)
			S.cone(root,Vector3.UP*1.88,.13,.098,.19,Color.RED,true).name="Beacon"
			var lamp:=SpotLight3D.new()
			lamp.name="Beam"
			lamp.position=Vector3.UP*1.69
			lamp.spot_range=14.
			lamp.spot_angle=29.
			lamp.light_energy=8.
			lamp.visible=false
			root.add_child(lamp)

static func defend(g,unit,dt:float):
	var s:Dictionary=unit.state
	var kind:String=unit.structure_type
	var alarm:=kind=="sensor"
	var mechanical:=kind=="snare"
	var old:bool=s.get("alert",false)
	if alarm: s.alert=false
	var wait:=maxf(0.,float(unit.get_meta("delay",0.))-dt)
	unit.set_meta("delay",wait)
	if s.hp>0 and (s.get("armed",false) if mechanical else s.lit):
		var radius:=11. if alarm else 1.38 if not mechanical else .91
		var foes:Array=g.enemies.get_children()
		if alarm and is_instance_valid(g.echo) and g.echo.visible: foes.append(g.echo)
		for foe in foes:
			if foe.position.distance_to(unit.position)>radius: continue
			var local:Vector3=unit.to_local(foe.global_position)
			if not alarm and not mechanical and absf(local.z)>.9: continue
			var source:Vector3=unit.global_position+Vector3.UP*(1.69 if alarm else .45)
			var query:=PhysicsRayQueryParameters3D.create(source,foe.global_position+Vector3.UP*.65,1|8|16|256,[unit.get_rid()])
			if not unit.get_world_3d().direct_space_state.intersect_ray(query).is_empty(): continue
			if alarm:
				s.alert=true
				s.aim=[local.x,local.y+.7,local.z]
				if not old and wait<=0.:
					unit.set_meta("delay",6.)
					g.whistle.rpc(source)
					for id in g.stats:
						if g.session.get_player(id).position.distance_to(unit.position)<55.: g.tell(id,"Üs alarmı · Hareket algılandı")
				break
			if wait>0.: break
			unit.set_meta("delay",1.5)
			if mechanical: s.armed=false
			foe.slowed=4. if mechanical else 1.5
			foe.hp-=3 if mechanical else 2
			unit.damage_structure(4)
			if foe.hp<=0:
				g.drops(foe.position,"raw",2)
				g.enemies.remove_child(foe)
				foe.queue_free()
			break
	unit.refresh_module()

static func refresh(unit):
	var s:Dictionary=unit.state
	match unit.structure_type:
		"sensor":
			var beam=unit.get_node("Beam")
			beam.visible=s.hp>0 and s.lit and s.alert
			unit.get_node("Beacon").visible=beam.visible
			if beam.visible:
				var a:Array=s.aim
				beam.look_at(unit.to_global(Vector3(a[0],a[1],a[2])),Vector3.RIGHT if absf(a[0])+absf(a[2])<.01 else Vector3.UP)
		"snare":
			for side in [-1,1]:
				var jaw=unit.get_node("Jaw%d"%side)
				jaw.position.x=side*(.32 if s.armed else .12)
				jaw.rotation.z=0. if s.armed else side*.95
		"atv":
			if s.has("park") and not unit.get_meta("occupied",false):
				var a:Array=s.park
				unit.position=Vector3(a[0],a[1],a[2])
				unit.rotation.y=a[3]

static func open_ground(g,p,bike,at:Vector3,margin:float)->bool:
	var v=g.forest.valley
	if maxf(absf(at.x),absf(at.z))>g.limit-2. or v.in_pool(at,margin) or v.normal_at(at).y<.78: return false
	var q:=PhysicsShapeQueryParameters3D.new()
	var shape:=CylinderShape3D.new()
	shape.radius=margin
	shape.height=1.45
	q.shape=shape
	q.transform=Transform3D(Basis.IDENTITY,at+Vector3.UP*1.01)
	q.collision_mask=1|4|8|16|32|256|512
	q.exclude=[bike.get_rid(),p.get_rid()]
	return p.get_world_3d().direct_space_state.intersect_shape(q,1).is_empty()

static func attach(p,bike):
	if p.ride==bike: return
	if is_instance_valid(p.ride): p.ride.set_meta("occupied",false)
	p.ride=bike
	p.throttle=Vector2.ZERO
	p.motor=0.
	p.velocity=Vector3.ZERO
	p.is_sprinting=false
	p.nav_time=0.
	if bike:
		if p.is_multiplayer_authority() and p.game.detector.watching: p.game.detector.select(0)
		bike.set_meta("occupied",true)
		p.set_crouching(false)
		p.position=bike.position
		p.rotation.y=bike.rotation.y
		p.builder.choose("")
	p.use=false
	p.attack=false

static func leave(g,p,force:=false):
	var bike=p.ride
	if not is_instance_valid(bike): return
	for side in [Vector3.RIGHT,Vector3.LEFT,Vector3.BACK,Vector3.FORWARD]:
		var at:Vector3=g.forest.valley.seat(bike.position+bike.basis*side*1.55)
		if absf(at.y-bike.position.y)<.85 and open_ground(g,p,bike,at,.39):
			attach(p,null)
			p.position=at+Vector3.UP*.04
			return
	if force: attach(p,null)
	else: g.tell(int(str(p.name)),"İnmek için açık alana geç")

static func drive(g,p,dt:float):
	var bike=p.ride
	if not is_instance_valid(bike): return
	var id:=int(str(p.name))
	if not g.stats.has(id) or g.stats[id].down>0 or bike.state.hp<=0:
		leave(g,p,true)
		return
	p.input_age+=dt
	var axes:Vector2=p.throttle if p.input_age<.36 else Vector2.ZERO
	if absf(p.motor)>2. and int(p.get_meta("engine_noise",0))<Time.get_ticks_msec():
		p.set_meta("engine_noise",Time.get_ticks_msec()+750)
		preload("res://scripts/hunt_pack.gd").hear(g,bike.position,32.,2.)
	var target:float=-axes.y*(11. if axes.y<0 else 4.) if bike.state.tank>0 else 0.
	p.motor=move_toward(p.motor,target,dt*(9. if absf(target)>absf(p.motor) else 17.))
	bike.rotation.y-=axes.x*dt*1.94*clampf(p.motor*.55,-1.,1.)
	if absf(p.motor)>.001:
		var at:Vector3=g.forest.valley.seat(bike.position-bike.basis.z*p.motor*dt)
		if absf(at.y-bike.position.y)<.44 and open_ground(g,p,bike,at,.94):
			bike.position=at
			if not g.stats[id].get("unlimited",false):
				bike.state.tank=maxf(0.,bike.state.tank-absf(p.motor)*dt)
		else:
			if absf(p.motor)>7.:
				bike.damage_structure(12)
				g.tell(id,"Çarpışma · ATV %d can"%bike.state.hp)
			p.motor=0.
	p.position=bike.position
	p.rotation.y=bike.rotation.y
	bike.state.park=[bike.position.x,bike.position.y,bike.position.z,bike.rotation.y]

static func navigation(g,p)->String:
	var v=g.forest.valley
	var atlas:Array=g.stats[g.multiplayer.get_unique_id()].get("atlas",[])
	var best:=INF
	var label:="Tüm bölgeler keşfedildi"
	for key in v.zones:
		var title:String=v.title(key)
		if title in atlas: continue
		var vec:Vector3=p.to_local(v.zones[key])
		if vec.length()>=best: continue
		best=vec.length()
		var arrow:="Geri" if vec.z>absf(vec.x) else "İleri" if -vec.z>absf(vec.x) else "Sağ" if vec.x>0 else "Sol"
		label="%s · %s %d m"%[title,arrow,best]
	return "%d km/sa · Menzil %d m · %s · [E] İn"%[absf(p.motor)*3.6,p.ride.state.tank,label]
