extends Node3D
const K6Assets = preload("res://scripts/koz6_assets.gd")
const S = preload("res://scripts/shapes.gd")
var mode := ""
var mat := StandardMaterial3D.new()
var active := false

const COST = {"wall":2,"spikes":3,"bench":6,"chest":4}
const LABELS = {"wall":"Duvar","spikes":"Kazık çiti","bench":"Tezgâh II","chest":"Sandık"}
const SIZES = {"wall":Vector3(2,1.85,.21),"spikes":Vector3(2,1.1,.42),"bench":Vector3(1.6,1,.85)}

static func wall(parent: Node3D, level: int, tint: Color):
	for side in [-1,1]:
		S.box(parent,Vector3(.92*side,.95,0),Vector3(.16,1.9,.22),tint)
	for i in 9:
		var y := .11 + i*.203
		if level == 2:
			S.cone(parent,Vector3(0,y,0),.109,.109,2,tint).rotation.z = PI/2
		elif level == 3:
			var split := .2 if i%2 else -.2
			for side in [-1,1]:
				S.box(parent,Vector3((side+split)*.5,y,0),Vector3(.99-split*side,.197,.24),tint.lightened(.04*(i%3)))
		else:
			S.box(parent,Vector3(0,y,0),Vector3(2,.09 if level==0 else .19,.15),tint)

static func model(parent: Node3D, kind: String):
	var wood := Color("80502e")
	match kind:
		"wall": wall(parent,0,Color("967147"))
		"spikes":
			for i in 8:
				var x := (i-3.5)*.25
				S.cone(parent,Vector3(x,.43,0),.105,.1,.86,wood)
				S.cone(parent,Vector3(x,1,0),.1,0,.28,Color("d7aa71"))
			S.box(parent,Vector3(0,.45,.11),Vector3(2,.15,.12),wood)
		"bench":
			for x in [-.65,.65]:
				for z in [-.31,.31]:
					S.box(parent,Vector3(x,.45,z),Vector3(.13,.9,.13),wood)
			S.box(parent,Vector3(0,.94,0),Vector3(1.6,.14,.85),Color("ba8756"))
			S.box(parent,Vector3(.44,1.1,0),Vector3(.36,.18,.28),Color("4c5359"))
		"chest": S.box(parent,Vector3.UP*.36,Vector3(1.05,.72,.74),wood)

static func near_camp(game, pos: Vector3) -> bool:
	for group in [game.fires,game.tents]:
		for node in group.get_children():
			if node.state.get("hp",1)>0 and node.position.distance_to(pos)<=7: return true
	return false

static func tier_two(game, pos: Vector3) -> bool:
	for node in game.structures.get_children():
		if node.structure_type=="bench" and node.state.hp>0 and node.position.distance_to(pos)<=4:
			return true
	return false

static func spot(p: Node3D, kind: String) -> Vector3:
	var point := p.position-p.basis.z*(2.8 if kind=="tent" else 2.1)
	point.y=p.game.forest.valley.height(point)
	return point

static func reason(game,p,kind: String,d: Dictionary) -> String:
	var pos := spot(p,kind)
	if game.forest.valley.normal_at(pos).y < .991: return "Daha düz bir zemin seç"
	var r := 1.7 if kind=="tent" else 0.92
	if COST.has(kind) and d.wood<COST[kind]: return "%d odun gerekiyor" % COST[kind]
	if kind=="bench" and not d.get("unlimited",false) and not near_camp(game,pos): return "Kampa en fazla 7 m uzaklıkta kur"
	for obj in game.structures.get_children():
		if obj.structure_type=="base" and flat(obj.position,pos)<2.+r: return "Temelin dışına kur"
		if obj.position.distance_to(pos)<r+1.0: return "Alan dolu"
	if kind=="tent" and not d.get("unlimited",false) and game.fires.get_child_count()==0:
		return "Önce bir ateş kur"
	if kind=="tent" and d.wood<(2 if d.plank>0 else 5): return "5 odun veya 1 kalas + 2 odun"
	if kind=="fire" and (d.wood<3 or d.stone<2): return "3 odun ve 2 taş gerekiyor"
	if absf(pos.x)>game.limit-r or absf(pos.z)>game.limit-r or not game.forest.clear_at(pos,r+0.2):
		return "Başka bir yer seç"
	for group in [game.fires,game.tents,game.players]:
		var other := 1.7 if group==game.tents else (0.92 if group==game.fires else 0.36)
		for obj in group.get_children():
			if obj.position.distance_to(pos)<r+other: return "Alan dolu"
	return ""

static func tent(parent:Node3D):
	preload("res://scripts/models.gd").part(parent,"Tent")

func choose(kind: String):
	for child in get_children():
		remove_child(child)
		child.queue_free()
	mode=kind
	if kind in PARTS: selection=PARTS.keys().find(kind)
	plan_tick=0.
	active=false
	visible=mode!=""
	if not visible: return
	if kind in PARTS:
		module(self,kind,0)
		if has_node("Light"): $Light.hide()
	elif kind=="tent":
		tent(self)
	elif kind=="chest": K6Assets.mount(self,"crate_supply",false)
	elif kind=="wall": K6Assets.mount(self,"wall_solid",false,Vector3(1,1.85/2.6,1))
	elif kind=="fire": K6Assets.mount(self,"stove_camp",false)
	elif COST.has(kind): model(self,kind)
	else:
		preload("res://scripts/models.gd").part(self,"Hearth")
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	for part in find_children("*","MeshInstance3D",true,false):
		part.material_override=mat
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	if kind in PARTS:
		guides.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		var w:=.69 if kind in STATIONS else 2.
		var z:=.15 if kind in EDGES else w
		for side in [-1,1]:
			for end in [-1,1]:
				var corner:=Vector3(side*w,.085,end*z)
				_marker(corner-Vector3(side*.15,0,0),Vector3(.34,.052,.045))
				_marker(corner-Vector3(0,0,end*.12),Vector3(.045,.052,.27))
			_marker(Vector3(side*.09,.09,z+.12),Vector3(.05,.055,.29)).rotation.y=-side*.75

var guides:=StandardMaterial3D.new()
var requested:=""
var target:Vector3
var deadline:=0
var builder_actor:Node

func _marker(at:Vector3,size:Vector3)->MeshInstance3D:
	var piece:=S.box(self,at,size,Color.WHITE) as MeshInstance3D
	piece.material_override=guides
	piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return piece

func _remember_build(p):
	if not active or not p.attack or mode=="fire": return
	if not is_in_group("local_build_preview"): add_to_group("local_build_preview")
	builder_actor=p
	requested=mode
	target=position
	deadline=Time.get_ticks_msec()+1800

func consume_build(kind:String,at:Vector3)->bool:
	if requested!=kind or Time.get_ticks_msec()>deadline or target.distance_to(at)>.3: return false
	requested=""
	if not is_instance_valid(builder_actor) or not builder_actor.game.running: return false
	builder_actor.hands.start_hammer()
	return true

func update_preview(game,p,d: Dictionary) -> String:
	if mode in PARTS:
		plan_tick-=get_physics_process_delta_time()
		if plan_tick<=0. or p.attack:
			plan=layout(game,p,mode,turns,d)
			plan_tick=.055
		position=plan.pos
		rotation.y=plan.yaw
		active=plan.error==""
		visible=not plan.occupied
		mat.albedo_color=Color(.13,.96,.62,.34) if active else Color(1.,.19,.1,.42)
		guides.albedo_color=(Color("74ffcd") if active else Color("ff5231"))*(.87+.13*sin(Time.get_ticks_msec()*.007))
		_remember_build(p)
		return PARTS[mode][0]+" · "+price(mode)+"\n"+("[Sol tık] Kur" if active else plan.error)+" · [Sağ tık] İptal"
	position=spot(p,mode)
	rotation.y=p.rotation.y
	var message := reason(game,p,mode,d)
	active=message==""
	_remember_build(p)
	mat.albedo_color=Color(0.18,1,0.61,0.56) if active else Color(1,0.19,0.14,0.52)
	var title := "%s · %d odun · " % [LABELS[mode],COST[mode]] if COST.has(mode) else ""
	return title + ("[Sol tık] Kur" if active else message)+"    •    [Sağ tık] İptal"

const HEIGHT:=2.68
const EDGES:=["panel","door","window","rail"]
const UPPER:=["loft","stairs","roof"]
const STATIONS:=["rainbarrel","rack","generator","lamp","cctv","monitor","battery","fuse","atv","snare","shock","sensor"]
# Ad, odun, taş, işlev
const PARTS:={
	"base":["Temel",6,4,"Düz zeminde 4 × 4 m"],
	"panel":["Kütük duvar",3,0,"Temelin kenarına bak"],
	"door":["Kapılı duvar",4,0,"[E] Sürgülü kapı"],
	"window":["Pencere",3,0,"Açık görüş ve siper"],
	"stairs":["Merdivenli kat",8,0,"Basamaklar sağda · [R] Çevir"],
	"loft":["Üst döşeme",5,0,"Yan hücreden erişim"],
	"roof":["Beşik çatı",5,0,"Yağmurdan korur"],
	"rail":["Korkuluk",2,0,"Seyir terası"],
	"rainbarrel":["Yağmur fıçısı",3,1,"Açık havada su toplar"],
	"rack":["Kurutma askısı",3,0,"[E] Et as / al"],
	"generator":["Jeneratör",5,4,"[E] Yakıt veya reçineli odun"],
	"atv":["Keşif ATV’si",9,5,"E bin · Sağ tık yakıt, bagaj ve tamir"],
	"snare":["Yaylı kapan",3,3,"Düşmanı yavaşlatır · E ile yeniden kur"],
	"shock":["Elektrikli çit",5,3,"Güç varken temas hasarı verir"],
	"sensor":["Alarm projektörü",4,2,"11 m hareket algılama · Elektrik gerekir"],
	"battery":["Yedek akü",4,3,"Sigortaya 12 m · 90 sn yedek güç"],
	"fuse":["Sigorta panosu",3,2,"12 m otomatik kablo · E aç/kapat"],
	"cctv":["Dış kamera",3,2,"R ile merceği dışarı çevir · 12 m güç"],
	"monitor":["Güvenlik ekranı",4,2,"E ile izle · 12 m güç · 32 m sinyal"],
	"lamp":["Direk lamba",2,1,"Jeneratöre en fazla 12 m"]
}
static func stamp(obj)->String:
	return str(hash([obj.structure_type,Vector3i((obj.position*100.).round())]))

var turns:=0
var selection:=0
var plan_tick:=0.
var plan:={}

func browse(step:int):
	selection=posmod(selection+step,PARTS.size())
	choose(PARTS.keys()[selection])

static func flat(a:Vector3,b:Vector3)->float:
	return maxf(absf(a.x-b.x),absf(a.z-b.z))

static func floor_at(game,pos:Vector3,margin:=2.0):
	var best=null
	var score:=INF
	for obj in game.structures.get_children():
		if obj.structure_type not in ["base","loft","stairs"] or obj.state.hp<=0: continue
		var dx:=flat(pos,obj.position)
		var dy:float=pos.y-obj.position.y
		if dx>margin or dy<-.48 or dy>2.15: continue
		var cost:=dx+absf(dy)*.35
		if cost<score:
			score=cost
			best=obj
	return best

static func supported_height(game,pos:Vector3)->bool:
	for obj in game.structures.get_children():
		if obj.structure_type not in UPPER or obj.state.hp<=0: continue
		var diff:float=pos.y-obj.position.y
		if flat(pos,obj.position)<=2.5 and diff>=-HEIGHT and diff<=2.05: return true
	return false

static func cover(game,pos:Vector3)->int:
	var enclosed:=0
	var ceiling:=false
	var level:=0.
	for obj in game.structures.get_children():
		if obj.state.hp<=0 or obj.structure_type not in UPPER: continue
		var delta:float=obj.position.y-pos.y
		if delta<1.35 or delta>HEIGHT+.45 or flat(pos,obj.position)>2.: continue
		if obj.structure_type=="stairs":
			var local:Vector3=obj.to_local(pos)
			if local.x>.3 and local.z> -1.: continue
		ceiling=true
		level=obj.position.y-HEIGHT
		var center:Vector3=obj.position-Vector3.UP*HEIGHT
		for edge in game.structures.get_children():
			if edge.structure_type not in ["panel","window","door"] or edge.state.hp<=0 or edge.state.get("open",false): continue
			if absf(edge.position.y-level)<.05 and absf(edge.position.distance_to(center)-2.)<.05: enclosed+=1
		break
	return 2 if enclosed==4 else (1 if ceiling else 0)

static func layout(game,p,kind:String,turn:int,d:Dictionary)->Dictionary:
	var pos:Vector3=p.position-p.basis.z*(3.1 if kind in ["base","atv"] else 2.1)
	var yaw:=turn*PI*.5
	var y:float=game.forest.valley.height(pos)
	var error:=""
	var group:Array=game.structures.get_children()
	if kind=="base":
		pos.x=snappedf(pos.x,4.)
		pos.z=snappedf(pos.z,4.)
		y=game.forest.valley.height(pos)+.13
		for other in group:
			if other.structure_type=="base" and flat(pos,other.position)<4.01:
				y=other.position.y
				break
		pos.y=y
		for x in [-1.95,0.,1.95]:
			for z in [-1.95,0.,1.95]:
				var rise:float=y-game.forest.valley.height(pos+Vector3(x,0,z))
				if rise<.02 or rise>.55: error="Daha düz bir alan seç"
		if not game.forest.clear_at(pos,2.58): error="Temel alanını temizle"
		for obj in group:
			if obj.structure_type=="base":
				if flat(pos,obj.position)<.1: error="Burada temel var"
				elif flat(pos,obj.position)<4.01 and absf(y-obj.position.y)>.05: error="Temel yüksekliği uyuşmuyor"
			elif flat(pos,obj.position)<2. and obj.structure_type not in EDGES: error="Alan dolu"
			elif obj.structure_type not in PARTS and flat(pos,obj.position)<3.: error="Başka bir yapı çok yakın"
	elif kind in STATIONS:
		pos.x=snappedf(pos.x,.5)
		pos.z=snappedf(pos.z,.5)
		var support=floor_at(game,pos)
		pos.y=game.forest.valley.height(pos)
		if support and kind=="atv": error="ATV için açık arazi seç"
		elif support:
			pos.y=support.position.y
			if flat(pos,support.position)>1.32: error="Döşemenin ortasına yaklaştır"
			if support.structure_type=="stairs" and support.to_local(pos).x>-.38: error="Merdiven boşluğu"
		elif game.forest.valley.normal_at(pos).y<.98 or not game.forest.clear_at(pos,1.15 if kind=="atv" else .76):
			error="Düz ve boş bir alan seç"
		for other in group:
			if other.structure_type in ["base","loft","stairs","roof"]: continue
			if other.position.distance_to(pos)<1.48: error="Yapı çok yakın"
	else:
		var support=floor_at(game,p.position,2.12)
		if not support: support=floor_at(game,pos,2.15)
		if not support:
			pos.y=y
			error="Önce bir temel kur veya döşemeye yaklaş"
		else:
			var center:Vector3=support.position
			if kind in EDGES:
				var aim:=pos-center
				if aim.x*aim.x+aim.z*aim.z<.16: aim=p.position-center
				yaw=snappedf(atan2(aim.x,aim.z),PI*.5)
				pos=center+Vector3.BACK.rotated(Vector3.UP,yaw)*2.
				for other in group:
					if other.structure_type in EDGES and other.position.distance_to(pos)<.18: error="Bu kenar dolu"
					if other.structure_type in STATIONS and other.position.distance_to(pos)<.74: error="Eşya engelliyor"
				for actor in game.players.get_children():
					var local:Vector3=(actor.position-pos).rotated(Vector3.UP,-yaw)
					if absf(local.x)<2.35 and absf(local.z)<.52 and local.y> -1.8 and local.y<HEIGHT: error="Oyuncu arada"
			else:
				pos=center+Vector3.UP*HEIGHT
				if kind!="roof" and support.structure_type!="base": error="En fazla iki kat"
				for other in group:
					if other.structure_type in UPPER and other.position.distance_to(pos)<.2: error="Üstü zaten kapalı"
					if kind=="stairs" and other.structure_type in STATIONS and flat(other.position,center)<2. and absf(other.position.y-center.y)<.2 and (other.position-center).rotated(Vector3.UP,-yaw).x>-.38: error="Merdiven yolu dolu"
				for actor in game.players.get_children():
					var local:Vector3=(actor.position-center).rotated(Vector3.UP,-yaw)
					if flat(local,Vector3.ZERO)>2.32: continue
					if local.y>.58 or (kind=="stairs" and local.x>-.06 and local.z> -1.5): error="Biraz yana çekil"
	if kind in STATIONS or kind=="base":
		var r:=2. if kind=="base" else .72
		for collection in [game.players,game.fires,game.tents]:
			var pad:=.38 if collection==game.players else (1.65 if collection==game.tents else .86)
			for obj in collection.get_children():
				if flat(obj.position,pos)<r+pad and absf(obj.position.y-pos.y)<2.: error="Alan dolu"
	if maxf(absf(pos.x),absf(pos.z))>game.limit-2.1 or pos.distance_to(p.position)>5.8: error="Biraz yaklaş"
	if group.size()>=160: error="Kamp yapı sınırına ulaştı"
	var item:Array=PARTS[kind]
	var occupied:=error in ["Burada temel var","Bu kenar dolu","Üstü zaten kapalı","Yapı çok yakın"]
	if error=="" and (d.wood<item[1] or d.stone<item[2]): error="Malzeme eksik"
	return {"pos":pos,"yaw":yaw,"error":error,"occupied":occupied}

static func price(kind:String)->String:
	var spec:Array=PARTS[kind]
	return "%d odun"%spec[1]+(" + %d taş"%spec[2] if spec[2]>0 else "")

static func can_remove(game,obj)->String:
	var kind:String=obj.structure_type
	if kind=="atv" and obj.get_meta("occupied",false): return "ATV kullanımda"
	if kind=="atv" and not obj.state.items.is_empty(): return "Önce bagajı boşalt"
	if obj.state.get("dry",-1.)>=0.: return "Önce askıyı boşalt"
	if kind in ["base","stairs","loft"]:
		for actor in game.players.get_children():
			var dy:float=actor.position.y-obj.position.y
			if flat(actor.position,obj.position)<2.35 and dy<2.2 and dy>(-HEIGHT+.1 if kind=="stairs" else -.5): return "Döşemede oyuncu var"
		for child in game.structures.get_children():
			if child==obj: continue
			var dy:float=child.position.y-obj.position.y
			if flat(child.position,obj.position)<=2.01 and dy>=-.05 and dy<=HEIGHT+.05: return "Önce bağlı parçaları sök"
	return ""

static func block(parent:Node3D,at:Vector3,span:Vector3,angle:=0.)->CollisionShape3D:
	if not parent is StaticBody3D: return null
	var collider:=CollisionShape3D.new()
	var shape:=BoxShape3D.new()
	shape.size=span
	collider.shape=shape
	collider.position=at
	collider.rotation.x=angle
	parent.add_child(collider)
	return collider

static func module(root:Node3D,kind:String,level:int):
	var timber:Color=[Color("96613e"),Color("b67d48"),Color("70422d"),Color("827f74")][level]
	var trim:=Color("4a3025")
	var metal:=Color("374246")
	var brass:=Color("da9b47")
	if kind=="base" or kind in UPPER:
		var depth:=.19 if kind!="base" else .31
		if kind!="base":
			for x in [-1.85,1.85]:
				for z in [-1.85,1.85]:
					S.box(root,Vector3(x,-HEIGHT*.5,z),Vector3(.16,HEIGHT,.16),trim)
					S.box(root,Vector3(x,-.31,z),Vector3(.19,.18,.19),metal)
		if kind=="roof":
			block(root,Vector3(0,-.04,0),Vector3(4,.15,4))
			for side in [-1,1]:
				for j in 8:
					var x:=.14+.28*j
					S.box(root,Vector3(side*x,1.04-x*.5,0),Vector3(.33,.115,4.32),Color("49332a").lightened(.03*(j%3))).rotation.z=-side*.464
				for z in [-2.11,2.11]:
					S.box(root,Vector3(side*1.1,.46,z),Vector3(2.6,.2,.16),timber).rotation.z=-side*.464
			for z in [-1.98,1.98]:
				for j in 5: S.box(root,Vector3(0,.1+.19*j,z),Vector3(3.84-.73*j,.19,.12),timber.lightened(.03*(j%2)))
			S.box(root,Vector3.UP*1.08,Vector3(.22,.19,4.43),trim)
			return
		var stair:=kind=="stairs"
		for j in 16:
			var short:=stair and j>=4
			S.box(root,Vector3(-.85 if short else 0,-.077,-1.875+j*.25),Vector3(2.3 if short else 4.,.15,.247),timber.lightened(.035*(j%4)))
		for x in [-1.88,1.88]:
			S.box(root,Vector3(x,-.18,0),Vector3(.21,.2,4.),trim)
			if kind=="base":
				for z in [-1.8,0.,1.8]: S.box(root,Vector3(x,-.35,z),Vector3(.25,.69,.25),trim)
		if kind=="base":
			for j in 4:
				var angle:=j*PI*.5
				var ramp:=S.box(root,Vector3(0,-.342,2.42).rotated(Vector3.UP,angle),Vector3(3.56,.093,1.14),trim)
				ramp.basis=Basis(Vector3.UP,angle)*Basis(Vector3.RIGHT,.64)
				var slope_shape:=block(root,ramp.position,ramp.mesh.size)
				if slope_shape: slope_shape.basis=ramp.basis
		if not stair:
			block(root,Vector3(0,-depth*.5,0),Vector3(4,depth,4))
			return
		block(root,Vector3(-.85,-depth*.5,0),Vector3(2.3,depth,4))
		block(root,Vector3(1.15,-depth*.5,-1.5),Vector3(1.7,depth,1.))
		var slope:=atan2(HEIGHT,2.1)
		var run:=Vector2(2.1,HEIGHT).length()
		block(root,Vector3(1.09,-HEIGHT*.5-.094,.05),Vector3(1.56,.16,run),slope)
		for j in 14:
			S.box(root,Vector3(1.09,-HEIGHT+(j+.5)*HEIGHT/14.-.06,1.025-j*.15),Vector3(1.56,.12,.168),timber.lightened(.05*(j%2)))
		for x in [.4,1.78]:
			S.box(root,Vector3(x,-HEIGHT*.5-.16,.05),Vector3(.12,.19,run),trim).rotation.x=slope
		return
	if kind in ["panel","door","window"]:
		K6Assets.mount(root,K6Assets.V6[kind],root is StaticBody3D,K6Assets.FIT)
		if kind=="door":
			var rail:=S.box(root,Vector3(.42,2.22,.13),Vector3(2.96,.082,.12),metal)
			rail.material_override=K6Assets.rail_material()
			for x in [-.98,.03,.94,1.82]:
				var clip:=S.box(root,Vector3(x,2.22,.135),Vector3(.047,.113,.142),metal)
				clip.material_override=rail.material_override
			var leaf:=Node3D.new()
			leaf.name="Leaf"
			root.add_child(leaf)
			var slab:=K6Assets.mount(leaf,"door_leaf",false)
			slab.position.z=.18
			var solid:=block(root,Vector3(0,1.07,.18),Vector3(1.5,2.14,.16))
			if solid: solid.name="Slide"
		return
	if kind in EDGES:
		var h:=1.04 if kind=="rail" else HEIGHT
		for side in [-1,1]:
			S.box(root,Vector3(side*1.9,h*.5,0),Vector3(.19,h,.21),trim)
			for y in [.22,h-.21]: S.box(root,Vector3(side*1.9,y,0),Vector3(.21,.11,.23),metal)
		S.box(root,Vector3(0,h-.07,0),Vector3(3.8,.14,.21),trim)
		if kind=="rail":
			for j in 11: S.box(root,Vector3((j-5)*.33,.5,0),Vector3(.094,1.,.11),timber)
			S.box(root,Vector3(0,.12,0),Vector3(3.84,.15,.15),trim)
		else:
			for j in 13:
				var y:=(j+.5)*.196
				var gap:=1.48 if kind=="door" and j<11 else 1.96 if kind=="window" and j>=5 and j<11 else 0.
				var tint:=timber.lightened(.029*(j%3))
				if gap==0.: S.box(root,Vector3(0,y,0),Vector3(3.76,.193,.144),tint)
				else:
					for side in [-1,1]: S.box(root,Vector3(side*(1.+gap*.25),y,0),Vector3(2.-gap*.5,.193,.144),tint)
		if kind=="door":
			for side in [-1,1]:
				block(root,Vector3(side*1.37,1.34,0),Vector3(1.26,HEIGHT,.19))
				S.box(root,Vector3(side*.78,1.1,0),Vector3(.12,2.2,.215),trim)
			block(root,Vector3(0,2.414,0),Vector3(1.48,.532,.19))
			S.box(root,Vector3(.42,2.22,.13),Vector3(2.96,.094,.12),metal)
			var leaf:=Node3D.new()
			leaf.name="Leaf"
			root.add_child(leaf)
			for j in 7: S.box(leaf,Vector3((j-3)*.21,1.07,.181),Vector3(.206,2.14,.094),timber.darkened(.13*(j%2)))
			for y in [.26,1.87]: S.box(leaf,Vector3(0,y,.18),Vector3(1.47,.12,.15),metal)
			S.box(leaf,Vector3(0,1.05,.18),Vector3(.095,2.07,.14),trim).rotation.z=-.66
			S.box(leaf,Vector3(-.51,1.,.18),Vector3(.075,.32,.28),brass)
			var solid:=block(root,Vector3(0,1.07,.18),Vector3(1.5,2.14,.16))
			if solid: solid.name="Slide"
		elif kind=="window":
			for side in [-1,1]:
				block(root,Vector3(side*1.49,1.34,0),Vector3(1.02,HEIGHT,.2))
				S.box(root,Vector3(side*.98,1.56,0),Vector3(.11,1.22,.2),trim)
			block(root,Vector3(0,.493,0),Vector3(1.96,.986,.2))
			block(root,Vector3(0,2.41,0),Vector3(1.96,.54,.2))
			S.box(root,Vector3(0,.98,0),Vector3(2.27,.1,.36),trim)
			S.box(root,Vector3(0,2.13,0),Vector3(2.16,.1,.2),trim)
		else: block(root,Vector3.UP*h*.5,Vector3(4,h,.2))
		return
	match kind:
		"rainbarrel":
			S.cone(root,Vector3.UP*.45,.43,.47,.9,timber)
			for y in [.12,.68,.91]: S.cone(root,Vector3.UP*y,.48,.48,.075,metal)
			S.cone(root,Vector3.UP*.956,.438,.438,.02,Color("3e929f")).name="Water"
			S.box(root,Vector3(0,.26,.51),Vector3(.089,.1,.22),brass)
		"rack":
			for x in [-.59,.59]:
				S.box(root,Vector3(x,.83,0),Vector3(.09,1.66,.09),timber)
				S.box(root,Vector3(x,.08,0),Vector3(.13,.16,.79),trim)
			S.box(root,Vector3(0,1.53,0),Vector3(1.43,.12,.13),trim)
			for j in 3:
				S.cone(root,Vector3((j-1)*.32,1.37,0),.018,.018,.35,brass)
				S.rock(root,Vector3((j-1)*.32,1.06,0),Vector3(.26,.58,.15),Color("a04130")).name="Meat%d"%j
		"generator":
			S.box(root,Vector3.UP*.4,Vector3(1.12,.76,.71),metal)
			S.box(root,Vector3.UP*.84,Vector3(1.22,.18,.74),Color("bf6325"))
			for j in 6: S.box(root,Vector3(-.44+j*.115,.38,.37),Vector3(.055,.42,.03),trim)
			S.box(root,Vector3(.39,.54,.38),Vector3(.14,.08,.04),brass).name="Power"
		"atv","snare","sensor","shock":
			preload("res://scripts/expedition.gd").model(root,kind)
		"battery","fuse":
			var tall:=kind=="fuse"
			if tall: S.box(root,Vector3.UP*.45,Vector3(.12,.9,.12),metal)
			var h:=1.08 if tall else .22
			S.box(root,Vector3.UP*h,Vector3(.59,.44,.4),metal if tall else Color("222a29"))
			S.box(root,Vector3(0,h,.208),Vector3(.51,.36,.03),Color("8c9489") if tall else brass)
			for side in [-1,1]:
				var tint:=Color("ad4326") if side==1 else trim
				if tall: S.box(root,Vector3(side*.114,h,.255),Vector3(.08,.17,.076),tint)
				else: S.cone(root,Vector3(side*.2,.469,0),.048,.048,.06,tint)
			S.box(root,Vector3(0,h+.135,.235),Vector3(.12,.032,.02),Color("51ffaf")).name="SignalLED"
		"cctv":
			S.cone(root,Vector3.UP*.1,.26,.18,.2,metal)
			S.cone(root,Vector3.UP*1.14,.06,.045,2.18,metal)
			S.box(root,Vector3(0,2.27,0),Vector3(.39,.305,.61),Color("b4b6a7"))
			S.box(root,Vector3(0,2.43,-.075),Vector3(.44,.055,.78),trim)
			S.cone(root,Vector3(0,2.27,-.344),.13,.13,.12,metal).rotation.x=PI*.5
			S.cone(root,Vector3(0,2.27,-.41),.09,.09,.018,Color("132733")).rotation.x=PI*.5
			S.box(root,Vector3(0,2.27,.313),Vector3(.28,.11,.026),brass)
			S.box(root,Vector3(.117,2.27,.333),Vector3(.04,.04,.02),Color("50ffc1")).name="SignalLED"
		"monitor":
			S.box(root,Vector3.UP*.77,Vector3(1.22,.1,.74),timber)
			for side in [-1,1]:
				S.box(root,Vector3(side*.52,.36,0),Vector3(.085,.72,.61),metal)
			S.box(root,Vector3(0,1.16,-.09),Vector3(1.08,.68,.39),metal)
			S.box(root,Vector3(0,1.17,.115),Vector3(.96,.54,.035),Color("071716")).name="Display"
			S.box(root,Vector3(.44,.866,.122),Vector3(.061,.021,.024),Color("50ffc1")).name="SignalLED"
			S.box(root,Vector3(0,.84,.254),Vector3(.72,.04,.17),trim)
			for j in 12: S.box(root,Vector3(-.31+.056*j,.87,.26),Vector3(.046,.022,.11),metal)
		"lamp":
			S.cone(root,Vector3.UP*.96,.084,.046,1.92,metal)
			S.cone(root,Vector3.UP*1.89,.186,.133,.4,Color("ffca65"),true).name="Bulb"
			S.cone(root,Vector3.UP*2.14,.31,.06,.18,metal)
			var light:=OmniLight3D.new()
			light.name="Light"
			light.position.y=1.87
			light.omni_range=8.5
			light.light_color=Color("ffce89")
			light.light_energy=3.
			light.distance_fade_enabled=true
			light.distance_fade_begin=24.
			root.add_child(light)
	var span:Vector3={"atv":Vector3(1.28,.95,1.89),"sensor":Vector3(.33,1.9,.33),"shock":Vector3(1.89,1.31,.145),"snare":Vector3(.85,.18,.66),"fuse":Vector3(.6,1.31,.45),"battery":Vector3(.6,.5,.43),"cctv":Vector3(.31,2.45,.34),"monitor":Vector3(1.21,1.5,.73),"rainbarrel":Vector3(.9,1,.9),"rack":Vector3(1.33,1.65,.4),"generator":Vector3(1.16,.92,.72),"lamp":Vector3(.28,2.2,.28)}[kind]
	block(root,Vector3.UP*span.y*.5,span)
