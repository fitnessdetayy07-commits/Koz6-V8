extends RefCounted
const S=preload("res://scripts/shapes.gd")
const Art=preload("res://scripts/models.gd")
const FACES={
	"village":["Köylü Hasan","watcher","Oğlum madende kaldı. Kökleri kır, yolu açılsın.","Hasan’ın oğluna ait çizme, Hasan’ın ayağında."],
	"mine":["Madenci Murat","blind","Suyu kesen o yuvayı parçala. İçerisi doluyor.","Murat’ın lambasında su var. Fitil hâlâ yanıyor."],
	"falls":["Ormancı Kemal","scout","Mağaradan yardım sesi geliyor. Yuvayı sök.","Ses yine geliyor. Bu kez Kemal’in ağzından."],
	"cave":["Kampçı Duru","crawler","Kule sustu. Antenin dibindeki dokuyu parçala.","Duru, kapalı telsizden sana cevap veriyor."],
	"radio":["Er Serkan","screamer","Dağdaki yuvayı temizle. Ekip geçemiyor.","Ekip listesinde sekiz kez aynı imza var."],
	"snow":["Dağcı Ece","alpha","Tesisteki kökleri kır. Sıcak hava geri gelecek.","Ece’nin nefesi buhar çıkarmıyor."],
	"facility":["Dr. Selin","shadow","Pisti temizle. Tahliye için son şansımız.","Selin’in kartı senin fotoğrafını taşıyor."],
	"helipad":["Pilot Cem","heavy","Köydeki yuvayı yok et. İşaret fişeği orada.","Cem, Hasan’ın sesiyle oğlunu soruyor."]
}
var health:={}
var guards:={}
var bodies:={}
var timer:=0.
func point(g,k:String,nest:bool)->Vector3:
	var v=g.forest.valley
	var offset:=Vector3(-5,0,16) if nest else Vector3(2,0,10)
	var at:Vector3=v.zones[k]+offset
	if v.in_pool(at,.8): at=v.zones[k]+Vector3(11 if nest else 7,0,12)
	return v.seat(at)

func known(g,id:int,d:Dictionary)->bool:
	return g.test_room or g.day+g.phase-d.get("observed_since",g.day+g.phase)>=2+id%2

func next_zone(k:String)->String:
	var keys:=FACES.keys()
	for i in keys.size():
		var target:String=keys[(keys.find(k)+1+i)%keys.size()]
		if health.get(target,8)>0: return target
	return ""

func guide(g,p,d:Dictionary)->String:
	var src:String=d.get("task_from","")
	if not FACES.has(src):
		for key in bodies:
			if not key.begins_with("talk/"): continue
			var zone:String=key.get_slice("/",1)
			if d.get("casebook",{}).has(zone): continue
			var distance:float=p.position.distance_to(bodies[key].position)
			if distance<35.: return "%s · %d m · «%s»"%[FACES[zone][0],distance,g.echo.mind.APPEALS[d.get("face_pitch",3)]]
		return ""
	var target:String=d.task_to
	var active:bool=health.get(target,8)>0
	if not active: target=src
	var offset:Vector3=point(g,target,active)-p.position
	var angle:=wrapf(atan2(offset.x,-offset.z)+p.rotation.y,-PI,PI)
	var dir:String=["↑","↗","→","↘","↓","↙","←","↖"][posmod(roundi(angle*4./PI),8)]
	return "%s  %d m · %s · %s"%[dir,offset.length(),g.forest.valley.title(target),"Yuvayı kır" if active else FACES[src][0]+" ile konuş"]

func interact(g,id:int,key:String):
	var k:=key.get_slice("/",1)
	if not FACES.has(k) or key.count("/")!=1: return
	var nest:=key.begins_with("nest/")
	var p=g.session.get_player(id)
	var d:Dictionary=g.stats[id]
	var at:=point(g,k,nest)
	if p.position.distance_to(at)>3.55: return
	var facing:=at-Vector3(p.position)
	facing.y=0
	if facing.length()>.8 and facing.normalized().dot(-p.basis.z)<.45: return
	var ray:=PhysicsRayQueryParameters3D.create(p.global_position+Vector3.UP*1.35,at+Vector3.UP*.65,1|8|16|32|256,[p.get_rid()])
	if not p.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(): return
	if nest:
		if health.get(k,8)<=0 or d.hit_wait>0 or d.stamina<10: return
		d.stamina-=10
		d.hit_wait=.5
		health[k]=maxi(0,health.get(k,8)-(3 if g.preferred(id,"sabre") else 2))
		g.pressure.noise(at,4.)
		if health[k]==0:
			for peer in g.stats:
				var clue:String=["Kanında yabancı bir nabız var. Karakter menüsüne bak.","İkinci yuva da seninle aynı anda nefes aldı.","Üçüncü ses yerin altından geliyor."][mini(2,g.story.count(g)-1)]
				g.tell(peer,"◇ "+clue+" "+g.story.chapter(g))
		return
	if not known(g,id,d): return
	var face:Array=FACES[k]
	var src:String=d.get("task_from","")
	var mind=g.echo.mind
	var slot:=FACES.keys().find(k)
	var appeal:int=mind.appeal(id)
	if key.begins_with("probe/"):
		if d.get("casebook",{}).has(k):
			g.tell(id,face[3])
			return
		if src!="" and src!=k:
			g.tell(id,guide(g,p,d))
			return
		var destination:String=d.task_to if src==k else next_zone(k)
		if destination=="" or health.get(destination,8)==0:
			g.tell(id,"Yuva sessiz. [E] Konuş")
			return
		if src==k: appeal=d.get("task_appeal",appeal)
		d.face_trust=mind.decision(id,slot,appeal,-25)
		d.face_pitch=mind.appeal(id)
		var foe:Array=g.PackHunter.BESTIARY[FACES[destination][1]]
		g.tell(id,"◇ Sözü tutarsız · %s · %s · %s · Güven %d"%[g.forest.valley.title(destination),foe[0],foe[2],d.face_trust])
		return
	if src!="":
		if k==src and health.get(d.task_to,8)==0:
			if not d.has("casebook"): d.casebook={}
			if d.casebook.has(k): return
			d.casebook[k]=d.task_to
			d.face_trust=mind.decision(id,slot,d.get("task_appeal",appeal),10)
			d.erase("task_appeal")
			d.erase("task_from")
			d.erase("task_to")
			g.grant(id,"steel",1)
			g.Growth.award(d,60)
			g.tell(id,face[3]+"  ·  +1 çelik · KÖK seni kullandı.")
		else: g.tell(id,guide(g,p,d))
		return
	if d.get("casebook",{}).has(k):
		g.tell(id,face[3])
		return
	var target:=next_zone(k)
	if target=="":
		g.tell(id,"Bütün yuvalar sustu. Sekiz yüz, tek ses.")
		return
	d.task_from=k
	d.task_to=target
	d.task_appeal=appeal
	d.face_trust=mind.decision(id,slot,appeal,15)
	var line:String=face[2] if target==FACES.keys()[(FACES.keys().find(k)+1)%FACES.size()] else "Plan değişti. Bir yuva daha var."
	g.tell(id,"◇ "+face[0]+" · "+mind.APPEALS[appeal]+" "+line+" → "+g.forest.valley.title(target))

func defend(g,dt:float,living:Array):
	for enemy in g.enemies.get_children():
		if enemy.has_meta("den") and health.get(enemy.get_meta("den"),8)==0:
			g.enemies.remove_child(enemy)
			enemy.queue_free()
	timer-=dt
	if timer>0: return
	timer=.55
	if not g.pressure.raid.is_empty() or g.enemies.get_child_count()>=g.pressure.max_active: return
	for id in living:
		var p=g.session.get_player(id)
		for k in FACES:
			if guards.get(k,-1)==g.day or health.get(k,8)<=0: continue
			var at:=point(g,k,true)
			if p.position.distance_to(at)>8.: continue
			var spawn:Vector3=g.forest.valley.seat(at+Vector3.LEFT*7.)
			var safe:bool=not g.forest.valley.in_pool(spawn,.6)
			for peer in living:
				if g.session.get_player(peer).position.distance_to(spawn)<6.: safe=false
			if not safe: continue
			guards[k]=g.day
			g.wolf_count+=1
			var wolf=g.spawn_wolf("W%d"%g.wolf_count,spawn,FACES[k][1])
			wolf.set_meta("den",k)
			wolf.noise=p.position
			wolf.alert=11.
			return

func refresh(g,p,d:Dictionary):
	var visible_face:=known(g,int(str(p.name)),d)
	for k in FACES:
		var near:bool=p.position.distance_squared_to(g.forest.valley.zones[k])<4900.
		for nest in [true,false]:
			var key:String=("nest/" if nest else "talk/")+k
			if not near or (health.get(k,8)<=0 if nest else not visible_face):
				if bodies.has(key):
					bodies[key].queue_free()
					bodies.erase(key)
				continue
			if not bodies.has(key):
				var body:=StaticBody3D.new()
				body.set_meta("encounter",key)
				body.set_meta("persistent",false)
				body.collision_layer=128
				body.collision_mask=0
				body.position=point(g,k,nest)
				g.forest.add_child(body)
				bodies[key]=body
				if nest:
					S.collider(body,Vector3.UP*.55,Vector3(1.8,1.1,1.8))
					for i in 10:
						var a:=i*TAU/10.
						var root:=S.cone(body,Vector3(sin(a)*.72,.36,cos(a)*.72),.26,.035,.85+.23*cos(3*a),Color("412a25"))
						root.rotation=Vector3(.55,a,0)
					S.rock(body,Vector3.UP*.25,Vector3(.91,.46,.91),Color("291619"))
					S.cone(body,Vector3.UP*.65,.42,.19,.62,Color("ff5228"),true).name="Heart"
				else:
					S.collider(body,Vector3.UP*.88,Vector3(.72,1.76,.72))
					var i:=FACES.keys().find(k)
					Art.camper(body,i)
					if i%2==1: S.cone(body,Vector3.UP*1.78,.195,.14,.14,Color("d69b3e") if i==1 else Color("364138"))
					if i>=4: S.box(body,Vector3(0,1.2,.21),Vector3(.36,.5,.2),Color("4a513e"))
			var actor=bodies[key]
			if nest:
				actor.get_node("Heart").scale=Vector3.ONE*(.3+.7*health.get(k,8)/8.)
			else:
				var dir:Vector3=p.position-actor.position
				actor.rotation.y=atan2(-dir.x,-dir.z)
				actor.get_node("Arm1").rotation.x=1.15 if d.get("task_from","")==k else 0.
