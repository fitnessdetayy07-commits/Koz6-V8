extends RefCounted

# Live voice is classified after server validation. Only short-lived scalar
# measurements and points enter the AI. No F1, F9 or microphone-test input.
const LABELS:=["Sessiz","Fısıltı","Konuşma","Bağırma"]
const RANGE:=[0.,6.,21.,42.]
const WALL:=.38
const BLOCKERS:=1|8|16|256|512
var traces:={}
var paths:={}
var time:=0.
var next_check:=0.
var cooldown:=0.
var last:=""
var serial:=0

static func classify(data:PackedByteArray)->int:
	if data.size()!=960: return 0
	var sum_sq:=0.
	for i in 480:
		var x:=data.decode_s16(i*2)/32768.
		sum_sq+=x*x
	var rms:=sqrt(sum_sq/480.)
	if rms<.001: return 0
	if rms<.016: return 1
	return 2 if rms<.125 else 3

static func through_wall(data:PackedByteArray)->PackedByteArray:
	var softer:=data.duplicate()
	for i in int(data.size()/2): softer.encode_s16(i*2,data.decode_s16(i*2)>>2)
	return softer

func reset():
	traces.clear()
	paths.clear()
	time=0.
	next_check=0.
	cooldown=0.
	last=""
	serial=0

func forget(id:int):
	traces.erase(id)
	for pair in paths.keys():
		if pair.x==id or pair.y==id: paths.erase(pair)

static func blocked(observer:Node3D,at:Vector3,from_point:=Vector3.INF)->bool:
	var omit:Array[RID]=[]
	if observer is CollisionObject3D: omit.append(observer.get_rid())
	if not from_point.is_finite(): from_point=observer.global_position
	var ray:=PhysicsRayQueryParameters3D.create(from_point+Vector3.UP*1.2,at+Vector3.UP*1.2,BLOCKERS,omit)
	ray.hit_from_inside=true
	return not observer.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func covered(g,a:int,b:int)->bool:
	var pair:=Vector2i(mini(a,b),maxi(a,b))
	var from=g.session.get_player(a)
	var to=g.session.get_player(b)
	var old:Dictionary=paths.get(pair,{})
	if old.is_empty() or time>=old.until:
		old={"blocked":blocked(from,to.global_position),"until":time+.12}
		paths[pair]=old
	return old.blocked

func note(id:int,pos:Vector3,band:int):
	if band<=0 or band>=RANGE.size(): return
	serial+=1
	var h:Dictionary=traces.get(id,{"pressure":0.,"stamp":-20.,"band":0,"peak":0,"hold":0.})
	if time-h.get("spoken",-20.)>3.:
		h.pressure=0.
		h.peak=0
	if band>=h.band or time>=h.hold:
		h.band=band
		h.hold=time+.16
	if band>1:
		h.spoken=time
		h.spot=pos
	h.peak=maxi(band,h.peak)
	h.pressure=minf(4.,h.pressure+[0.,0.,.04,.125][band])
	h.at=pos
	h.stamp=time
	h.serial=serial
	traces[id]=h

func pulse(id:int)->Dictionary:
	var h:Dictionary=traces.get(id,{})
	if h.is_empty() or time-h.stamp>.42: return {}
	return h

static func reach(band:int,wall:bool,rain:float=0.,blind:bool=false)->float:
	return RANGE[band]*(WALL if wall else 1.)*(1.-.27*rain)*(1.19 if blind else 1.)

# A sound gives a direction to investigate, never a sighting or a live target.
func heard(unit,id:int,rain:float,blind:bool)->float:
	var h:=pulse(id)
	if h.is_empty(): return 0.
	var d:float=unit.global_position.distance_to(h.at)
	if d>reach(h.band,false,rain,blind): return 0.
	return maxf(0.,reach(h.band,blocked(unit,h.at),rain,blind)-d)

func eligible(g,id:int)->bool:
	if not g.stats.has(id): return false
	var d:Dictionary=g.stats[id]
	return d.down<=0 and not d.get("explore",false) and g.day+g.phase-d.get("observed_since",g.day+g.phase)>=2+id%2

func choose_face(g,target:int)->int:
	var fallback:=-1
	for id in g.stats:
		if id==target or not eligible(g,id): continue
		if g.voice.can_imitate(id): return id
		fallback=id
	if fallback<0 and g.stats.size()==1 and eligible(g,target): return target
	return fallback

static func flank(at:Vector3,source:Vector3,side:float)->Vector3:
	var heading:=at.direction_to(source)
	heading.y=0.
	if heading.is_zero_approx(): heading=Vector3.FORWARD
	return at+heading.normalized().rotated(Vector3.UP,side*1.35)*3.4

func spring(g,id:int,source:Vector3)->bool:
	if g.echo.visible or g.echo.demo or g.companion(id) or g.stats[id].warm or g.stats[id].sheltered: return false
	var face:=choose_face(g,id)
	if face<0: return false
	var p=g.session.get_player(id)
	var away:Vector3=p.basis.z
	if face!=id:
		var other=g.session.get_player(face)
		if other.position.distance_to(source)>1.: away=other.position.direction_to(source)
	away.y=0.
	for turn in [.7,-.7,1.3,-1.3,0.,2.]:
		var at:Vector3=g.forest.valley.seat(source+away.normalized().rotated(Vector3.UP,turn)*12.)
		if maxf(absf(at.x),absf(at.z))>g.limit-3. or not g.unguarded(at) or not g.forest.clear_at(at,.9): continue
		if source.distance_to(at)>RANGE[traces[id].peak]*(WALL if blocked(p,at,source) else 1.): continue
		var e=g.echo
		e.victim=id
		e.disguise(face)
		e.injured=face!=id
		e.position=at
		e.last=at
		e.rotation.y=atan2(at.x-source.x,at.z-source.z)
		e.active(true)
		e.begin_watch(source)
		e.listen_to(id,{"at":source,"band":traces[id].peak,"serial":traces[id].serial})
		return true
	return false

func tick(g,dt:float):
	time+=dt
	if time<next_check: return
	next_check=time+.15
	var best:=-1
	var score:=0.
	for id in traces.keys():
		var h:Dictionary=traces[id]
		var age:float=time-h.stamp
		if age>9. or not g.stats.has(id) or g.stats[id].down>0 or g.stats[id].get("explore",false):
			traces.erase(id)
			continue
		if g.phase<g.Visuals.DUSK or g.stats[id].practice or g.mimic_lab.running:
			h.pressure=0.
			continue
		if h.pressure<1. or time-h.spoken<.85 or time-h.spoken>6.: continue
		var rank:float=h.pressure+(.0 if g.companion(id) else .8)
		if rank>score:
			best=id
			score=rank
	if best<0 or time<cooldown or g.quiet_left>0. or g.echo.visible or g.echo.demo: return
	var h:Dictionary=traces[best]
	var p=g.session.get_player(best)
	if p.position.distance_to(h.spot)>24.: return
	var kind:=""
	if h.pressure>=1.8 and last!="voice_trap" and spring(g,best,h.spot):
		kind="voice_trap"
	elif last!="knock" and g.try_fright("knock",best,g.director_rng):
		kind="knock"
	else:
		kind="answer_steps" if last!="answer_steps" else "silence"
		var at:Vector3=g.forest.valley.seat(h.spot+p.basis.z*6.)
		if maxf(absf(at.x),absf(at.z))>g.limit-1.: return
		g.record(["fright",kind,at,p.rotation.y,str(h.peak)],false)
	h.pressure=0.
	last=kind
	cooldown=time+38.
	g.last_fright=kind
	g.recent.append(kind)
	if g.recent.size()>2: g.recent.pop_front()
	g.quiet_left=22.
