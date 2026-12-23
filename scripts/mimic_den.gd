extends RefCounted
const Build=preload("res://scripts/build_system.gd")
const PARTS:=["base","panel","window","panel","door","roof"]
const SIDES:=[0,2,1,3,0,0]
var anchor:=Vector3.ZERO
var step:=0
var stock:={"wood":0,"stone":0}
var wait:=0.
var attempt:=0
var facing:=0
var status:="Gözlem"
var done:=false

func snapshot()->Dictionary:
	return {"v":1,"anchor":anchor,"step":step,"wood":stock.wood,"stone":stock.stone,
		"attempt":attempt,"facing":facing,"done":done}

func restore(g,data):
	if not data is Dictionary or data.get("v")!=1: return
	for k in ["step","wood","stone","attempt","facing"]:
		if not data.get(k) is int: return
	if not data.get("done") is bool or not data.get("anchor") is Vector3: return
	if not data.anchor.is_finite() or data.step<0 or data.step>PARTS.size(): return
	if maxf(absf(data.anchor.x),absf(data.anchor.z))>g.limit: return
	stock.wood=clampi(data.wood,0,32)
	stock.stone=clampi(data.stone,0,12)
	step=data.step
	anchor=data.anchor
	facing=posmod(data.facing,4)
	attempt=clampi(data.attempt,0,99999)
	done=data.done or step==PARTS.size() or (step>0 and not foundation(g))
	status="Tamamlandı" if done else "İnşa sürüyor"

func foundation(g)->bool:
	for obj in g.structures.get_children():
		if obj.structure_type=="base" and obj.position.distance_to(anchor)<.15 and obj.state.hp>0: return true
	return false

func advance(g,dt:float):
	if done or not g.running or not g.multiplayer.is_server() or g.test_room or g.day<5: return
	if g.ending==3 or g.phase<g.Visuals.DUSK or g.echo.visible: return
	wait-=dt
	if wait>0.: return
	wait=5.
	var source:=0
	for id in g.stats:
		var d:Dictionary=g.stats[id]
		if d.down>0 or d.get("explore",false) or g.day+g.phase-d.get("observed_since",g.day+g.phase)<2+id%2: continue
		if source==0 or g.echo.mind.priority(id)>g.echo.mind.priority(source): source=id
	if source==0: return
	if step>0 and not foundation(g):
		done=true
		status="Temel yıkıldı"
		return
	if step>0:
		for body in g.players.get_children():
			if Build.flat(body.position,anchor)<7.:
				status="Oyuncu yakında"
				return
	var part:String=PARTS[step]
	var cost:Array=Build.PARTS[part]
	if stock.wood<cost[1] or stock.stone<cost[2]:
		stock.wood=mini(32,stock.wood+2)
		stock.stone=mini(12,stock.stone+1)
		status="Malzeme biriktiriyor"
		return
	var center:=anchor
	if step==0:
		center=find_site(g,source)
		if not center.is_finite():
			status="Düz zemin arıyor"
			return
	var plan:=layout(g,center)
	if plan.error!="":
		status=plan.error
		if plan.occupied and step>0: done=true
		return
	if step==0: anchor=plan.pos
	stock.wood-=cost[1]
	stock.stone-=cost[2]
	g.record(["structure",part,plan.pos,plan.yaw])
	var yaw:=posmod(facing+SIDES[step],4)*PI*.5
	var worker:Vector3=g.forest.valley.seat(anchor+Vector3.BACK.rotated(Vector3.UP,yaw)*3.1)
	g.record(["fright","builder",worker,yaw,str(source)],false)
	step+=1
	done=step==PARTS.size()
	status="Tamamlandı" if done else Build.PARTS[part][0]+" kuruldu"

func find_site(g,id:int)->Vector3:
	var p:Vector3=g.session.get_player(id).position
	var best:=Vector3.INF
	var high:=-INF
	for i in 14:
		attempt+=1
		var angle:=fposmod(float(g.session.world_seed%360)*PI/180.+attempt*2.399963,TAU)
		var pos:=p+Vector3.BACK.rotated(Vector3.UP,angle)*(19.+posmod(attempt*7,25))
		pos.x=snappedf(pos.x,4.)
		pos.z=snappedf(pos.z,4.)
		if maxf(absf(pos.x),absf(pos.z))>=g.limit-5.: continue
		if g.forest.valley.reserve(pos,4.) or Build.flat(pos,Vector3.ZERO)<14.: continue
		var free:=true
		for group in [g.players,g.fires,g.tents,g.structures]:
			for obj in group.get_children():
				if Build.flat(obj.position,pos)<(14. if group==g.players else 9.):
					free=false
					break
			if not free: break
		if not free: continue
		pos=g.forest.valley.seat(pos)
		var rating:float=g.echo.mind.heat(id,pos)*3.-.018*Build.flat(pos,p)
		if rating<=high or layout(g,pos).error!="": continue
		high=rating
		best=pos
	if best.is_finite(): facing=posmod(roundi(atan2(p.x-best.x,p.z-best.z)/(PI*.5)),4)
	return best

func layout(g,center:Vector3)->Dictionary:
	var actor:=Node3D.new()
	var turn:=posmod(SIDES[step]+facing,4)
	actor.rotation.y=(turn+2)*PI*.5
	actor.position=center+actor.basis.z*3.1 if step==0 else center
	var plan:=Build.layout(g,actor,PARTS[step],turn,stock)
	actor.free()
	return plan

static func preview(parent:Node3D,i:int):
	var root:=Node3D.new()
	parent.add_child(root)
	var part:String=PARTS[i]
	root.rotation.y=SIDES[i]*PI*.5
	if part in Build.EDGES: root.position=root.basis.z*2.
	if part=="roof": root.position.y=Build.HEIGHT
	Build.module(root,part,0)
	var y:=root.position.y
	root.position.y-=.65
	root.create_tween().tween_property(root,"position:y",y,.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
