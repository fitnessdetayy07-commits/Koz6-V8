extends RefCounted

# Ses ve anlık konumlar geçici. Kalıcı özet remember ile sınırlı.
const TYPES:=["Gözlemci","Saldırgan","Sabırlı","Hileci","Ürkek","Kindar","Meraklı","Bölgeci"]
const STAGES:=["Gözlem","Kopya","Aldatma","Yönlendirme","Av","Ustalık"]
const DAYS:=[1,3,5,8,11,16]
var profiles:={}
var clock:=0.
var style:=0
var stage:=0
var target:=Vector3.INF
var bearing:=Vector3.ZERO
var lost:=0.
var cue:="İz yok"
var fear:=0.
var anger:=0.
var curiosity:=0.
var hunger:=0.
var patience:=0.
var side:=1.
var feinted:=false
var retreat:=0.
var reason:="Gözlem"
var previous:=Vector3.INF

func reset():
	profiles.clear()
	clock=0.
	begin(0,1,0,Vector3.INF)

func level(day:int)->int:
	var n:=0
	while n<5 and day>=DAYS[n+1]: n+=1
	return n

func profile(id:int)->Dictionary:
	if not profiles.has(id):
		profiles[id]={"cells":{},"last":Vector3i.MAX,"alone":0.,"fire":0.,"cuts":0.,
			"scares":0.,"sound":Vector3.INF,"until":-1.,"radius":0.,"tag":"","stamp":clock}
	return profiles[id]

# Güven, oyuncunun farklı yüzlerin sözüne ne kadar uyduğunu ölçer.
const APPEALS:=["Tek gel. Yol boş.","Burada ateş yanıyor.","Sana malzeme ayırdım.","Yardıma ihtiyacım var."]
func appeal(id:int)->int:
	var h:=profile(id)
	var scores:=[h.alone*2.,h.fire*2.,h.cuts*.45,.6]
	for i in scores.size(): scores[i]+=h.get("bias"+str(i),0)*.85
	return scores.find(scores.max())

func trust(id:int)->int:
	return profile(id).get("trust",50)

func decision(id:int,slot:int,style_id:int,change:int)->int:
	var h:=profile(id)
	var bit:=1<<slot
	if change<0:
		if h.get("checked",0)&bit: return trust(id)
		h.checked=h.get("checked",0)|bit
	if change!=15:
		var key:="bias"+str(style_id)
		h[key]=clampi(h.get(key,0)+(1 if change>0 else -1),-3,3)
	h.trust=clampi(trust(id)+change,0,100)
	return h.trust

func lure_distance(id:int)->float:
	var score:=trust(id)
	return 12. if score>=70 else 8. if score<=30 else 10.

func cell(at:Vector3)->Vector3i:
	return Vector3i((at/5.).floor())

func observe(id:int,at:Vector3,alone:bool,warm:bool):
	var h:=profile(id)
	var elapsed:=clock-float(h.stamp)
	h.stamp=clock
	var keep:=exp(-elapsed/45.)
	h.alone=lerpf(float(alone),h.alone,keep)
	h.fire=lerpf(float(warm),h.fire,keep)
	h.cuts*=exp(-elapsed/60.)
	h.scares*=exp(-elapsed/120.)
	var k:=cell(at)
	if h.last==k: return
	h.last=k
	var cells:Dictionary=h.cells
	var value:=minf(6.,heat(id,at)+1.)
	cells.erase(k)
	cells[k]=Vector2(value,clock)
	if cells.size()>32: cells.erase(cells.keys()[0])

func heat(id:int,at:Vector3)->float:
	if not profiles.has(id): return 0.
	var entry:Vector2=profiles[id].cells.get(cell(at),Vector2.ZERO)
	return entry.x*exp(-(clock-entry.y)/180.)

func sound(id:int,at:Vector3,radius:float,tag:String):
	var h:=profile(id)
	h.sound=at
	h.until=clock+2.4
	h.radius=radius
	h.tag=tag
	if tag=="Balta" or tag=="Kazma": h.cuts=minf(8.,h.cuts+1.)

func priority(id:int)->float:
	var h:=profile(id)
	return h.alone*2.5+h.cuts*.18-h.fire*1.5-h.scares*.3

func begin(seed_value:int,day:int,id:int,at:Vector3,override_style:=-1):
	stage=level(day)
	style=override_style if override_style>=0 else posmod(seed_value+id*31,TYPES.size())
	side=1. if posmod(seed_value+day+id,2)==0 else -1.
	target=at
	previous=Vector3.INF
	bearing=Vector3.ZERO
	feinted=false
	retreat=0.
	lost=0.
	cue="Gözlem"
	reason="Bekle"
	var h:Dictionary=profiles.get(id,{"fire":0.,"scares":0.,"cuts":0.})
	fear=clampf(h.fire*.35+h.scares*.22+(.36 if style==4 else .04),0.,1.)
	anger=clampf(h.scares*.16+(.45 if style==5 else 0.),0.,1.)
	curiosity=minf(1.,h.cuts*.07+(.65 if style==6 else .13))
	hunger=.1*stage+(.32 if style==1 else 0.)
	patience=1. if style==2 else (.76 if style==0 else .42)

func repel(id:int):
	var h:=profile(id)
	h.scares=minf(4.,h.scares+1.)
	fear=minf(1.,fear+.44)
	anger=minf(1.,anger+.23)
	reason="Tehlike · geri çekil"

func sense(id:int,dt:float,at:Vector3,forward:Vector3,player:Vector3,clear:bool,crouch:bool,noise:float,weather:bool,zone:String):
	var h:=profile(id)
	var dist:=at.distance_to(player)
	var sight:float=(18.+stage*2.)*(.58 if crouch else 1.)*(.62 if weather else 1.)
	if zone=="facility": sight*=.7
	var cone:=forward.dot(at.direction_to(player))>-.08 or dist<2.6
	var heard:float=(.55 if weather else 1.)*(1.35 if zone in ["mine","cave","facility"] else 1.)
	if zone=="falls": heard*=.45
	var seen:=clear and cone and dist<=sight
	if seen:
		if previous.is_finite():
			var delta:=player-previous
			if delta.length()<3.: bearing=bearing.lerp(delta/maxf(dt,.01),.36)
		previous=player
		target=player
		cue="Görüş"
	elif clock<h.until and at.distance_to(h.sound)<=h.radius*heard:
		target=h.sound
		cue=h.tag
		curiosity=minf(1.,curiosity+dt*.32)
	elif dist<=noise*heard and noise>0.:
		target=player
		cue="Adım"
	else:
		lost+=dt
		cue="Son iz" if target.is_finite() else "İz yok"
		previous=Vector3.INF
		bearing=Vector3.ZERO
		return
	if not seen:
		previous=Vector3.INF
		bearing=Vector3.ZERO
	lost=0.
	hunger=minf(1.,hunger+dt*.023)
	fear=maxf(0.,fear-dt*.022)

func tactic(at:Vector3,dt:float,hunting:bool,luring:bool)->Vector3:
	if not target.is_finite() or lost>3.+patience*4.+curiosity:
		reason="İz kayboldu"
		return Vector3.ZERO
	var direct:=at.direction_to(target)
	direct.y=0.
	direct=direct.normalized()
	var dist:=at.distance_to(target)
	if lost>0. or cue!="Görüş":
		reason="Kaynağı araştır"
		return direct if dist>.8 else Vector3.ZERO
	if hunting:
		if stage>=3 and dist>3. and bearing.length()>.65:
			reason="Önünü kes"
			return at.direction_to(target+bearing.limit_length(5.)*(.42+.09*stage))
		reason="Av"
		return direct
	if luring and stage>=2 and not feinted and dist<10. and (style==3 or stage>=3):
		feinted=true
		retreat=1.6
	if retreat>0.:
		retreat=maxf(0.,retreat-dt)
		reason="Sahte kaçış"
		return -direct
	if style==7 and dist>12. or style==2 and dist>8. and not luring:
		reason="Pusu"
		return Vector3.ZERO
	if stage>=2 and dist>5. and (style in [3,5,7] or stage>=3):
		reason="Yandan yaklaş"
		return direct.rotated(Vector3.UP,side*(.65+fear*.48))
	reason="Mesafeyi koru" if luring else "Gözetle"
	return direct

func warning_range()->float:
	return 6.+fear*2.5

func attack_range()->float:
	return 4.6+1.3*hunger+.95*anger-.65*fear

func remember(id:int)->Dictionary:
	if not profiles.has(id): return {}
	var h:Dictionary=profiles[id]
	var out:={"format":1,"routes":[]}
	for key in ["alone","fire","cuts","scares"]: out[key]=h[key]
	out.trust=trust(id)
	out.checked=h.get("checked",0)
	for i in 4:
		var key:="bias"+str(i)
		out[key]=h.get(key,0)
	for k in h.cells:
		var weight:=heat(id,Vector3(k)*5.)
		if weight>=.04: out.routes.append([k.x,k.y,k.z,weight])
	return out

func recall(id:int,data)->bool:
	if not data is Dictionary or data.get("format")!=1 or not data.get("routes") is Array: return false
	if data.routes.size()>32: return false
	var h:=profile(id)
	h.cells.clear()
	h.stamp=clock
	h.last=Vector3i.MAX
	for key in ["alone","fire","cuts","scares"]:
		var n=data.get(key,0.)
		if (n is float or n is int) and is_finite(n):
			h[key]=clampf(n,0.,8. if key=="cuts" else (4. if key=="scares" else 1.))
	for key in ["trust","checked","bias0","bias1","bias2","bias3"]:
		var fallback:=50 if key=="trust" else 0
		var value=data.get(key,fallback)
		if not (value is int or value is float) or not is_finite(value): value=fallback
		h[key]=clampi(int(value),-3 if key.begins_with("bias") else 0,100 if key=="trust" else 255 if key=="checked" else 3)
	for row in data.routes:
		if not row is Array or row.size()!=4: continue
		if not (row[0] is int and row[1] is int and row[2] is int): continue
		if not (row[3] is float or row[3] is int) or not is_finite(row[3]): continue
		if absf(row[0])>500 or absf(row[1])>100 or absf(row[2])>500: continue
		h.cells[Vector3i(row[0],row[1],row[2])]=Vector2(clampf(row[3],0.,6.),clock)
	return true
