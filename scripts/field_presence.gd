extends RefCounted
# Local presentation only. Never add targets, save events or change network state.
const S=preload("res://scripts/shapes.gd")
var dice:=RandomNumberGenerator.new()
var session_id:=-1
var wait:=0.
var last:=-1
var still:=0.
var walk:=0.
var step_in:=0.
var steps:=0
var side:=1.
var figure:Node3D
var life:=0.
var gaze:=0.
var retreat:=Vector3.ZERO
var watched:=false

func clear():
	if is_instance_valid(figure): figure.queue_free()
	figure=null
	steps=0
	walk=0.
	still=0.
	life=0.
	watched=false

func update(p,d:Dictionary,sky,sound,night:bool,dt:float):
	var g=p.game
	var key:=hash(Vector3i(g.forest.current_seed,g.day,p.get_instance_id() & 0x7fffffff))
	if session_id!=key:
		clear()
		session_id=key
		dice.seed=g.forest.current_seed ^ (g.day*7919) ^ p.get_multiplayer_authority()
		wait=dice.randf_range(12.,24.)
		last=-1
	if not night or not g.running or d.get("down",0)>0 or d.get("explore",false) or d.get("practice",false) or sky.cover>.36 or g.echo.visible or g.stillness>0. or g.quiet_left>0. or is_instance_valid(g.forest.figure) or not p.movement_enabled:
		clear()
		wait=maxf(wait,9.)
		return
	var cam:Camera3D=p.camera
	var speed:=Vector2(p.velocity.x,p.velocity.z).length()
	var front:Vector3=-cam.global_basis.z.slide(Vector3.UP).normalized()
	if front.length_squared()<.5: front=-p.global_basis.z
	var right:=front.cross(Vector3.UP)
	if is_instance_valid(figure):
		life-=dt
		var offset:=figure.global_position+Vector3.UP*1.44-cam.global_position
		var facing:float=-cam.global_basis.z.dot(offset.normalized())
		if facing>.983: gaze+=dt
		if gaze>.27 or life<1.:
			if not watched:
				sound.cue("snap",figure.global_position,-10.,.79)
				watched=true
			life=minf(life,.95)
			var at:=figure.global_position+retreat*dt*1.72
			at.y=g.forest.valley.height(at)
			figure.global_position=at
			for m in figure.get_children(): m.transparency=1.-smoothstep(.06,.88,life)
		if life<=0. or offset.length_squared()<81. or facing<.12: clear()
		return
	if steps>0:
		step_in-=dt
		if step_in<=0.:
			var at:Vector3=p.global_position-front*(3.2+steps*.83)+right*side*(1.15+.27*(steps%2))
			sound.cue("step",at,-10.,dice.randf_range(.71,.86))
			step_in=dice.randf_range(.46,.63)
			steps-=1
		return
	wait-=dt
	if speed>.65: walk=minf(10.,walk+dt)
	still=still+dt if speed<.21 else 0.
	if still>3.: walk=0.
	if wait>0.: return
	for peer in g.players.get_children():
		if peer!=p and peer.global_position.distance_squared_to(p.global_position)<81.:
			wait=8.
			return
	side=-1. if dice.randi()%2 else 1.
	var event:=0 if walk>2.3 and still>.27 and last!=0 else dice.randi_range(1,2)
	if last==event: event=0 if walk>2. else (1 if last==2 else 2)
	if event==1 and not spawn(p,g.forest,front,right):
		event=2
	if event==0:
		steps=dice.randi_range(2,4)
		step_in=.16
	elif event==2:
		var pos:Vector3=p.global_position+right*side*dice.randf_range(6.,12.)-front*4.
		sound.cue("snap" if dice.randf()<.52 else "murmur",pos,-12.,dice.randf_range(.78,1.16))
	else:
		sound.cue("murmur",figure.global_position,-10.,.96)
	wait=dice.randf_range(31.,62.)
	last=event
	walk=0.

func spawn(p,forest,front:Vector3,right:Vector3)->bool:
	var cam:Camera3D=p.camera
	var space:=cam.get_world_3d().direct_space_state
	for i in 6:
		var aim:=front.rotated(Vector3.UP,side*dice.randf_range(.24,.56))
		var at:Vector3=forest.valley.seat(p.global_position+aim*dice.randf_range(16.,28.))
		if forest.valley.in_pool(at,.75): continue
		var head:=at+Vector3.UP*1.65
		if not cam.is_position_in_frustum(head): continue
		var ray:=PhysicsRayQueryParameters3D.create(cam.global_position,head,0xffffffff,[p.get_rid()])
		if not space.intersect_ray(ray).is_empty(): continue
		figure=Node3D.new()
		figure.name="DistantDrifter"
		forest.get_node("Terrain").add_child(figure)
		figure.global_position=at
		figure.look_at(Vector3(p.global_position.x,at.y,p.global_position.z))
		var cloth:=Color("181c1c")
		S.cone(figure,Vector3(0,1.13,0),.255,.175,.87,cloth)
		S.rock(figure,Vector3(.035,1.69,-.074),Vector3(.306,.406,.333),Color("111516"))
		S.rock(figure,Vector3(0,1.49,0),Vector3(.55,.32,.32),cloth)
		for s in [-1.,1.]:
			S.cone(figure,Vector3(.123*s,.4,.064*s),.063,.095,.88,cloth).rotation.x=s*.13
			S.cone(figure,Vector3(.239*s,1.15,-.05),.044,.083,.79,cloth).rotation.z=s*.094
		for m in figure.get_children(): m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		life=dice.randf_range(3.,5.)
		retreat=right*side
		watched=false
		gaze=0.
		return true
	return false
