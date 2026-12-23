extends StaticBody3D
const K6Assets = preload("res://scripts/koz6_assets.gd")

const Build = preload("res://scripts/build_system.gd")
const Supply = preload("res://scripts/supply.gd")
const S = preload("res://scripts/shapes.gd")
const TIERS = ["twig","wood","log","stone"]
const LABELS = ["Dal","Kalas","Kütük","Taş"]
const COSTS = [["plank",2,"kalas"],["hard",3,"sert odun"],["stone",8,"taş"]]
const HEALTH = [60,120,200,340]
var structure_type := "tent"
var state := {"tier":"twig","hp":60,"max_hp":60}
var finish: Node3D

func _ready():
	set_meta("structure",structure_type)
	if structure_type in Build.PARTS:
		Build.module(self,structure_type,0)
		state.hp=60 if structure_type in Build.EDGES else 120
		state.max_hp=state.hp
		match structure_type:
			"door": state.open=false
			"rainbarrel": state.water=0.
			"rack": state.dry=-1.
			"atv": state.merge({"tank":240.,"items":{}})
			"snare": state.armed=true
			"sensor","shock": state.merge({"lit":false,"alert":false})
			"battery": state.merge({"charge":0.,"lit":false})
			"fuse": state.merge({"off":false,"lit":false})
			"generator": state.power=0.
			"lamp","cctv","monitor": state.lit=false
	elif structure_type == "chest":
		state.items = {}
		Supply.place(self)
	elif structure_type != "tent":
		if structure_type=="wall":
			K6Assets.mount(self,"wall_solid",false,Vector3(1,1.85/2.6,1))
		else:
			Build.model(self,structure_type)
		var size: Vector3 = Build.SIZES[structure_type]
		S.collider(self,Vector3.UP*size.y*.5,size)
	refresh_structure()
	_begin_visuals.call_deferred()

var _last_hp:=-1
var _last_tier:=""
var _char:=0.
var _skin:ShaderMaterial
var _flash:Tween
static var _weathering:Shader

func _visual_parts()->Array[MeshInstance3D]:
	var result:Array[MeshInstance3D]=[]
	for part in find_children("*","MeshInstance3D",true,false):
		if part.name in ["Water","Bulb","Power","Meat0","Meat1","Meat2","Ruins"]: continue
		if _is_fixture(part): continue
		result.append(part)
	return result

func _is_fixture(_part:MeshInstance3D)->bool:
	return false

func _begin_visuals():
	if not is_inside_tree(): return
	_sync_surface()
	if _last_hp<=0: return
	for preview in get_tree().get_nodes_in_group("local_build_preview"):
		if preview.consume_build(structure_type,position):
			_assemble(to_local(preview.builder_actor.global_position+Vector3.UP*1.15))
			break

func _assemble(eye:Vector3):
	var pieces:=_visual_parts()
	if pieces.is_empty(): return
	pieces.sort_custom(func(a,b): return a.global_position.y<b.global_position.y)
	var impacts:=create_tween()
	for stage in 3:
		var contact:=Vector3.ZERO
		var distance:=INF
		var first:=floori(stage*pieces.size()/3.)
		var stop:=maxi(first+1,floori((stage+1)*pieces.size()/3.))
		for i in range(first,stop):
			var part:=pieces[i]
			var bounds:=part.get_aabb()
			var local_eye:=part.to_local(to_global(eye))
			var hit:=to_local(part.to_global(local_eye.clamp(bounds.position,bounds.end)))
			if hit.distance_squared_to(eye)<distance:
				contact=hit
				distance=hit.distance_squared_to(eye)
			if pieces.size()<3:
				if stage==0:
					var size:=part.scale
					part.scale=size*Vector3(.08,.08,.08)
					var unfolding:=part.create_tween()
					unfolding.tween_property(part,"scale",size*Vector3(1,.08,.82),.2)
					unfolding.tween_property(part,"scale",size*Vector3(1,.64,1),.28)
					unfolding.tween_property(part,"scale",size,.28)
				elif i>0 and stage==2:
					var rest:=part.scale
					part.scale=rest*.015
					part.create_tween().tween_property(part,"scale",rest,.16).set_delay(.6)
				continue
			var full:=part.scale
			part.scale=full*.015
			var fit:=part.create_tween()
			fit.tween_property(part,"scale",full*1.025,.16).set_delay(.04+.28*stage).set_trans(Tween.TRANS_QUAD)
			fit.tween_property(part,"scale",full,.06)
		if distance<INF:
			impacts.parallel().tween_callback(_tap.bind(contact)).set_delay(.2+.28*stage)

func _tap(point:Vector3):
	if state.hp>0: _burst(point,5,false)

func _burst(point:Vector3,count:int,ember:bool):
	var debris:=CPUParticles3D.new()
	debris.emitting=false
	debris.one_shot=true
	debris.amount=count
	debris.explosiveness=.96
	debris.lifetime=1.05 if count>10 else .42
	debris.direction=Vector3.UP
	debris.spread=62.
	debris.initial_velocity_min=.65
	debris.initial_velocity_max=2.1 if count<=10 else 3.4
	debris.gravity=Vector3.UP*(.7 if ember else -9.8)
	debris.angular_velocity_max=540.
	debris.scale_amount_min=.4
	debris.scale_amount_max=1.
	var chip:=BoxMesh.new()
	var metal:=structure_type in ["lamp","generator"]
	chip.size=Vector3(.018,.033,.017) if ember else Vector3(.14,.061,.087) if state.tier=="stone" else Vector3(.22,.038,.07)
	if count<=10 and not ember: chip.size*=.23
	var tint:=StandardMaterial3D.new()
	tint.albedo_color=Color("ff7524") if ember else Color("626b72") if metal else Color("948e83") if state.tier=="stone" else Color("a87547")
	if ember: tint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	chip.material=tint
	debris.mesh=chip
	debris.position=point
	debris.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(debris)
	debris.finished.connect(debris.queue_free)
	debris.emitting=true

func _mark_fire():
	var game=get_node_or_null("../../../NetworkManager")
	if not game or not game.get("fires"): return
	for fire in game.fires.get_children():
		if position.distance_squared_to(fire.position)>9.: continue
		if fire.has_method("heat") and fire.heat()>0:
			_char=minf(1.,_char+.32)
			_burst(position.direction_to(fire.position)*.21+Vector3.UP*.29,8,true)
			break

func _sync_surface():
	var hp:int=state.hp
	if hp==_last_hp and state.tier==_last_tier: return
	var lived:=_last_hp>0
	var upgraded:bool=_last_hp>=0 and state.tier!=_last_tier
	var restored:bool=_last_hp>=0 and (hp>_last_hp or upgraded)
	if lived and hp<_last_hp:
		_mark_fire()
		if hp==0: _burst(Vector3.UP*.68,22,false)
	if restored: _char=0. if hp==state.max_hp else _char*.5
	_last_hp=hp
	_last_tier=state.tier
	if hp>=state.max_hp and not restored and not _skin: return
	if not _weathering:
		_weathering=Shader.new()
		_weathering.code="""shader_type spatial;
render_mode unshaded, depth_draw_never;
uniform float wear;
uniform float soot;
uniform int surface_type;
uniform float mend;
varying vec3 coord;
void vertex(){
	coord=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}
void fragment(){
	vec2 p=vec2(coord.x+coord.z*.89,coord.y+coord.z*.28);
	float grain=sin(91.0*p.x+sin(32.0*p.y))*sin(65.0*p.y);
	float fleck=sin(p.x*6.2+sin(p.y*11.0))*cos(p.y*5.3)+.18*grain;
	float line=abs(fract(p.y*6.0+.09*sin(p.x*4.0)+.024*grain)-.5);
	vec3 color=vec3(.065,.026,.009);
	float damage=step(line,wear*.18)*step(.66-wear,fleck);
	if(surface_type==1){
		float seam=abs(fract(2.7*p.x+.37*sin(9.0*p.y)+.083*sin(43.0*p.y)+.035*grain)-.5);
		damage=step(min(seam,line*1.9),wear*.093)*step(.38-wear,fleck);
		color=vec3(.024,.022,.02);
	}else if(surface_type==2){
		damage=smoothstep(1.13-wear,1.24-wear,fleck);
		color=vec3(.25,.062,.012)*(.75+.25*grain);
	}
	float ash=soot*smoothstep(-.36,.48,fleck);
	float band=mend*(.45+.55*cos(p.y*13.0));
	ALBEDO=mix(color,vec3(.005),ash);
	ALBEDO=mix(ALBEDO,vec3(.89,.58,.25),band);
	ALPHA=clamp(max(damage*.86,ash)+band*.5,0.,1.);
}"""
	if not _skin:
		_skin=ShaderMaterial.new()
		_skin.shader=_weathering
	_skin.set_shader_parameter("wear",clampf(1.-float(hp)/maxi(1,state.max_hp),0.,1.))
	_skin.set_shader_parameter("soot",_char)
	_skin.set_shader_parameter("surface_type",1 if state.tier=="stone" else 2 if structure_type in ["generator","lamp"] else 0)
	for part in _visual_parts(): part.material_overlay=_skin
	if _flash: _flash.kill()
	_skin.set_shader_parameter("mend",0.)
	if restored:
		_skin.set_shader_parameter("mend",1. if upgraded else .68)
		_flash=create_tween()
		_flash.tween_property(_skin,"shader_parameter/mend",0.,.66)
		if hp==state.max_hp: _flash.tween_callback(_clear_skin)

func _clear_skin():
	for part in _visual_parts():
		if part.material_overlay==_skin: part.material_overlay=null
	_skin=null

func refresh_structure():
	_refresh_model()
	if _last_hp>=0: _sync_surface()

func _refresh_model():
	# 128 etkileşim, 256 kurt, 512 oyuncu. Harabe tamir edilebilir.
	collision_layer = 128
	if state.hp > 0:
		collision_layer |= 256
		if structure_type != "tent": collision_layer |= 512
	if structure_type in Build.PARTS:
		refresh_module()
		return
	if structure_type != "tent": return
	if finish and finish.name == state.tier: return
	if finish: finish.free()
	finish = Node3D.new()
	finish.name = state.tier
	add_child(finish)
	var level := TIERS.find(state.tier)
	var tint: Color = [Color("967147"),Color("c18e56"),Color("694029"),Color("868787")][level]
	if structure_type == "tent":
		if level == 0: return
		for side in [-1,1]:
			S.box(finish,Vector3(side*.97,.32,0),Vector3(.16,.64,2.52),tint)
	else:
		Build.wall(finish,level,tint)

func upgrade_structure(bag: Dictionary) -> String:
	var level := TIERS.find(state.tier)
	if structure_type not in ["tent","wall"] and structure_type not in Build.EDGES: return "Yükseltme yok"
	if level >= COSTS.size(): return "Yükseltme yok"
	if state.hp <= 0: return "Önce tamir et"
	var cost: Array = COSTS[level]
	if bag.get(cost[0],0) < cost[1]: return "%d %s gerekiyor" % [cost[1],cost[2]]
	bag[cost[0]] -= cost[1]
	state.tier = TIERS[level+1]
	state.hp += HEALTH[level+1] - state.max_hp
	state.max_hp = HEALTH[level+1]
	refresh_structure()
	return "Yeni kademe · " + LABELS[level+1]

func repair_structure(data: Dictionary) -> String:
	if state.hp >= state.max_hp: return "Yapı sağlam"
	if data.wood < 1: return "1 odun gerekiyor"
	data.wood -= 1
	state.hp = mini(state.max_hp,state.hp+40)
	refresh_structure()
	return "Tamir edildi · %d/%d" % [state.hp,state.max_hp]

func damage_structure(amount: int):
	state.hp = maxi(0,state.hp-amount)
	if state.hp == 0: refresh_structure()
	elif _last_hp>=0: _sync_surface()

func structure_hint() -> String:
	var line := "%d/%d" % [state.hp,state.max_hp]
	if state.hp < state.max_hp: line += " [K] Tamir · 1 odun"
	if state.hp == 0: return "Hasarlı · " + line + (" · [G×2] Sök" if structure_type in Build.PARTS else "")
	if structure_type in Build.PARTS:
		line=Build.PARTS[structure_type][0]+" · "+line+" · [G×2] Sök"
		if structure_type in Build.EDGES:
			var tier:=TIERS.find(state.tier)
			if tier<COSTS.size(): line+="\n[U] %d %s"%[COSTS[tier][1],COSTS[tier][2]]
		match structure_type:
			"door": line+="    [E] "+("Kapat" if state.open else "Aç")
			"rainbarrel": line+="\n[E] Su al · %d/4"%floori(state.water)
			"rack": line+="\n"+("[E] Çiğ et as" if state.dry<0 else ("[E] Kuru eti al" if state.dry>=60 else "Kuruyor · %d sn"%ceili(60-state.dry)))
			"generator": line+="\n[E] Yakıt ekle · %d sn"%ceili(state.power)
			"lamp": line+="\n"+("Işık açık" if state.lit else "12 m içinde çalışan jeneratör gerekli")
		return line
	if structure_type in ["tent","wall"]:
		var level := TIERS.find(state.tier)
		line = LABELS[level] + " · " + line
		if level < COSTS.size(): line += " [U] %d %s" % [COSTS[level][1],COSTS[level][2]]
	else:
		line = str(Build.LABELS[structure_type]) + " · " + line
	if structure_type == "chest":
		var total := 0
		for n in state.items.values(): total += n
		line += " · %d adet\n[Sol tık/E] Aynılarını Aktar  [F] Birer koy  [G] Hepsini al" % total
	return line

var sliding:Tween
var shown_open:=false
var shown_tier:=-1
var broken:=false

var wire:MeshInstance3D
func refresh_module():
	if structure_type in ["lamp","fuse","cctv","monitor","battery","sensor","shock"]:
		var path:Array=state.get("link",[])
		if wire: wire.visible=not path.is_empty() and state.hp>0
		if not path.is_empty() and state.hp>0:
			var end:=to_local(get_parent().to_global(Vector3(path[0],path[1],path[2])))+Vector3.UP*.12
			var start:=Vector3.UP*.12
			if not wire:
				wire=preload("res://scripts/shapes.gd").box(self,start,Vector3(.031,.031,1.),Color("332925"))
			wire.position=(start+end)*.5
			wire.scale.z=maxf(.01,start.distance_to(end))
			if start.distance_to(end)>.01: wire.look_at(to_global(end),Vector3.RIGHT if absf(start.direction_to(end).y)>.99 else Vector3.UP)

	var ruined:bool=state.hp<=0
	if broken!=ruined:
		broken=ruined
		if has_node("K6Model"):
			$K6Model.visible=not ruined
			if structure_type=="panel":
				if ruined and not has_node("K6Damage"):
					K6Assets.mount(self,"wall_broken",false,K6Assets.FIT,"K6Damage")
				if has_node("K6Damage"): $K6Damage.visible=ruined
		for child in get_children():
			if child is MeshInstance3D or child.name=="Leaf": child.visible=not ruined
		if finish: finish.visible=not ruined
		if not has_node("Ruins"):
			S.box(self,Vector3.UP*.08,Vector3(1.15,.16,.29),Color("643c24")).name="Ruins"
		$Ruins.visible=ruined
	match structure_type:
		"door":
			if shown_open!=state.open:
				shown_open=state.open
				if sliding: sliding.kill()
				sliding=create_tween()
				sliding.tween_property($Leaf,"position:x",1.39 if shown_open else 0.,.28).set_trans(Tween.TRANS_SINE)
				$Slide.disabled=shown_open
		"atv","snare","sensor": preload("res://scripts/expedition.gd").refresh(self)
		"cctv","monitor","battery","fuse","shock": $SignalLED.visible=state.lit and not ruined
		"lamp":
			$Light.visible=state.lit and not ruined
			$Bulb.visible=$Light.visible
		"rainbarrel": $Water.visible=state.water>=.1 and not ruined
		"generator": $Power.visible=state.power>0. and not ruined
		"rack":
			for j in 3: get_node("Meat%d"%j).visible=state.dry>=0 and not ruined
	if structure_type not in Build.EDGES: return
	var tier:=TIERS.find(state.tier)
	if tier==shown_tier: return
	shown_tier=tier
	if finish: finish.free()
	finish=Node3D.new()
	add_child(finish)
	finish.visible=not ruined
	for j in tier:
		for side in [-1,1]:
			var h:=.99 if structure_type=="rail" else 2.62
			S.box(finish,Vector3(side*(1.73-j*.23),h*.5,0),Vector3(.19,h,.244),[Color("c78e5b"),Color("734324"),Color("858784")][j])

func operate(d:Dictionary,occupied:bool)->String:
	if state.hp<=0: return "Önce [K] ile tamir et"
	match structure_type:
		"door":
			if state.open and occupied: return "Kapı eşiği dolu"
			state.open=not state.open
			refresh_structure()
			return "Kapı açıldı" if state.open else "Kapı kapandı"
		"rainbarrel":
			if state.water<1.: return "Yağmurda açıkta su toplar"
			state.water-=1.
			d.bottle+=1
			return "+1 su"
		"rack":
			if state.dry>=60.:
				state.dry=-1.
				d.cooked+=1
				return "Kuru et hazır · [2] Ye"
			if state.dry>=0.: return "Açıkta yağmur yağarken kuruma durur"
			if d.raw<1: return "Çiğ et gerekli"
			d.raw-=1
			state.dry=0.
			return "Et asıldı · 60 sn"
		"snare":
			state.armed=true
			return "Kapan kuruldu"
		"fuse":
			state.off=not state.off
			return "Sigorta kapandı" if state.off else "Sigorta açıldı"
		"generator":
			if d.get("unlimited",false):
				state.power=480.
				return "Test gücü · 480 sn"
			if state.power>240.: return "Depo dolu"
			var kit:Dictionary=d.get("field_kit",{})
			if kit.get("fuel",0)>0:
				kit.fuel-=1
				if kit.fuel==0: kit.erase("fuel")
				state.power+=240.
			elif d.resin>0:
				d.resin-=1
				state.power+=60.
			else: return "1 yakıt veya 1 reçineli odun gerekiyor"
			return "Jeneratör çalışıyor · %d sn"%ceili(state.power)
	return ""

func station_tick(dt:float,wet:bool,group:Array):
	if state.hp<=0: return
	match structure_type:
		"rainbarrel":
			if wet: state.water=minf(4.,state.water+dt/22.)
		"rack":
			if not wet and state.dry>=0: state.dry=minf(60.,state.dry+dt)
		"generator": state.power=maxf(0.,state.power-dt)
		"lamp","cctv","monitor":
			state.lit=false
			for other in group:
				if other.structure_type=="generator" and other.state.hp>0 and other.state.power>0. and other.position.distance_squared_to(position)<=144.:
					state.lit=true
					break
	refresh_module()
