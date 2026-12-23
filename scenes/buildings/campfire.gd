extends Node3D
const K6Assets = preload("res://scripts/koz6_assets.gd")
const S = preload("res://scripts/shapes.gd")
const Art=preload("res://scripts/models.gd")
var sparks := []
@onready var sky = get_node_or_null("../../Forest/Sky")
var flame_materials: Array[ShaderMaterial] = []
var drift := Vector3.ZERO
var wind_tick := 0.0
var last_fuel := ""
var canopy := Node3D.new()
var previous_stage:=-1
var trout:Node3D
var t := 0.0
static var smoke_surface: ShaderMaterial

func _ready():
	add_child(canopy)
	for side in [-1,1]:
		S.box(canopy,Vector3(side*.96,1.18,0),Vector3(.1,2.36,.1),Color("734724"))
	S.box(canopy,Vector3(0,2.38,0),Vector3(2.3,.11,2.15),Color("8e623b")).rotation.x=.12
	var target := StaticBody3D.new()
	add_child(target)
	target.collision_layer=128
	target.set_meta("action","cook")
	S.collider(target,Vector3.UP*0.41,Vector3(1.4,0.82,1.4))
	var fx := GPUParticles3D.new()
	fx.amount=31
	fx.local_coords=false
	fx.visibility_aabb=AABB(Vector3(-5,-1,-5),Vector3(10,6,10))
	fx.position=Vector3(-.072,1.047,-.211)
	fx.lifetime=1.75
	var process_mat := ParticleProcessMaterial.new()
	process_mat.direction=Vector3.UP
	process_mat.spread=19
	process_mat.gravity=Vector3(0.15,0.48,0)
	process_mat.initial_velocity_min=0.49
	process_mat.initial_velocity_max=1.19
	process_mat.scale_min=0.36
	process_mat.scale_max=1.15
	fx.process_material=process_mat
	var puff:=QuadMesh.new()
	puff.size=Vector2(.76,.88)
	if not smoke_surface:
		smoke_surface=ShaderMaterial.new()
		smoke_surface.shader=preload("res://shaders/woodsmoke.gdshader")
		smoke_surface.set_shader_parameter("smoke_noise",preload("res://scripts/world_visuals.gd").surface_noise(548,.021))
	puff.material=smoke_surface
	fx.draw_pass_1=puff
	fx.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fx)
	smoke=fx
	coals=Node3D.new()
	add_child(coals)
	ash_mesh=Art.part(self,"Ash")
	K6Assets.mount(target,"stove_camp",false)
	coals.scale=Vector3(.28,.42,.28)
	coals.position.y=.16
	$Flames.scale=Vector3(.29,.38,.29)
	$Flames.position=Vector3(0,.24,.15)
	steak=Art.part(self,"Raw",Vector3.UP*.748)
	for i in 11:
		sparks.append(S.cone(coals,Vector3.ZERO,0.007,0.002,0.034,Color("ffd487"),true))
	for i in 7:
		var tongue:=MeshInstance3D.new()
		var volume:=CylinderMesh.new()
		volume.top_radius=.008
		volume.bottom_radius=.245 if i==6 else .17
		volume.height=1.19 if i==6 else .68+.29*absf(sin(i*1.41))
		volume.radial_segments=10
		volume.rings=8
		var flame:=ShaderMaterial.new()
		flame.shader=preload("res://shaders/fire.gdshader")
		flame.set_shader_parameter("seed",i*3.71)
		flame_materials.append(flame)
		volume.material=flame
		tongue.mesh=volume
		tongue.position=Vector3(.0 if i==6 else .234,.132+.5*volume.height,0).rotated(Vector3.UP,i*TAU/6)
		tongue.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		$Flames.add_child(tongue)

func update_airflow():
	var wind: Vector2 = sky.get_wind_vec() if sky else Vector2.ZERO
	var gust: float = sky.gust_amp if sky else 0.0
	var moisture: float = sky.rain_strength if sky else 0.0
	if canopy.visible:
		moisture=0.0
		wind*=.55
		gust*=.55
	drift=global_basis.inverse()*Vector3(wind.x,0,wind.y)
	var process_mat:=smoke.process_material as ParticleProcessMaterial
	var damp := 1.0 if state.kind=="wet" else clampf(moisture,0.0,1.0)
	process_mat.direction=(Vector3.UP+drift*lerpf(.32,.46,damp)).normalized()
	process_mat.gravity=Vector3.UP*.48+drift*(.56+.24*gust)
	var density: float=FUEL[state.kind][3]
	smoke.amount_ratio=lerpf(density,1.0,damp*.48)
	for mat in flame_materials:
		mat.set_shader_parameter("wind_vec",Vector2(drift.x,drift.z))
		mat.set_shader_parameter("gust_amp",gust)

func _process(delta):
	canopy.visible=state.get("covered",false)
	var live:bool=state.left>0
	$Glow.visible=live
	$Flames.visible=live
	coals.visible=live
	ash_mesh.visible=state.ash>0
	var current:=stage()
	var visual:int=current+(4 if state.get("fish",false) else 0)
	if previous_stage!=visual:
		previous_stage=visual
		if trout:
			trout.queue_free()
			trout=null
		steak.visible=current>0 and visual<4
		if steak.visible: steak.mesh=Art.geometry(["Raw","Roast","Burnt"][current-1])
		elif current>0:
			trout=Art.trout(self,current>=2)
			trout.position=steak.position
			trout.rotation.x=PI*.5
			if current==3:
				for mesh in trout.get_children():
					mesh.material_override=mesh.material_override.duplicate()
					mesh.material_override.albedo_color=Color("301d10")
	smoke.emitting=live
	if not live:
		wind_tick=0.0
		return
	wind_tick-=delta
	if wind_tick<=0 or last_fuel!=state.kind:
		last_fuel=state.kind
		wind_tick=.1
		update_airflow()
	$Glow.omni_range=4.0+FUEL[state.kind][2]
	t += delta
	for i in sparks.size():
		var k := fposmod(t*(0.51+0.033*i)+i*0.31,1.0)
		sparks[i].position = Vector3(sin(i*3+t*4)*0.21,0.54+k*1.46,cos(i+t*3)*0.19)+drift*.32*k*k
		sparks[i].scale = Vector3.ONE*sin(PI*k)
		sparks[i].rotation.z=sin(i+t*4.)*.6
	var wave := sin(t*12.0)*0.10 + sin(t*21.0)*0.06 + .039*sin(t*7.3+sin(t*17.))
	$Flames.scale.y = .29 + heat()*.025 + wave*.42
	$Glow.light_energy = FUEL[state.kind][2]*(.97+wave)
	$Glow.position=Vector3(.049*sin(t*4.1),.74+.13*wave,.041*cos(t*6.3))
	$Glow.light_color=Color("ff8b38").lerp(Color("ffca7f"),clampf(.33+wave+heat()*.04,0.,1.))

# Süre, ısı, ışık, duman, pişirme hızı
const FUEL = {
	"wood":[18.0,4.0,3.5,0.22,1.0],
	"wet":[48.0,1.2,1.7,1.0,0.55],
	"resin":[65.0,8.0,7.5,0.36,1.6]
}
const NAMES={"wood":"Kuru dal","wet":"Yaş odun","resin":"Reçineli odun"}
var state := {"kind":"wood","left":40.0,"ash":0,"meat":-1.0}
var steak:MeshInstance3D
var smoke:GPUParticles3D
var ash_mesh:MeshInstance3D
var coals:Node3D

func heat() -> float:
	return FUEL[state.kind][1] if state.left>0 else 0.0

func advance(dt:float, raining := false):
	var rate := 1.5 if raining and not state.get("covered",false) else 1.0
	if state.left<=0: return
	if state.meat>=0:
		state.meat=minf(18,state.meat+minf(dt,state.left/rate)*FUEL[state.kind][4])
	state.left=maxf(0,state.left-dt*rate)
	if state.left==0: state.ash+=2

func stage() -> int:
	if state.meat<0: return 0
	if state.meat<8: return 1
	return 2 if state.meat<18 else 3

func meal_prompt(d:Dictionary)->String:
	var food:String=["[E] Et koy","[E] Çiğ al","[E] Tam kıvamında!","[E] Yanmış eti al"][stage()]
	if stage()==0 and d.get("fish",0)>0: food="[E] Alabalık koy"
	if stage() in [1,2]:
		food+=" · %d sn"%ceili(((8 if stage()==1 else 18)-state.meat)/FUEL[state.kind][4]) if state.left>0 else " · Bekliyor"
	return food

func prompt(d:Dictionary) -> String:
	var line:String="%s · %d sn"%[NAMES[state.kind],ceili(state.left)] if state.left>0 else ("Söndü · [R] Kül al ×%d"%state.ash if state.ash>0 else "Yakıt ekle")
	var food:=meal_prompt(d)
	line += " · Sundurmalı" if state.get("covered",false) else " · [N] Sundurma (3 odun)"
	if d.get("field_kit",{}).get("fuel",0)>0: food+=" · [O] Yakıt +90 sn"
	return line+"   |   "+food+"\n[F] Dal %d   [G] Yaş %d   [T] Reçineli %d   [Y] Taş ısıt"%[d.wood,d.wet,d.resin]

func interact(key:String,d:Dictionary) -> String:
	if key=="fuel":
		var kit:Dictionary=d.get("field_kit",{})
		if kit.get("fuel",0)<1: return "Saha çantasında yakıt yok."
		if state.ash>0: return "Önce [R] ile külü topla."
		if state.left>90.: return "Ocak dolu."
		kit.fuel-=1
		if kit.fuel==0: kit.erase("fuel")
		state.kind="resin"
		state.left+=90.
		return "Yakıt eklendi · +90 sn"
	if key=="canopy":
		if state.get("covered",false): return "Sundurma zaten var"
		if d.wood<3: return "3 odun gerekiyor"
		d.wood-=3
		state.covered=true
		return "Ateş yağmurdan korunuyor."
	if FUEL.has(key):
		if d[key]<1: return NAMES[key]+" yok."
		if state.ash>0: return "Önce [R] ile külü topla."
		if state.left>90: return "Ocak dolu."
		d[key]-=1
		state.kind=key
		state.left+=FUEL[key][0]
		return NAMES[key]+" eklendi."
	if key=="ash":
		if state.ash==0: return "Ateş söndüğünde kül topla."
		d.ash+=state.ash
		state.ash=0
		return "Kül toplandı."
	if key=="stone":
		if heat()==0: return "Önce ateşi yak."
		if d.hot<=0:
			if d.flat<1: return "Kaya kırarak düz taş bul."
			d.flat-=1
		d.hot=120.0
		return "Çantada sıcak taş · 120 sn"
	if key=="cook":
		match stage():
			0:
				if heat()==0: return "Önce ateşi yak."
				if d.get("fish",0)>0:
					d.fish-=1
					state.fish=true
					state.meat=0.
					return "Alabalık ızgarada."
				if d.raw<1: return "Çiğ et veya alabalık gerekiyor."
				d.raw-=1
				state.meat=0.0
				return "Et ızgarada."
			1:
				if state.get("fish",false): d.fish+=1
				else: d.raw+=1
			2:
				if state.get("fish",false): d.grilled+=1
				else: d.cooked+=1
			3: d.burnt+=1
		var msg:String=["","Çiğ et geri alındı.","Tam kıvamında! [2] ile ye.","Et yandı. [6] ile ye."][stage()]
		if state.erase("fish"): msg=["","Alabalık geri alındı.","Izgara alabalık hazır · [2]","Alabalık yandı."][stage()]
		state.meat=-1.0
		return msg
	return ""
