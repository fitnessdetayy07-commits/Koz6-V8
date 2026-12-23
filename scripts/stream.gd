extends Node3D
const Flora=preload("res://scripts/forest_detail.gd")
const Batch=preload("res://scripts/extension.gd")
const Art=preload("res://scripts/models.gd")
const S=preload("res://scripts/shapes.gd")
const Harvest=preload("res://scripts/harvest.gd")
const Sites=preload("res://scripts/sites.gd")
var loaded:={}
var tasks:={}
var missing:={}
var wanted:={}
var objects:={}
var sites
var frame:=0.
var stream_idle:=false
var template:Array
var proxy:Mesh
var fern:Mesh
var pine_mesh:Mesh
@onready var f=get_parent()
@onready var sky=f.get_node("Sky")

func _ready():
	sites=Sites.new()
	sites.name="Sites"
	add_child(sites)
	var plane:=PlaneMesh.new()
	plane.size=Vector2(50,50)
	plane.subdivide_width=24
	plane.subdivide_depth=24
	template=plane.get_mesh_arrays()
	proxy=Art.geometry("Crown").duplicate()
	proxy.surface_set_material(0,sky.leaf_surface(1))
	pine_mesh=f.Pine.distant.duplicate()
	pine_mesh.surface_set_material(2,sky.leaf_surface(2))
	fern=Flora.fern()
	sites.meshes.FernPlant=fern

func shutdown():
	for b in tasks.values(): WorkerThreadPool.wait_for_task_completion(b.task)
	tasks.clear()

func _exit_tree(): shutdown()

func cell(p:Vector3)->Vector2i:
	return Vector2i(floori(p.x/50.),floori(p.z/50.))

func valid(c:Vector2i)->bool:
	var edge:=int(preload("res://scripts/game_manager.gd").MAP_SIZE/100.)
	return c.x>=-edge and c.x<edge and c.y>=-edge and c.y<edge and not (c.x>=-2 and c.x<2 and c.y>=-2 and c.y<2)

func ensure(p:Vector3):
	var c:=cell(p)
	if not valid(c) or loaded.has(c): return
	var b=tasks.get(c)
	if b:
		WorkerThreadPool.wait_for_task_completion(b.task)
		tasks.erase(c)
	else:
		b=Batch.new()
		b.bake(f.valley,c)
	install(c,b,true)

func follow(points:Array,dt:float):
	if sites.active_zones.has("helipad"):
		var sock:Node3D=sites.active_zones.helipad.get_node_or_null("Windsock")
		if sock:
			var flow:Vector2=sky.get_wind_vec()
			var ease:=1.-exp(-dt*4.)
			sock.rotation.y=lerp_angle(sock.rotation.y,-flow.angle(),ease)
			sock.rotation.z=lerpf(sock.rotation.z,-.95+.91*smoothstep(.2,1.85,flow.length()),ease)
	frame-=dt
	var refresh:=frame<=0.
	if refresh:
		frame=.24
		wanted.clear()
		for p in points:
			ensure(p)
			var home:=cell(p)
			for y in range(-4,5):
				for x in range(-4,5):
					var c:=home+Vector2i(x,y)
					if not valid(c): continue
					var delta:=Vector2(c*50+Vector2i(25,25))-Vector2(p.x,p.z)
					var d:float=(delta.abs()-Vector2.ONE*25.).max(Vector2.ZERO).length()
					if d< [95,119,145][f.lod_quality]: wanted[c]=minf(d,wanted.get(c,INF))
		for c in loaded.keys():
			if not wanted.has(c): unload(c)
		sites.distance_update(points)
		stream_idle=false
	if stream_idle and tasks.is_empty(): return
	# Prefer the closest ready tile. Avoid a second rebuild in the same frame.
	var ready_cell
	var nearest:=INF
	for c in tasks.keys():
		var b=tasks[c]
		if not WorkerThreadPool.is_task_completed(b.task): continue
		if wanted.has(c):
			if wanted[c]<nearest:
				ready_cell=c
				nearest=wanted[c]
			continue
		WorkerThreadPool.wait_for_task_completion(b.task)
		tasks.erase(c)
	# Refresh close colliders before spending the frame on a distant tile.
	if nearest>=35.:
		for c in wanted:
			if wanted[c]<35. and loaded.has(c) and not loaded[c].near:
				populate(c,loaded[c],true)
				return
	if ready_cell!=null:
		var batch=tasks[ready_cell]
		WorkerThreadPool.wait_for_task_completion(batch.task)
		tasks.erase(ready_cell)
		install(ready_cell,batch,nearest<35)
	# A completed installation already consumed this frame's rebuild allowance.
	if ready_cell!=null and tasks.size()>=3: return
	var best:=INF
	var candidate
	for c in wanted:
		if loaded.has(c):
			var t=loaded[c]
			if ready_cell==null and ((not t.near and wanted[c]<35) or (t.near and wanted[c]>50)):
				populate(c,t,not t.near)
				return
		elif not tasks.has(c) and wanted[c]<best:
			candidate=c
			best=wanted[c]
	stream_idle=candidate==null and tasks.is_empty() and ready_cell==null
	if candidate!=null and tasks.size()<3:
		var batch:=Batch.new()
		tasks[candidate]=batch
		batch.task=WorkerThreadPool.add_task(batch.bake.bind(f.valley,candidate),false,"Forest tile")

func install(c:Vector2i,b,nearby:bool):
	var tile:=Node3D.new()
	tile.name="Tile_%d_%d"%[c.x,c.y]
	add_child(tile)
	var body:=StaticBody3D.new()
	body.name="Ground"
	body.position=Vector3(c.x*50+25,0,c.y*50+25)
	tile.add_child(body)
	var h:=HeightMapShape3D.new()
	h.map_width=26
	h.map_depth=26
	h.map_data=b.maps
	var col:=CollisionShape3D.new()
	col.shape=h
	col.scale=Vector3(2,1,2)
	body.add_child(col)
	var a:=template.duplicate()
	var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
	var tangents:PackedFloat32Array=a[Mesh.ARRAY_TANGENT]
	for i in v.size():
		var k:=v.size()-1-i
		var x:=k%26
		var z:=k/26
		v[i].y=b.maps[k]
		var n:=Vector3(b.maps[k-int(x>0)]-b.maps[k+int(x<25)],4.,b.maps[k-26*int(z>0)]-b.maps[k+26*int(z<25)]).normalized()
		normals[i]=n
		var tx:=Vector3(n.y,-n.x,0).normalized()
		tangents[i*4]=tx.x
		tangents[i*4+1]=tx.y
	a[Mesh.ARRAY_VERTEX]=v
	a[Mesh.ARRAY_NORMAL]=normals
	a[Mesh.ARRAY_TANGENT]=tangents
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	# The height shape and ArrayMesh now own the terrain samples.
	b.maps=PackedFloat32Array()
	var turf:=MeshInstance3D.new()
	turf.mesh=mesh
	turf.material_override=sky.ground_splat
	body.add_child(turf)
	var t:={"root":tile,"keys_list":[],"holder":null,"batch":b,"near":nearby}
	loaded[c]=t
	populate(c,t,nearby)

func wipe(t):
	for key in t.keys_list:
		f.nodes.erase(key)
		f.obstacles.erase(key)
		objects.erase(key)
	t.keys_list.clear()
	if t.holder:
		t.root.remove_child(t.holder)
		t.holder.queue_free()

func unload(c):
	var t=loaded[c]
	wipe(t)
	remove_child(t.root)
	t.root.queue_free()
	loaded.erase(c)

func cut(key:String):
	missing[key]=true
	if objects.has(key):
		for pair in objects[key]:
			pair[0].set_instance_transform(pair[1],Transform3D(Basis.IDENTITY,Vector3.DOWN*400))
		objects.erase(key)

func multi(parent,mesh,parts:Array,reach:float,mat=null):
	if parts.is_empty(): return
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_colors=true
	mm.mesh=mesh
	mm.instance_count=parts.size()
	for i in parts.size():
		var a=parts[i]
		mm.set_instance_transform(i,a[0])
		mm.set_instance_color(i,a[1])
		if a.size()>2:
			if not objects.has(a[2]): objects[a[2]]=[]
			objects[a[2]].append([mm,i])
	var group:=MultiMeshInstance3D.new()
	group.multimesh=mm
	group.visibility_range_end=reach
	if mat: group.material_override=mat
	group.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(group)

func populate(c:Vector2i,t:Dictionary,nearby:bool):
	wipe(t)
	t.near=nearby
	var parent:=Node3D.new()
	t.holder=parent
	t.root.add_child(parent)
	var trunks:=[]
	var tufts:=[]
	var pines:=[]
	var rocks:=[]
	var logs:=[]
	for a in t.batch.samples:
		var key:="T_%d_%d_%d"%[c.x+20,c.y+20,a[0]]
		if c.x< -20 or c.y< -20: key="T_outer_%d_%d_%d"%[c.x+40,c.y+40,a[0]]
		if missing.has(key) or f.valley.in_pool(a[1],1.): continue
		t.keys_list.append(key)
		var p:Vector3=a[1]
		var k:int=a[2]
		var size:float=a[3]
		var yaw:float=a[4]
		var rot:=Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,a[5])
		var upright:=Basis(Vector3.UP,yaw)
		var form:Vector3=f.Bark.profile(a[0])
		var body:StaticBody3D
		if nearby:
			body=StaticBody3D.new()
			body.name=key
			body.position=p
			body.collision_layer=16 if k==0 else 8
			parent.add_child(body)
			f.nodes[key]=body
			f.obstacles[key]=p*Vector3(1,0,1)
			body.set_meta("kind","rock" if k==0 else ("log" if k==1 else "pine"))
			Harvest.mark(body,yaw)
		if k==0:
			if nearby: f.Outcrop.add_to(body,yaw,f.Outcrop.ORES[a[0]%4],f.lod_quality)
			else: rocks.append([Transform3D(upright,p),Color.WHITE,key])
		elif k==1:
			if nearby:
				body.basis=f.valley.slope(p)*Basis(Vector3.UP,yaw)
				Art.part(body,"Log")
				S.collider(body,Vector3.UP*.33,Vector3(2.68,.66,.6))
			else: logs.append([Transform3D(f.valley.slope(p)*upright,p),Color.WHITE,key])
		elif k<6:
			if nearby:
				f.Pine.add_to(body,yaw,size,f.lod_quality)
				for part in ["ScotsPine","DistantPine"]:
					body.get_node(part).scale*=form
					body.get_node(part).set_surface_override_material(2,sky.leaf_surface(2))
			else: pines.append([Transform3D(upright.scaled_local(form*size),p),Color.WHITE,key])
		else:
			var base:=p-Vector3.UP*.09
			if nearby:
				var trunk=Art.part(body,"Trunk")
				trunk.basis=rot.scaled_local(Vector3(1,size,1))
				trunk.position.y=-.09
				S.collider(body,rot*Vector3.UP*2.*size,Vector3(.57,4*size,.57))
			else: trunks.append([Transform3D(rot.scaled_local(Vector3(1,size,1)),base),Color.WHITE,key])
			var tint:=Color("446b52").lerp(Color("839554"),float(k-6)/10.).srgb_to_linear()
			for j in 3:
				var w:float=(2.1-.39*j)*form.x*size*(.8 if k>12 else 1.)
				var y:float=(3.7+j*1.43*form.y)*size
				tufts.append([Transform3D(rot.rotated(Vector3.UP,j*2.).scaled_local(Vector3(w,3.65*size,w)),base+rot*Vector3.UP*y),tint,key])
	multi(parent,proxy,tufts,175)
	multi(parent,Art.geometry("Trunk"),trunks,175)
	multi(parent,pine_mesh,pines,175)
	multi(parent,f.Outcrop.proxy,rocks,165)
	multi(parent,Art.geometry("Log"),logs,145)
	if not nearby: return
	# Decoration stream is independent from resource slots.
	var skirt:=[[],[],[]]
	var trim:=RandomNumberGenerator.new()
	trim.seed=f.valley.seed_id ^ (c.x*311+c.y*911)
	for j in 54:
		var z:=c.y*50.+trim.randf()*50.
		var x:float=f.valley.route(z)+(1. if j%2 else -1.)*trim.randf_range(.97,1.77)
		if floori(x/50.)!=c.x: continue
		var pos:Vector3=f.valley.seat(Vector3(x,0,z))
		if f.valley.in_pool(pos,.45): continue
		var scale:Vector3=[Vector3(.3,.21,.28),Vector3.ONE,Vector3.ONE*.46][j%3]*trim.randf_range(.6,1.25)
		var tr:=Transform3D(f.valley.slope(pos)*Basis(Vector3.UP,trim.randf()*TAU).scaled_local(scale),pos+Vector3.UP*.012)
		skirt[j%3].append([tr,Color("775337").srgb_to_linear() if j%3==1 else Color.WHITE])
	multi(parent,Art.geometry("Stone"),skirt[0],49)
	if not skirt[1].is_empty(): multi(parent,f.litter_mesh("cone"),skirt[1],46)
	multi(parent,preload("res://scripts/salvage.gd").geometry("Litter"),skirt[2],47)
	var straw:=[]
	var parts:=[[],[],[],[],[]]
	for i in t.batch.brush.size():
		var center:Vector3=t.batch.brush[i]
		if f.valley.in_pool(center,.6): continue
		var pose:Vector2=t.batch.placement[i]
		var typ:=0 if i%3 else (1 if i%9 else (2 if i%18 else (3 if i%36 else 4)))
		var scale:Vector3=[Vector3(.085,.42,.085),Vector3.ONE,Vector3(.27,.19,.24),Vector3.ONE,Vector3.ONE][typ]*pose.y
		var tr:=Transform3D(Basis(Vector3.UP,pose.x).scaled_local(scale),center)
		if typ==0:
			if i%2==0:
				var tuft:=Transform3D(Basis(Vector3.UP,pose.x).scaled_local(Vector3.ONE*pose.y),center)
				straw.append([tuft,Color.WHITE])
			tr.origin.y+=scale.y*.42
			for j in 5:
				var blade:=tr.rotated_local(Vector3.UP,j*2.4)
				blade.origin+=Vector3(.28+.028*j,0,0).rotated(Vector3.UP,j*2.4+pose.x)
				blade.origin.y=f.valley.height(blade.origin)+scale.y*.42
				parts[0].append([blade,Color("849157").srgb_to_linear()])
		parts[typ].append([tr,Color("829351").srgb_to_linear() if typ==0 else Color.WHITE])
	multi(parent,Flora.grasses(),parts[0],68,sky.leaf_surface(0))
	multi(parent,fern,parts[1],68,sky.leaf_surface(0))
	multi(parent,preload("res://scripts/salvage.gd").geometry("Reeds"),straw,38,sky.leaf_surface(0))
	multi(parent,Art.geometry("Stone"),parts[2],65)
	multi(parent,sites.meshes.Mushroom,parts[3],63)
	multi(parent,sites.meshes.Stump,parts[4],77)

# Sunucu, oyuncuların çevresindeki ortak 40 m hücrelerini simüle eder.
class Wildlife extends Node3D:
	const Animal=preload("res://scripts/models.gd").Animal
	const Shapes=preload("res://scripts/shapes.gd")
	const CELL:=40.
	const STEP:=.1
	var game
	var animals:={}
	var tracks:Array[Node3D]=[]
	var elapsed:=0.
	var refresh:=0.
	var today:=0
	var taken:={}
	var stock:={}

	func reset():
		for a in animals.values(): discard(a)
		for mark in tracks: mark.queue_free()
		tracks.clear()
		taken.clear()
		stock.clear()
		today=0
		refresh=0.

	func new_day():
		if today==game.day: return
		today=game.day
		taken.clear()
		stock.clear()

	func discard(a):
		animals.erase(str(a.name))
		remove_child(a)
		a.queue_free()

	func spawn(key:String,kind:String,pos:Vector3):
		var animal:=Animal.new()
		animal.name=key
		animal.setup(kind,pos,game.session.world_seed ^ key.hash())
		add_child(animal)
		animals[key]=animal
		return animal

	func populate():
		var wanted:={}
		var players:Array=game.players.get_children()
		for p in players:
			var home:=Vector2i(floori(p.position.x/CELL),floori(p.position.z/CELL))
			for x in range(home.x-2,home.x+3):
				for z in range(home.y-2,home.y+3):
					var key:="A_%d_%d"%[x+50,z+50]
					if taken.has(key) or wanted.has(key): continue
					var r:=RandomNumberGenerator.new()
					r.seed=game.session.world_seed ^ key.hash()
					var at:=Vector3(x*CELL+r.randf_range(7.,33.),0,z*CELL+r.randf_range(7.,33.))
					if maxf(absf(at.x),absf(at.z))>game.limit-2. or at.length()<14.: continue
					var offset:Vector3=at-p.position
					offset.y=0
					if offset.length_squared()>60.*60.: continue
					if animals.has(key): continue
					if players.any(func(peer):return Vector2(peer.position.x-at.x,peer.position.z-at.z).length_squared()<121.): continue
					var pick:=r.randf()
					var species:="hare" if pick<.33 else "deer" if pick<.60 else "bird" if pick<.78 else "boar" if pick<.94 else "bear"
					if at.length()<85. and species in ["boar","bear"]: species="deer"
					wanted[key]=[species,at]
		for a in animals.values():
			if not players.any(func(p):return a.position.distance_squared_to(p.position)<75.*75.): discard(a)
		for key in wanted:
			if animals.size()>=32: break
			var point:Vector3=wanted[key][1]
			var valley=game.forest.valley
			var pos:Vector3=valley.seat(point)
			if valley.reserve(pos,1.) or valley.normal_at(pos).y<.8: continue
			if not game.forest.clear_at(point,.81): continue
			spawn(key,wanted[key][0],pos)

	func clear_path(start:Vector3,end:Vector3)->bool:
		var q:=PhysicsRayQueryParameters3D.create(start,end,1|8|16|32|128|256|512)
		return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

	func hit(a,id:int,amount:int):
		if not animals.has(str(a.name)): return
		a.hp-=amount
		a.anger=7.
		var spec:Array=Animal.TYPES[a.species]
		if a.hp>0:
			game.tell(id,"%s · %d / %d"%[spec[0],a.hp,spec[1]])
			return
		taken[str(a.name)]=true
		var pos:Vector3=a.position
		discard(a)
		# Mevcut paket olayı, tek alım ve kayıt kurallarını kullanır.
		var loot:Array=[]
		for j in spec[5]: loot.append("raw")
		for j in spec[6]: loot.append("hide")
		if spec[6]>0: loot.append("bone")
		for j in loot.size():
			var at:=pos+Vector3.RIGHT.rotated(Vector3.UP,TAU*j/loot.size())*.88
			at=game.forest.valley.seat(at)
			game.next_item+=1
			game.record(["parcel",game.next_item,loot[j],at,{}])
		game.tell(id,"%s · [E] Avı topla"%spec[0])

	func startle(at:Vector3,radius:float):
		for animal in animals.values():
			if animal.species in ["bear","boar"]: continue
			if animal.position.distance_squared_to(at)<radius*radius:
				animal.anger=maxf(2.,animal.anger)

	func think(a,players:Array):
		var target
		var dist:=INF
		for p in players:
			if p.is_downed: continue
			var gap:float=p.position.distance_to(a.position)
			if gap<dist:
				target=p
				dist=gap
		a.timer-=STEP
		a.recovery=maxf(0.,a.recovery-STEP)
		a.anger=maxf(0.,a.anger-STEP)
		var aggressive:bool=a.species in ["boar","bear"]
		var bird:bool=a.species=="bird"
		var spec:Array=Animal.TYPES[a.species]
		var away:=Vector3.ZERO
		if target:
			away=a.position-target.position
			away.y=0.
			away=away.normalized()
			var radius:=4. if aggressive else 11.
			if target.is_crouching: radius*=.5
			elif target.is_sprinting: radius*=1.55
			if dist<radius and clear_path(a.position+Vector3.UP*.35,target.position+Vector3.UP):
				a.anger=3. if aggressive else 1.45
		if not aggressive:
			for wolf in game.enemies.get_children():
				if wolf.position.distance_squared_to(a.position)<81.:
					away=wolf.position.direction_to(a.position)
					a.anger=maxf(1.2,a.anger)
					break
		if aggressive and a.anger>0.:
			for fire in game.fires.get_children():
				if fire.heat()>0 and fire.position.distance_squared_to(a.position)<30.:
					away=fire.position.direction_to(a.position)
					away.y=0.
					aggressive=false
					a.warning=0.
					break
		if a.warning>0.:
			a.warning=maxf(0.,a.warning-STEP)
			if a.warning<.001:
				a.warning=0.
				a.recovery=1.7
				if dist<2.45 and clear_path(a.position+Vector3.UP*.6,target.position+Vector3.UP):
					var id:=int(str(target.name))
					var d:Dictionary=game.stats[id]
					if not d.practice and d.down<=0:
						d.hp=maxf(0.,d.hp-maxi(3,(25 if a.species=="bear" else 15)-game.armor(id)))
						game.tell(id,"%s saldırdı!"%spec[0])
			return
		var direction:=Vector3.FORWARD.rotated(Vector3.UP,a.yaw)
		if target and a.anger>0.:
			if aggressive and dist<1.95 and a.recovery<=0.:
				a.warning=.6
				a.speed=0.
				game.tell(int(str(target.name)),spec[0]+" saldıracak · Geri çekil!")
				return
			direction=-away if aggressive else away
			a.speed=0. if aggressive and dist<1.55 else spec[4]
			a.timer=0.
		elif a.timer<=0.:
			a.timer=a.rng.randf_range(1.3,3.6)
			a.speed=.85 if a.rng.randf()<.64 else 0.
			direction=Vector3.FORWARD.rotated(Vector3.UP,a.rng.randf_range(-PI,PI))
			if bird: a.speed=3. if a.speed>0. else 0.
		if a.home.distance_squared_to(a.position)>25.*25. and (a.anger<=0. or aggressive):
			direction=a.position.direction_to(a.home)
			a.speed=spec[4]*.65
		if a.avoid>0:
			direction=Vector3.FORWARD.rotated(Vector3.UP,a.yaw)
			a.avoid-=1
			a.speed=maxf(a.speed,1.4)
		direction.y=0.
		direction=direction.normalized()
		if a.speed>0.: a.yaw=atan2(-direction.x,-direction.z)
		elif not bird: return
		var at:Vector3=a.position+direction*a.speed*STEP
		var v=game.forest.valley
		at=v.seat(at)
		if bird:
			at.y+=move_toward(a.position.y-v.height(a.position),4. if a.speed>0. else 0.,.48)
		var up:=Vector3.UP*(.24 if bird or a.species=="hare" else .56)
		if maxf(absf(at.x),absf(at.z))>game.limit-1. or v.in_pool(at) or (not bird and absf(at.y-a.position.y)>.8) or not clear_path(a.position+up,at+up+direction*.36):
			a.yaw+=1.35
			a.timer=0.
			a.avoid=4
			a.speed=0.
			a.goal=a.position
			return
		a.goal=at

	func step(dt:float):
		if multiplayer.is_server():
			new_day()
			refresh-=dt
			if refresh<=0.:
				refresh=1.5
				populate()
			elapsed+=dt
			if elapsed>=STEP:
				elapsed=fmod(elapsed,STEP)
				var players:Array=game.players.get_children()
				for a in animals.values(): think(a,players)
				for id in game.stats:
					if id==1: continue
					var view:Vector3=game.session.get_player(id).position
					var packet:={}
					for key in animals:
						var a=animals[key]
						if a.position.distance_squared_to(view)<76.*76.:
							packet[key]=[a.species,a.goal,a.yaw,a.speed,a.hp,a.warning]
					receive.rpc_id(id,packet)
		var local=game.session.get_local_player()
		for a in animals.values():
			var old:Vector3=a.position
			if multiplayer.is_server():
				var rate:float=maxf(.85,a.speed)
				if a.species=="bird": rate=maxf(5.,rate)
				a.position=a.position.move_toward(a.goal,dt*rate)
			else:
				a.position=a.position.lerp(a.goal,1.-exp(-dt*18.))
			a.rotation.y=lerp_angle(a.rotation.y,a.yaw,1.-exp(-dt*11.))
			var near:bool=a.position.distance_squared_to(local.position)<47.*47.
			a.visible=near
			if not near: continue
			a.animate(dt)
			if a.species=="bird": continue
			a.track+=old.distance_to(a.position)
			if a.track>1.7:
				a.track=0.
				if game.forest.lod_quality>0: print_track(a)

	func print_track(a):
		if tracks.size()>=36: tracks.pop_front().queue_free()
		var mark:=Node3D.new()
		add_child(mark)
		tracks.append(mark)
		mark.position=game.forest.valley.seat(a.position)+Vector3.UP*.022
		mark.basis=game.forest.valley.slope(mark.position)*Basis(Vector3.UP,a.rotation.y)
		for side in [-1,1]:
			var hoof:=Shapes.rock(mark,Vector3(.093*side,0,.09*side),Vector3(.105,.018,.19),Color("402e20"))
			hoof.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var fade:=mark.create_tween()
		fade.tween_interval(12.)
		fade.tween_property(mark,"scale",Vector3.ONE*.01,1.)
		fade.tween_callback(func(): tracks.erase(mark); mark.queue_free())

	@rpc("authority","call_remote","unreliable_ordered",1)
	func receive(packet:Dictionary):
		if not game.running: return
		for key in animals.keys():
			if not packet.has(key): discard(animals[key])
		for key in packet:
			var row:Array=packet[key]
			var a=animals.get(key)
			if not a: a=spawn(key,row[0],row[1])
			a.goal=row[1]
			a.yaw=row[2]
			a.speed=row[3]
			a.hp=row[4]
			a.warning=row[5]
