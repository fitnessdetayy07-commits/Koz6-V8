extends RefCounted

# Active bases are clustered around tents, fires and foundations.
var bases:Array=[]
var raid:Dictionary={}
var last_day:=-1
var sample:=0.
var pause:=0.
var max_active:=1
var vulnerable:=false
var practice_raid:=false
var delay:=0.
var remaining:=0
var count:=0
var total:=0
var age:=0.
var fatigue:=0.
var status:=""

func nearest(at:Vector3,radius:=28.)->Dictionary:
	var best:Dictionary={}
	for b in bases:
		var distance:float=at.distance_to(b.at)
		if distance<=radius:
			best=b
			radius=distance
	return best

func noise(at:Vector3,amount:float):
	var b:=nearest(at,38.)
	if not b.is_empty(): b.heat=minf(100.,b.heat+amount)

func scan(g,dt:float):
	for b in bases:
		b.live=false
		b.power=0.
		b.durability=0.
		b.capacity=0.
		b.guards=0
	for group in [g.tents,g.fires,g.structures]:
		for obj in group.get_children():
			if group==g.structures and obj.structure_type!="base": continue
			if obj.state.get("hp",1)<=0: continue
			var b:=nearest(obj.position)
			if b.is_empty():
				b={"at":obj.position,"heat":0.,"power":0.,"durability":0.,"capacity":0.,"guards":0}
				bases.append(b)
			b.live=true
			if group==g.fires and obj.heat()>0: b.power+=.15
	for b in bases.duplicate():
		if not b.live: bases.erase(b)
	for obj in g.structures.get_children():
		var b:=nearest(obj.position)
		if b.is_empty(): continue
		b.durability+=obj.state.hp
		b.capacity+=obj.state.max_hp
		if obj.state.hp>0 and obj.structure_type=="generator" and obj.state.power>0 and not obj.has_meta("outage"): b.power+=.46
	for id in g.stats:
		var d:Dictionary=g.stats[id]
		var p=g.session.get_player(id)
		var b:=nearest(p.position,38.)
		if b.is_empty(): continue
		if d.down<=0 and not d.get("explore",false): b.guards+=1
		if is_instance_valid(p.ride) and absf(p.motor)>2.: b.power+=1.6
	for b in bases:
		b.heat=clampf(b.heat+dt*(minf(2.,b.power)-.1),0.,100.)

func snapshot()->Dictionary:
	var rows:=[]
	for b in bases: rows.append([b.at,b.heat])
	return {"sites":rows,"last":last_day}

func restore(data:Dictionary):
	last_day=int(data.get("last",-1))
	for row in data.get("sites",[]):
		if row is Array and row.size()==2 and row[0] is Vector3 and row[0].is_finite() and (row[1] is float or row[1] is int):
			bases.append({"at":row[0],"heat":clampf(row[1],0.,100.)})

func drill(g,id:int):
	if not g.test_room or not g.free_test or not raid.is_empty(): return
	scan(g,0.)
	var b:=nearest(g.session.get_player(id).position)
	if b.is_empty():
		g.tell(id,"Önce yakına ateş, çadır veya temel kur.")
		return
	g.phase=maxf(g.phase,g.Visuals.DUSK+.005)
	if g.phase>.85: g.phase=g.Visuals.DUSK+.005
	begin(g,b,true)

func begin(g,b:Dictionary,quick:bool):
	raid=b
	practice_raid=quick
	if not quick: last_day=g.day
	var n:=clampi(b.guards,1,4)
	total=[2,3,4,5][n-1]
	if b.heat>=90. and g.day>=13: total=[3,5,6,8][n-1]
	remaining=total
	delay=4. if quick else 40.
	count=0
	age=0.
	for id in g.stats: g.tell(id,"Üs alarmı · %d sn hazırlık · %d düşman"%[delay,total])
	g.whistle.rpc(b.at+Vector3.UP)

func finish(g,reason:String):
	for foe in g.enemies.get_children():
		if foe.has_meta("raider"):
			g.enemies.remove_child(foe)
			foe.queue_free()
	raid.heat=15.
	raid={}
	status=""
	practice_raid=false
	pause=maxf(pause,45.)
	for id in g.stats: g.tell(id,reason)

func update(g,dt:float,living:Array,exposed:Array):
	pause=maxf(0.,pause-dt)
	sample-=dt
	if sample<=0.:
		scan(g,1.-sample)
		sample=1.
	vulnerable=false
	var tired:=false
	var strong:=true
	for d in g.stats.values():
		if d.get("explore",false): continue
		if d.down>0 or d.hp<=0:
			pause=maxf(pause,25.)
			vulnerable=true
		if d.hp<d.get("max_hp",100)*.35: vulnerable=true
		if d.hp<d.get("max_hp",100)*.65 or (d.get("arrows",-1)==0 and not d.get("sword",false)): tired=true
		if d.get("rank",1)<10: strong=false
	var n:=living.size()
	var blood:bool=g.Survival.blood_moon(g.day,g.phase)
	max_active=n
	if n>0 and g.day>=5 and (not exposed.is_empty() or blood): max_active+=1
	if g.day<5: max_active=mini(2,n)
	if tired: max_active=mini(max_active,maxi(1,n-1))
	fatigue=10. if tired else -2. if strong else 0.
	if vulnerable or pause>0. or n==0 or (g.day<3 and not g.test_room): max_active=0
	var night:bool=g.phase>=g.Visuals.DUSK
	if raid.is_empty() and night and g.day>=8 and g.day>last_day and max_active>0 and (1.-g.phase)*g.PERIOD>112.:
		for b in bases:
			if b.heat>=65. and b.guards>0 and b.durability>=b.capacity*.5:
				begin(g,b,false)
				break
	if not raid.is_empty():
		age+=dt
		if not night or not raid.live or age>160. or raid.capacity*.45>raid.durability:
			finish(g,"Kuşatma sona erdi · Toparlanma zamanı")
		elif raid.guards==0 or max_active==0:
			status="Kuşatma bekliyor"
			max_active=0
		else:
			delay=maxf(0.,delay-dt)
			max_active=mini(max_active,clampi(raid.guards,1,3))
			if remaining==0 and g.enemies.get_child_count()==0:
				finish(g,"Üs savunuldu")
			else:
				status="Kuşatma · %d/%d"%[count,total]
				if delay>0.: status+=" · %d sn"%ceili(delay)
				if delay>0. or remaining==0: max_active=0
				else: g.wave_wait=minf(g.wave_wait,0.)
		if raid.is_empty(): max_active=0
	for id in g.stats:
		var d:Dictionary=g.stats[id]
		var b:=nearest(g.session.get_player(id).position,38.)
		d.camp_heat=-1 if b.is_empty() else roundi(b.heat)
		d.siege=status

func sent(foe):
	foe.set_meta("raider",true)
	foe.noise=raid.at
	foe.alert=32.
	remaining-=1
	count+=1
	delay=2. if practice_raid else 12.+maxf(fatigue,0.)
