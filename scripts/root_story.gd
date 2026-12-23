extends RefCounted
const S=preload("res://scripts/shapes.gd")
const TRAITS:={
	"frost":["Kış kanı","Soğuk kaybı −%35…60 · Açlık +%10"],
	"lung":["Derin soluk","Koşu maliyeti −%20…40 · Susuzluk +%10"],
	"shell":["Kabuk","Isırık hasarı −2…4 · Koşu maliyeti +%10"]
}
const ENDINGS:=[
	"Rotor sesi yükseldi. Pilot kemerleri saydı. Bu kez koltukların altından beşinci bir nabız gelmedi.",
	"Vericiyi söktünüz. Şafakta köklerin arasından ilk kez gerçek bir kuş sesi geldi.",
	"Filtre son kaydı ayırdı. Hasan’ın kendi sesiydi. “Oğlum yanımda. Artık kimseyi madene yollamayın.”"]
const STATIONS:=[Vector3(-3,0,4),Vector3(3,0,4),Vector3(0,0,1)]
const PARTS:=["Sol damar","Sağ damar","Ana kalp"]
var hp:=36
var pulse:=0.
var stage_drawn:=-1
var body:StaticBody3D

func count(g)->int:
	var n:=0
	for zone in g.encounters.FACES:
		if g.encounters.health.get(zone,8)==0: n+=1
	return n

func sandbox(g)->bool:
	if not g.test_room: return false
	if g.multiplayer.is_server(): return g.free_test
	return g.stats.get(g.multiplayer.get_unique_id(),{}).get("unlimited",false)

func restore(save:Dictionary):
	hp=clampi(int(save.get("root_hp",36)),0,36)
	pulse=0.

func unlocked(g)->bool:
	return sandbox(g) or count(g)>0

func ready(g)->bool:
	return sandbox(g) or (count(g)>=3 and "R842" in g.gone)

func stage()->int:
	return clampi(floori((36-hp)/12.),0,2)

func at(g)->Vector3:
	return g.forest.valley.seat(g.forest.valley.zones.facility+STATIONS[stage()])

func chapter(g)->String:
	if hp==0: return "KÖK sustu. Kayıtları tamamlayıp pistte karar verin."
	if g.ending: return "Pistte karar verildi. KÖK vadide kaldı."
	if ready(g): return "Tesiste "+PARTS[stage()]+" · Kırmızı halkadan çık!"
	if count(g)<3: return "Üç yuvayı yok et · %d/3 · İlk yuvada mutasyon açılır."%count(g)
	return "Tesisteki R842 sandığını aç. Taklitçi kimin için çalışıyor?"

func select_trait(g,id:int,key:String):
	var d:Dictionary=g.stats[id]
	if key!="none" and not TRAITS.has(key): return
	if not unlocked(g) or d.get("strain","none")==key: return
	if d.get("strain_wait",0.)>0. and not sandbox(g):
		g.tell(id,"Uyum için %d sn bekle."%ceili(d.strain_wait))
		return
	d.strain=key
	d.strain_wait=30.
	g.tell(id,"Mutasyon baskılandı." if key=="none" else "Etkin mutasyon · "+TRAITS[key][0])

static func train(d:Dictionary,key:String,amount:float):
	if d.get("strain","none")==key and not d.get("explore",false):
		var field:="adapt_"+key
		d[field]=minf(100.,d.get(field,0.)+amount)

func strike(g,id:int,key:String):
	if hp<=0 or g.ending or key!="core/"+str(stage()) or not ready(g): return
	var d:Dictionary=g.stats[id]
	if d.hit_wait>0 or d.stamina<10 or d.get("explore",false): return
	var p=g.session.get_player(id)
	var point:=at(g)
	var offset:Vector3=point-p.position
	if offset.length()>3.45: return
	offset.y=0
	if offset.length()>.7 and offset.normalized().dot(-p.basis.z)<.5: return
	var ray:=PhysicsRayQueryParameters3D.create(p.global_position+Vector3.UP*1.35,point+Vector3.UP,1|8|16|32|256,[p.get_rid()])
	if not p.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(): return
	var old:=stage()
	if pulse>0. and hp<=30-old*12: return
	var power:=3 if g.preferred(id,"sabre") and d.stamina>=14 else 2
	d.stamina-=14 if power==3 else 10
	d.hit_wait=.62
	hp=maxi((30 if hp>30-old*12 else 24)-old*12,hp-power)
	if hp==0 or old!=stage():
		pulse=0.
		var line:String=["Hasan’ın sesi kesildi. Sağ damar uyandı.","Taklitçi yalnızca bir elçi. Ortadaki kalbi kırın.","KÖK sustu. Pistteki karar artık size ait."][old]
		for peer in g.stats:
			if hp==0: g.Growth.award(g.stats[peer],120)
			g.tell(peer,"◇ "+line)
	elif hp==30-old*12: pulse=3.4-.45*old

func step(g,dt:float):
	if pulse<=0: return
	if hp<=0 or g.ending:
		pulse=0.
		return
	pulse=maxf(0.,pulse-dt)
	if pulse>0.: return
	for peer in g.stats:
		var d:Dictionary=g.stats[peer]
		if d.practice or d.down>0 or d.hp<=0 or d.get("explore",false): continue
		var p=g.session.get_player(peer)
		if p.position.distance_to(at(g))>4.: continue
		var ray:=PhysicsRayQueryParameters3D.create(at(g)+Vector3.UP,p.global_position+Vector3.UP,1|8|16|32|256,[p.get_rid()])
		if not p.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(): continue
		d.hp=maxf(0.,d.hp-12.-stage()*3.)
		g.tell(peer,"KÖK darbesi · Halkadan uzaklaş!")

func clear():
	if is_instance_valid(body): body.queue_free()
	body=null
	stage_drawn=-1

func refresh(g,p):
	if hp<=0 or g.ending or not ready(g) or p.position.distance_squared_to(at(g))>50.*50.:
		clear()
		return
	if stage_drawn!=stage() or not is_instance_valid(body):
		clear()
		stage_drawn=stage()
		body=StaticBody3D.new()
		body.collision_layer=128
		body.collision_mask=0
		body.set_meta("encounter","core/"+str(stage()))
		body.position=at(g)
		g.forest.add_child(body)
		S.collider(body,Vector3.UP,Vector3(1.5,2.,1.5))
		for j in 12:
			var a:=j*TAU/12.
			var vein:=S.cone(body,Vector3(sin(a)*.67,.74,cos(a)*.67),.21,.035,1.9+.5*sin(5*a),Color("50242b"))
			vein.rotation=Vector3(-.54,a,.19)
		S.cone(body,Vector3.UP*1.13,.65,.44,1.2,Color("ab101c"),true).name="Pulse"
		for j in 28:
			var a:=j*TAU/28.
			var mark:=S.box(body,Vector3(sin(a)*4.,.105,cos(a)*4.),Vector3(.72,.065,.115),Color("ff3824"))
			mark.rotation.y=a
			mark.name="Mark%d"%j
	body.get_node("Pulse").scale=Vector3.ONE*(.95+.13*sin(Time.get_ticks_msec()*.009))
	for j in 28: body.get_node("Mark%d"%j).visible=pulse>0.

func warning(g,p)->String:
	if hp<=0 or g.ending or not ready(g): return ""
	var distance:=at(g).distance_to(p.position)
	if distance>22.: return ""
	if pulse>0 and distance<=4.: return "KÖK · %.1f sn · 4 m dışına çık!"%pulse
	return ""
