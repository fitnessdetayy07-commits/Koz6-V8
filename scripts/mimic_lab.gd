extends Node
const Den=preload("res://scripts/mimic_den.gd")
const S=preload("res://scripts/shapes.gd")
const Mimic=preload("res://scripts/mimic.gd")
const Mind=preload("res://scripts/mimic_mind.gd")
const Scenes=preload("res://scripts/mimic_scenes.gd")
const SHOWS:=[
	["change","Dönüşüm","İnsan duruşu, pençeler ve dört ayaklı saldırı."],
	["copy","Gecikmeli kopya","Başını çevir veya çömel. Kopya seni gecikmeli izler."],
	["beckon","Sahte davet","İki kez el eder ve önüne yem bırakır."],
	["hurt","Yaralı taklidi","Yardım isteyen kopyanın başına ve kollarına bak."],
	["sense","Görüş ve işitme","Çömel, koş veya arkasına geç. V ile düdük çal."],
	["noise","Ses tuzağı","Kırmızı işaretteki kazma sesini takip eder."],
	["weather","Tipide iz sürme","Çömelip uzaklaş. Kar, görüşü ve işitmeyi azaltır."],
	["flank","Pusu ve sahte kaçış","Günü ve kişiliği değiştir. Yaklaşınca yönünü izle."],
	["cut","Ön kesme","Sağa ve sola koş. Avcı ilerideki konumuna yönelir."],
	["fire","Ateş korkusu","Işık yanınca geri çekilir. Korku değeri yükselir."],
	["snow","Değişen izler","Yere bak. Bot izleri pençe izine dönüşür."],
	["tell","Düdükle teşhis","V ile düdük çal. Kopyanın gözleri parlayacak."],
	["reverse","Ters yürüyüş","Yüzünü çevirmeden geriye yürür."],
	["twins","İki kopya","İki aynı yüz başını farklı anlarda çevirir."],
	["seat","Dolu sandalye","Kampın davetsiz misafirini izle."],
	["sleeper","Sahte uyuyan","Yerdekinin başını izle."],
	["grave","Kendi mezarın","Yalnız hedefin gördüğü mezar taşı."],
	["knock","Üç vuruş","Tahta kapıdaki vuruşların ritmini dinle."],
	["blackout","Jeneratör kesintisi","Lamba söner. Gerçek jeneratörün yakıtı değişmez."],
	["veil","Sisteki figür","Silüet sisin içine çekilir ve kaybolur."],
	["memory","Rota hafızası","Aynı yolu birkaç kez yürü. Sık geçtiğin yerleri öğrenir."],
	["devices","Saha aletleri","F12 ile UV, termal, alarm, defter ve kamerayı dene."],
	["mine","Madenden gelen ses","Madencinin kazma ritmini dinle. Son vuruş gecikir."],
	["shadow","Beşinci gölge","Fenerin altında bedensiz bir insan gölgesi oluşur."],
	["mic_range","Sessiz Kal · Ses menzili","F6 ile konuş veya End ile fısıltı, konuşma ve bağırmayı sırayla dene."],
	["mic_wall","Sessiz Kal · Duvar","Pencere önünde konuş. Duvarın yanına geçip tekrar dene."],
	["mic_trap","Sessiz Kal · Pusu","Konuşup sessizce kenara çekil. Taklitçi son sesin geldiği noktaya koşar."],
	["mic_lure","Sessiz Kal · Sahte çağrı","Ses ver. Taklitçi izinli ve gözlem süresi dolmuş bir örnekle ya da düdükle yanıtlar."],
	["den","Taklitçinin üssü","Altı parça sırayla kurulur. Gerçek dünya değişmez."],
	["recall","Kalıcı hafıza","Aynı yoldan tekrar geç. F5 ile kaydet, kampı yeniden aç."],
	["dialog","Taklitçiyle konuş","F1 ile yaz veya konuş. Ses klonlama ayrı izin ister."]
]
var index:=0
var personality:=3
var era:=3
var tick:=0.
var age:=0.
var printed:=false
var scene:Node3D
var actor
var panel:Panel
var heading:Label
var description:Label
var trace:Label
var gauges:Label
var nav:Label
var info:Label
var front:=Vector3.FORWARD
var origin:=Vector3.ZERO
var center:=Vector3.ZERO
var lantern:OmniLight3D
var live:=false
var model:Node3D
var built:=0
var debug_line:=""
var running:=false
var learned:={}
var previous_cell:=Vector3i.MAX
var elapsed:=0.
@onready var g=get_parent()

func _ready():
	name="MimicLab"
	set_physics_process(false)

func allowed()->bool:
	return g.running and g.test_room and multiplayer.is_server() and g.stats.has(1)

func _input(event):
	if g.dialog.opened or not event is InputEventKey or not event.pressed or event.echo or not allowed(): return
	var key:int=event.physical_keycode if event.physical_keycode else event.keycode
	if key==KEY_F10 and running:
		close()
	elif g.ui.settings.visible or g.ui.crafting.visible or not g.session.get_local_player().movement_enabled:
		return
	elif key==KEY_F10:
		start()
	elif not running: return
	elif key in [KEY_LEFT,KEY_RIGHT,KEY_PAGEUP,KEY_PAGEDOWN]:
		index=posmod(index+(-1 if key in [KEY_LEFT,KEY_PAGEUP] else 1),SHOWS.size())
		start()
	elif key in [KEY_UP,KEY_DOWN]:
		era=posmod(era+(1 if key==KEY_UP else -1),Mind.DAYS.size())
		start()
	elif key==KEY_INSERT:
		for i in SHOWS.size():
			if SHOWS[i][0]=="mic_range": index=i
		start()
	elif key==KEY_END and voice_scene():
		selected_band=1+selected_band%3
		listen(selected_band)
	elif key==KEY_END:
		personality=(personality+1)%Mind.TYPES.size()
		start()
	elif key==KEY_HOME: start()
	else: return
	get_viewport().set_input_as_handled()

func build_panel():
	var ui=g.ui
	panel=ui.plate("MimicLab",18,112,331,183,Control.PRESET_TOP_LEFT)
	panel.add_theme_stylebox_override("panel",ui.skin(Color("0b171bf5"),Color("4c817a")))
	heading=ui.caption(panel,"",15,13,6,309,23,0,ui.GOLD)
	description=ui.caption(panel,"",13,13,30,304,39)
	description.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	info=ui.caption(panel,"",12,13,70,308,19,0,ui.MINT)
	trace=ui.caption(panel,"",13,13,90,308,21)
	gauges=ui.caption(panel,"",12,13,112,307,18,0,Color("f7be99"))
	nav=ui.caption(panel,"← → Sahne     ↑ ↓ Gün     End Kişilik",12,13,138,309,18,0,ui.MINT)
	ui.caption(panel,"Ins Ses    F1 Konuş    Home Yenile    F10 Çık",12,13,156,309,18,0,ui.MINT)

func clear_stage():
	if voice_preview:
		g.voice.stop_cue(voice_preview)
		voice_preview=0
	if g.voice.talking: g.voice.cancel()
	if is_instance_valid(actor):
		actor.active(false)
		actor.queue_free()
	actor=null
	if is_instance_valid(scene):
		scene.hide()
		scene.queue_free()
	scene=null

func close():
	if running:
		if g.dialog.opened: g.dialog.close()
		g.detector.select(0)
	running=false
	set_physics_process(false)
	clear_stage()
	if is_instance_valid(panel): panel.queue_free()
	panel=null

func seat(at:Vector3)->Vector3:
	return g.forest.valley.seat(at)

func start():
	if not allowed(): return
	clear_stage()
	if not is_instance_valid(panel): build_panel()
	running=true
	tick=0.
	age=0.
	elapsed=0.
	printed=false
	debug_line=""
	learned.clear()
	previous_cell=Vector3i.MAX
	var p=g.session.get_local_player()
	origin=p.position
	front=-p.global_basis.z
	front.y=0.
	front=front.normalized()
	center=seat(origin+front*3.65)
	var mode:String=SHOWS[index][0]
	if mode=="den": center=seat(origin+front*6.5)
	live=voice_scene() or mode in ["dialog","recall","den","sense","weather","flank","cut","tell","copy","memory","devices"]
	heading.text="%02d / %02d   %s"%[index+1,SHOWS.size(),SHOWS[index][1]]
	description.text=SHOWS[index][2]
	nav.text="← → Sahne     End Ses değiştir" if voice_scene() else "← → Sahne     ↑ ↓ Gün     End Kişilik"
	scene=Node3D.new()
	scene.name="LocalMimicStage"
	scene.set_meta("persistent",false)
	g.add_child(scene)
	scene.position=center
	scene.rotation.y=p.rotation.y
	for side in [-1,1]:
		var x:float=side*2.18
		S.cone(scene,Vector3(x,.53,0),.052,.042,1.06,Color("624534"))
		S.cone(scene,Vector3(x,1.12,0),.061,.061,.16,Color("87ffe3"),true)
		for z in [-1,0,1]:
			S.cone(scene,Vector3(x,.03,2.*z),.095,.085,.045,Color("74dacb"),true)
	lantern=OmniLight3D.new()
	scene.add_child(lantern)
	lantern.position=Vector3(0,2.65,1.35)
	lantern.light_color=Color("ffe0b4")
	lantern.omni_range=6.
	lantern.light_energy=2.8
	if mode=="weather":
		var flakes:=CPUParticles3D.new()
		flakes.amount=190
		flakes.lifetime=2.
		flakes.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX
		flakes.emission_box_extents=Vector3(3.2,.55,2.)
		flakes.position=Vector3(-1.5,3.3,0.)
		flakes.direction=Vector3(1,-1,0)
		flakes.initial_velocity_min=1.4
		flakes.initial_velocity_max=2.7
		flakes.gravity=Vector3(1,-1,0)
		var flake:=BoxMesh.new()
		flake.material=StandardMaterial3D.new()
		flake.size=Vector3(.018,.025,.018)
		flakes.mesh=flake
		scene.add_child(flakes)
	if mode in ["reverse","twins","seat","sleeper","grave","knock","blackout","veil","mine","shadow"]:
		var fx:=Node3D.new()
		scene.add_child(fx)
		if mode=="knock":
			for x in 7: S.box(scene,Vector3(.16*(x-3),1,0),Vector3(.15,2,.12),Color("735031"))
			S.rock(scene,Vector3(.39,1,.1),Vector3.ONE*.12,Color("ffd476"))
		if mode=="shadow":
			lantern.position=Vector3(0,.68,.4)
			lantern.light_color=Color("ff993e")
			S.cone(scene,Vector3.UP*.25,.19,.11,.48,Color("ffa959"),true)
		if mode=="blackout":
			S.box(scene,Vector3(0,.45,0),Vector3(1.2,.9,.7),Color("44515a"))
			for i in 5: S.box(scene,Vector3(.1,.21+i*.1,.36),Vector3(.62,.04,.03),Color("171817"))
			lantern.light_energy=4.
		Scenes.show_event(g,fx,mode,1)
	else:
		actor=Mimic.new()
		actor.lab_copy=true
		actor.demo=true
		actor.victim=1
		g.add_child(actor)
		actor.set_physics_process(false)
		actor.disguise(1)
		actor.active(true)
		actor.position=center
		actor.rotation.y=p.rotation.y+PI
		actor.begin_watch(origin)
		actor.mind.begin(g.session.world_seed,Mind.DAYS[era],1,origin,personality)
		actor.force_snow=mode in ["weather","snow"]
		if mode in ["beckon","hurt"]: actor.state=actor.LURE
		if mode=="hurt": actor.injured=true
		if mode=="beckon":
			actor.bait.position=seat(center-front*1.15)
			actor.bait.show()
		if mode in ["fire","noise"]:
			S.cone(scene,Vector3(1.5,.12,1.25),.3,.19,.23,Color("e85e3a"),true)
			if mode=="fire": lantern.position=Vector3(1.5,.85,1.25)
		if mode=="snow": actor.position=center-scene.basis.x*1.6
		if mode=="flank": actor.position=seat(origin+front*7.5)
		if mode=="den":
			model=Node3D.new()
			scene.add_child(model)
			model.position.y=.14
			built=0
			actor.position=seat(scene.to_global(Vector3(-2.55,0,1.6)))
		if voice_scene(): set_up_listening(mode)
		actor.last=actor.position
	set_physics_process(true)
	refresh()

func whistle():
	if not running or not is_instance_valid(actor): return
	actor.mind.sound(1,g.session.get_local_player().position,29.,"Düdük")
	actor.reveal=2.

func refresh():
	if voice_scene():
		listen_panel()
		return
	var mode:String=SHOWS[index][0]
	if not actor:
		info.text="SAHNE   /   Yerel korku olayı"
		trace.text="Tekrar   ·   %.1f sn"%maxf(0.,8.-age)
		gauges.text="Kayıt ve dünya durumu değişmez."
		return
	var m=actor.mind
	info.text="%s   /   %d. gün · %s · %s"%["CANLI" if live else "SAHNE",Mind.DAYS[era],Mind.STAGES[era],Mind.TYPES[personality]]
	trace.text=debug_line if debug_line!="" else m.cue+"   →   "+m.reason
	gauges.text="Korku %d    Öfke %d    Merak %d    Açlık %d"%[m.fear*100,m.anger*100,m.curiosity*100,m.hunger*100]
	if mode=="tell": trace.text="Düdük   →   Göz parlaması" if actor.reveal>0. else "V ile işaret ver"

func move_to(point:Vector3,dt:float,back:=false):
	var offset:Vector3=point-actor.position
	offset.y=0.
	if offset.length()<.001: return
	var facing:Vector3=-offset if back else offset
	actor.rotation.y=lerp_angle(actor.rotation.y,atan2(-facing.x,-facing.z),minf(1.,9.*dt))
	actor.position=seat(point)

func _physics_process(dt):
	if not allowed():
		close()
		return
	var p=g.session.get_local_player()
	panel.visible=p.movement_enabled
	if not panel.visible: return
	var mode:String=SHOWS[index][0]
	age+=dt
	tick+=dt
	if age>=8. and not live:
		start()
		return
	if tick>=.1:
		tick=0.
		refresh()
	if not actor:
		if mode=="blackout": lantern.light_energy=4. if age<1.35 or age>6. else 0.
		return
	var m=actor.mind
	m.clock+=dt
	var right:=scene.basis.x
	if voice_scene():
		run_listening(mode,dt)
		return
	match mode:
		"dialog":
			debug_line="F1   →   Özel konuşmayı aç"
		"recall":
			var h:Dictionary=g.echo.mind.profile(1)
			debug_line="Rota alanı %d   ·   İz %.1f"%[h.cells.size(),g.echo.mind.heat(1,p.position)]
			gauges.text="Ateş %d%%    Yalnızlık %d%%    Püskürtme %.1f"%[h.fire*100,h.alone*100,h.scares]
		"den":
			if built<Den.PARTS.size() and age>=.55+built*1.35:
				Den.preview(model,built)
				g.event_sound(scene,"axe",Vector3.UP,.75+built*.045)
				built+=1
			debug_line="İnşaat   %d / 6   ·   %s"%[built,g.Build.PARTS[Den.PARTS[maxi(0,built-1)]][0]]
			if built<6: actor.pose.get_node("Arm1").rotation.x=1.45+.9*sin(7.*age)
		"change":
			actor.state=actor.WATCH if age<1.8 else (actor.HUNT if age<4.6 else actor.FLEE)
			var rush:=smoothstep(1.8,4.6,age)-smoothstep(4.6,7.4,age)
			move_to(center-front*1.55*rush,dt,age>=4.6)
			debug_line="Gözetleme" if age<1.8 else ("Dönüşüm   →   Av" if age<4.6 else "Darbe   →   Geri çekilme")
		"memory":
			var cell:Vector3i=m.cell(p.position)
			m.observe(1,p.position,true,false)
			if cell!=previous_cell:
				previous_cell=cell
				if not learned.has(cell):
					if learned.size()>=32:
						var old=learned.keys()[0]
						learned[old].queue_free()
						learned.erase(old)
					var dot:=S.cone(scene,Vector3.ZERO,.16,.16,.04,Color("ffc160"),true)
					dot.global_position=seat(p.position)+Vector3.UP*.05
					learned[cell]=dot
				var score:float=m.heat(1,p.position)
				learned[cell].scale=Vector3.ONE*minf(3.,score)
				if score>1.5: m.target=learned[cell].global_position
			if m.target.distance_to(actor.position)>1. and m.heat(1,m.target)>1.5:
				move_to(actor.position.move_toward(m.target,dt*1.6),dt)
			debug_line="%d alan   ·   Buradaki iz gücü %.1f / 6"%[learned.size(),m.heat(1,p.position)]
		"devices":
			debug_line="F12   →   "+g.detector.NAMES[g.detector.mode]
		"snow":
			move_to(center+right*lerpf(-1.6,1.6,smoothstep(0.,3.5,age))-front*1.2,dt)
			debug_line="Karda kalan izler   ·   %d"%actor.footprints.size()
		"fire":
			if age>=1.5 and not printed:
				printed=true
				lantern.light_color=Color("ff6026")
				lantern.light_energy=6.
				actor.repel()
			if printed: move_to(center+Vector3(-1.4,0,-2.).rotated(Vector3.UP,scene.rotation.y)*smoothstep(1.5,4.,age),dt,true)
			debug_line="Ateşi bekliyor" if not printed else "Ateş   →   Geri çekilme"
		"copy","hurt","beckon":
			debug_line="Baş ve kol hareketleri   ·   0,58 sn gecikme" if mode=="copy" else ("Yaralı pozu" if mode=="hurt" else "Yem   →   Çift el işareti")
		"sense","noise","weather","flank","cut","tell":
			elapsed+=dt
			if mode=="noise" and not printed and age>1.:
				printed=true
				var source:=Vector3(1.5,.24,1.25)
				g.event_sound(scene,"axe",source,1.18)
				m.sound(1,scene.to_global(source),32.,"Kazma")
			if elapsed>=.1:
				m.sense(1,elapsed,actor.position,-actor.basis.z,p.position,mode!="noise" and actor.clear_line(p),
					p.is_crouching,0. if mode=="noise" else g.hearing.get(1,0.),mode=="weather","snow" if mode=="weather" else "")
				elapsed=0.
			actor.state=actor.HUNT if mode=="cut" else (actor.LURE if mode=="flank" and age>1.5 else actor.WATCH)
			var plan:Vector3=m.tactic(actor.position,dt,mode=="cut",actor.state==actor.LURE)
			if plan.is_zero_approx(): return
			var speed:=0.
			if mode in ["noise","flank","cut"]: speed=1.6
			if mode=="noise" and not printed: speed=0.
			if mode=="flank" and age<1.5: speed=.7
			if actor.position.distance_to(p.position)<2.2 and m.reason!="Sahte kaçış": speed=0.
			if speed>0.: move_to(actor.position+plan*speed*dt,dt,m.reason=="Sahte kaçış")
			else: actor.rotation.y=lerp_angle(actor.rotation.y,atan2(-plan.x,-plan.z),minf(1.,dt*4.))

const LISTEN_TESTS:=["mic_range","mic_wall","mic_trap","mic_lure"]
const LAB_WALL:=1<<29
var test_band:=0
var selected_band:=0
var sound_at:=Vector3.ZERO
var heard:=false
var reaction:=-1.
var shown_range:=0.
var test_wall:=false
var rings:MeshInstance3D
var response:=""
var voice_preview:=0
var signal_label:Label3D

func voice_scene()->bool:
	return running and SHOWS[index][0] in LISTEN_TESTS

func set_up_listening(mode:String):
	test_band=0
	selected_band=0
	heard=false
	reaction=-1.
	response=""
	shown_range=0.
	test_wall=false
	actor.position=seat(origin+front*9.5-scene.basis.x*.9)
	for side in [-.9,-.55,.0,.55,.9]:
		var spot:=seat(origin+front*9.5+scene.basis.x*side)
		if not g.forest.clear_at(spot,.6): continue
		if not g.quiet.blocked(g.session.get_local_player(),spot):
			actor.position=spot
			break
	signal_label=Label3D.new()
	signal_label.text="DİNLİYOR"
	signal_label.font_size=35
	signal_label.pixel_size=.005
	signal_label.outline_size=10
	signal_label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	signal_label.no_depth_test=true
	signal_label.modulate=Color("7adfc6")
	signal_label.position=Vector3.UP*2.62
	actor.add_child(signal_label)
	actor.rotation.y=g.session.get_local_player().rotation.y
	lantern.global_position=actor.position+Vector3.UP*2.5-front
	lantern.omni_range=8.
	for j in range(1,8):
		var color:=Color("60dad0") if j<=3 else Color("f5b663")
		for side in [-1.,1.]:
			var mark:=S.cone(scene,Vector3.ZERO,.075,.075,.15,color,true)
			mark.global_position=seat(origin+front*(2.*j)+scene.basis.x*side*1.52)+Vector3.UP*.08
	if mode=="mic_wall":
		# Dedicated ray-only layer. It cannot obstruct a player or change a base.
		var barrier:=StaticBody3D.new()
		barrier.collision_layer=LAB_WALL
		barrier.collision_mask=0
		scene.add_child(barrier)
		barrier.global_position=seat(origin+front*5.8)
		S.collider(barrier,Vector3.UP*1.15,Vector3(4.,2.3,.16))
		for x in 13:
			var px:=(x-6)*.30
			S.box(barrier,Vector3(px,.37,0),Vector3(.284,.74,.14),Color("744d34").lightened(.027*(x%3)))
			if absf(px)>1.1: S.box(barrier,Vector3(px,1.44,0),Vector3(.284,1.4,.14),Color("805537"))
		S.box(barrier,Vector3(0,2.18,0),Vector3(3.96,.19,.19),Color("453125"))
		S.box(barrier,Vector3(0,.74,.06),Vector3(3.94,.11,.2),Color("443025"))
		for side in [-1.,1.]:
			S.box(barrier,Vector3(1.07*side,1.44,.055),Vector3(.09,1.43,.18),Color("543728"))
			for y in [.74,2.18]:
				S.rock(barrier,Vector3(1.07*side,y,.16),Vector3(.06,.06,.04),Color("9f9787"))
		var pane:=S.box(barrier,Vector3(0,1.44,0),Vector3(2.14,1.36,.05),Color("98d5dc"))
		var glass:=StandardMaterial3D.new()
		glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		glass.albedo_color=Color("81dbe331")
		pane.material_override=glass
	rings=MeshInstance3D.new()
	scene.add_child(rings)
	rings.mesh=ImmediateMesh.new()
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo=true
	rings.material_override=mat
	rings.top_level=true

func listen(band:int):
	if not voice_scene() or not is_instance_valid(actor) or band<1 or band>3: return
	if band==test_band and age-elapsed<.14: return
	elapsed=age
	test_band=band
	sound_at=g.session.get_local_player().global_position
	var q:=PhysicsRayQueryParameters3D.create(sound_at+Vector3.UP*1.2,actor.position+Vector3.UP*1.2,LAB_WALL)
	test_wall=SHOWS[index][0]=="mic_wall" and not actor.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	shown_range=g.quiet.reach(band,test_wall)
	heard=actor.position.distance_to(sound_at)<=shown_range
	if heard and reaction<0.:
		reaction=0.
		actor.heard_at=sound_at
		actor.ambush_goal=seat(g.quiet.flank(actor.position,sound_at,actor.mind.side))
		actor.reveal=.6
	if heard:
		actor.mind.sound(1,sound_at,shown_range,g.quiet.LABELS[band])
		if SHOWS[index][0] in ["mic_range","mic_wall"]: actor.heard_at=sound_at
	lantern.light_color=Color("ff7657") if heard else Color("7adfc6")
	signal_label.text="DUYDU" if heard else "DUYMADI"
	signal_label.modulate=lantern.light_color

func show_wave():
	if not is_instance_valid(rings): return
	var mesh:=rings.mesh as ImmediateMesh
	mesh.clear_surfaces()
	if test_band==0 or age-elapsed>1.7: return
	var r:=minf(shown_range,1.+fmod(age*14.,maxf(1.,shown_range)))
	mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	mesh.surface_set_color(Color("ff845a") if heard else Color("72ece3"))
	for j in 65:
		var pos:=sound_at+Vector3(r,0,0).rotated(Vector3.UP,TAU*j/64.)
		mesh.surface_add_vertex(seat(pos)+Vector3.UP*.17)
	mesh.surface_end()

func preview_reply():
	for id in g.stats:
		if g.voice.can_imitate(id):
			g.voice.playback(actor.position+Vector3.UP*1.45,g.voice.clips[id],id)
			voice_preview=id
			response="İzinli örnek"
			return
	g.sound.whistle(actor.position+Vector3.UP*1.45)
	response="Örnek yok · Düdük"

func run_listening(mode:String,dt:float):
	if tick==0.: show_wave()
	if reaction<0.: return
	reaction+=dt
	if reaction>2.6: signal_label.hide()
	var source:Vector3=actor.heard_at
	if reaction<.85:
		actor.rotation.y=lerp_angle(actor.rotation.y,atan2(actor.position.x-source.x,actor.position.z-source.z),minf(dt*6.,1.))
		return
	if mode in ["mic_trap","mic_lure"]:
		if reaction<2.6:
			move_to(actor.position.move_toward(actor.ambush_goal,dt*2.15),dt)
		elif not printed:
			printed=true
			actor.state=actor.LURE
			actor.injured=true
			actor.bait.position=seat(actor.position-front)
			actor.bait.show()
			if mode=="mic_lure": preview_reply()
			else: g.event_sound(scene,"tent_steps",scene.to_local(actor.position),.76)
		elif mode=="mic_trap" and reaction>4.25:
			actor.state=actor.HUNT
			if actor.position.distance_to(source)>1.9:
				move_to(actor.position.move_toward(source,dt*4.5),dt)
		else:
			actor.rotation.y=lerp_angle(actor.rotation.y,atan2(actor.position.x-source.x,actor.position.z-source.z),minf(dt*6.,1.))
	elif actor.position.distance_to(source)>(6.1 if test_wall else 2.):
		move_to(actor.position.move_toward(source,dt*1.9),dt)

func listen_panel():
	info.text="YEREL   •   F6 mikrofon   /   End örnek ses"
	trace.text="Sesi bekliyor…   •   Başlangıç 9,5 m"
	gauges.text="Fısıltı 6 m   ·   Normal 21 m   ·   Bağırma 42 m"
	if test_band==0: return
	trace.text="%s  ·  %.1f m  ·  %s"%[g.quiet.LABELS[test_band],shown_range,"Duvar" if test_wall else "Açık alan"]
	var outcome:="Duyulmadı" if reaction<0. else ("Dinliyor" if reaction<.85 else "Son sese yöneldi")
	if reaction>=.85 and SHOWS[index][0] in ["mic_trap","mic_lure"]:
		outcome="Yana geçti" if not printed else ("Pusu!" if actor.state==actor.HUNT else response if response!="" else "Yem bıraktı")
	gauges.text=outcome+"   ·   Home yeniden başlat"
