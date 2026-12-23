extends RefCounted
const RootStory=preload("res://scripts/root_story.gd")
static func blood_moon(day: int, phase: float) -> bool:
	return day%7 in [3,0] and phase>=preload("res://scripts/world_visuals.gd").DUSK

const Growth=preload("res://scripts/growth.gd")

static func wound(d: Dictionary, bandages: int):
	d.bleeding=12.0
	d.wound_hp=d.hp
	d.wound_stock=bandages

static func fresh() -> Dictionary:
	return {"fish":0,"grilled":0,"bleeding":0.0,"carcass":0,"practice":false,"fiber_count":0,"sword":false,"pick":false,"arrows":-1,"plank":0,"torch":false,"flat":0,"hot":0.0,"wet":0,"resin":0,"ash":0,"burnt":0,"boost":0.0,"whistle":0.0,"hp":100.0,"food":100.0,"water":100.0,"wood":0,"stone":0,"berry":0,"raw":0,"cooked":0,"bottle":1,"warm":false,"heat":86.0,"stamina":100.0,"down":0.0,"sheltered":false,"checkpoint":Vector3(0,0.05,2),"exhausted":false,"rescue":0.0,"hit_wait":0.0}

static func refill_test(d: Dictionary):
	for key in ["hp","food","water","heat","stamina"]: d[key]=float(d.get("max_"+key,100))
	d.exhausted=false
	d.bleeding=0.0
	d.down=0.0
	d.rescue=0.0

static func advance(game,p,d: Dictionary,dt: float):
	d.hit_wait=maxf(0,d.hit_wait-dt)
	var power:=0.0
	for f in game.fires.get_children():
		if p.position.distance_to(f.position)<=4: power=maxf(power,f.heat())
	d.warm=power>0
	var insulated:bool=d.hot>0
	if insulated:
		d.hot=maxf(0,d.hot-dt)
		if d.hot==0: d.flat+=1
	for tent in game.tents.get_children():
		if tent.state.hp>0 and p.position.distance_to(tent.position)<1.9 and tent.state.hot>0: insulated=true
	d.whistle=maxf(0,d.whistle-dt)
	d.boost=maxf(0,d.boost-dt)
	var cover:=preload("res://scripts/build_system.gd").cover(game,p.position)
	d.roofed=cover>0 or game.forest.valley.below(p.position)>.5
	d.sheltered=cover==2 or near(game.tents,p.position,1.68)
	if d.get("explore",false):
		refill_test(d)
		return
	var night: bool=game.phase>=game.Visuals.DUSK
	var sprint: bool=p.is_sprinting and not d.exhausted
	var ration:=1.-.20*Growth.skill(d,"wild")
	var effort:=(1.-.25*Growth.skill(d,"run"))*(.85 if Growth.tier(d,0)>=2 else 1.)
	var strain:String=d.get("strain","")
	if strain=="lung":
		effort*=.8-.002*d.get("adapt_lung",0.)
		if sprint: RootStory.train(d,"lung",dt*2.)
	elif strain=="shell": effort*=1.1
	d.food=maxf(0,d.food-dt*(1.1 if strain=="frost" else 1.)*ration*(0.32 if sprint else 0.155))
	d.water=maxf(0,d.water-dt*(1.1 if strain=="lung" else 1.)*ration*(0.53 if sprint else 0.235))
	d.stamina=clampf(d.stamina+dt*((-9 if d.boost>0 else -15)*(.9 if d.get("hero",-1)==3 else 1.)*effort if sprint else (12 if d.hit_wait<=0 else 0)),0,d.get("max_stamina",100))
	if d.stamina<=1: d.exhausted=true
	if d.stamina>=25: d.exhausted=false
	var temp := -0.78 if night else 0.22
	if game.rain() and not d.roofed: temp-=0.43
	if d.sheltered: temp=0.65
	if insulated: temp=maxf(temp,1.25)
	if d.warm: temp=maxf(temp,power)
	if temp<0 and strain=="frost":
		temp*=.65-.0025*d.get("adapt_frost",0.)
		RootStory.train(d,"frost",dt)
	d.heat=clampf(d.heat+dt*temp,0,100)
	var rate := 2.4 if d.warm else (0.35 if d.sheltered else (-0.13 if night else 0.0))
	if d.heat<22: rate-=1.8
	if d.food<=0 or d.water<=0: rate-=4
	if d.practice: rate=maxf(0,rate)
	var bleeding: float = d.get("bleeding",0.0)
	if bleeding>0:
		var stock: int = game.stores[int(str(p.name))].get("bandage",0)
		# Sandığa bırakmak tek başına yarayı kapatmaz.
		if d.practice or (stock<d.wound_stock and d.hp>d.wound_hp):
			d.bleeding=0.0
		else:
			d.bleeding=maxf(0,bleeding-dt)
			d.hp=maxf(0,d.hp-1.5*minf(dt,bleeding))
			rate=minf(rate,0)
		d.wound_stock=stock
	if rate>0.: rate*=1.+.5*Growth.skill(d,"health")
	d.hp=clampf(d.hp+rate*dt,0,d.get("max_hp",100))
	if d.bleeding>0: d.wound_hp=d.hp

static func near(group: Node,pos: Vector3,r: float) -> bool:
	for obj in group.get_children():
		if obj.state.get("hp",1)>0 and pos.distance_squared_to(obj.position)<=r*r: return true
	return false
