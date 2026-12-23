extends Node
const S=preload("res://scripts/shapes.gd")
const NAMES:=["Kapalı","UV ışığı","Termal tarama","Hareket alarmı","Saha defteri","Güvenlik kamerası"]
var mode:=0
var panel:Panel
var line:Label
var feed:SubViewport
var probe:SpotLight3D
var alarm:Node3D
var timer:=0.
var triggered:=false
var logbook:PackedStringArray=[]
var painted:Array[MeshInstance3D]=[]
var cold:=StandardMaterial3D.new()
var warm:=StandardMaterial3D.new()
var track:=StandardMaterial3D.new()
@onready var g=get_parent()

func _ready():
	name="MimicDetector"
	for mat in [cold,warm,track]:
		mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	cold.albedo_color=Color("47caffbf")
	warm.albedo_color=Color("ff813ead")
	track.albedo_color=Color("bda4fff2")
	set_physics_process(false)

func _input(event):
	if not event is InputEventKey or not event.pressed or event.echo: return
	if watching and g.running and g.session.get_local_player().movement_enabled and not g.ui.settings.visible and not g.ui.crafting.visible:
		match event.keycode:
			KEY_LEFT,KEY_RIGHT: switch_camera(1 if event.keycode==KEY_RIGHT else -1)
			KEY_UP: infrared.visible=not infrared.visible
			KEY_DOWN:
				if replaying: live()
				elif frames.size()>1: start_replay(false)
				else: g.feedback("Kayıt hazırlanıyor")
			_: 
				if KEY_F12 not in [event.keycode,event.physical_keycode]: return
		if event.keycode in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]:
			get_viewport().set_input_as_handled()
			return
	if KEY_F12 not in [event.keycode,event.physical_keycode] or not g.running: return
	if g.ui.settings.visible or g.ui.crafting.visible or not g.session.get_local_player().movement_enabled: return
	select((mode+1)%NAMES.size())
	get_viewport().set_input_as_handled()

func clean():
	for piece in painted:
		if is_instance_valid(piece) and piece.material_overlay in [cold,warm,track]:
			piece.material_overlay=null
	painted.clear()

func select(value:int):
	stop_watch()
	clean()
	if is_instance_valid(feed):
		feed.render_target_update_mode=SubViewport.UPDATE_DISABLED
		feed.queue_free()
	feed=null
	if is_instance_valid(probe): probe.queue_free()
	if is_instance_valid(alarm): alarm.queue_free()
	if is_instance_valid(panel): panel.queue_free()
	mode=value
	timer=0.
	triggered=false
	set_physics_process(mode!=0)
	if mode==0: return
	var ui=g.ui
	if mode==5:
		panel=ui.plate("CampCamera",-282,164,262,195,Control.PRESET_TOP_RIGHT)
		ui.caption(panel,"F12   /   Sabit kamera   ·   Canlı",12,9,4,244,19,1,ui.MINT)
		line=ui.caption(panel,"",12,9,168,244,20,1)
		feed=SubViewport.new()
		feed.size=Vector2i(320,180)
		feed.world_3d=g.session.get_local_player().get_world_3d()
		feed.render_target_update_mode=SubViewport.UPDATE_ONCE
		feed.audio_listener_enable_3d=false
		add_child(feed)
		var camera:=Camera3D.new()
		feed.add_child(camera)
		var p=g.session.get_local_player()
		camera.global_position=p.global_position+p.global_basis.x*1.6+Vector3.UP*2.6
		camera.look_at(p.global_position-p.global_basis.z*4.+Vector3.UP)
		camera.current=true
		var monitor:=TextureRect.new()
		monitor.texture=feed.get_texture()
		monitor.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		ui.place(monitor,panel,7,25,248,139)
		return
	panel=ui.plate("Detector",-174,137,348,54,Control.PRESET_CENTER_TOP)
	ui.caption(panel,"F12    /    "+NAMES[mode],13,8,4,332,20,1,ui.MINT)
	line=ui.caption(panel,"",12,6,25,336,23,1)
	var p=g.session.get_local_player()
	if mode==1:
		probe=SpotLight3D.new()
		p.camera.add_child(probe)
		probe.light_color=Color("9062ff")
		probe.light_energy=4.2
		probe.spot_range=11.
		probe.spot_angle=26.
	elif mode==3:
		alarm=Node3D.new()
		g.add_child(alarm)
		alarm.position=p.position-p.basis.z*1.3
		alarm.set_meta("persistent",false)
		S.cone(alarm,Vector3.UP*.29,.049,.035,.58,Color("4c5356"))
		S.cone(alarm,Vector3.UP*.61,.075,.075,.08,Color("f88343"),true)
	elif mode==4:
		line.text="Bulgu yok · UV ışığıyla izleri incele." if logbook.is_empty() else "  •  ".join(logbook)

func note(entry:String):
	if not logbook.has(entry): logbook.append(entry)

func paint(parent:Node,mat:Material):
	for child in parent.get_children():
		if child is MeshInstance3D and child.material_overlay==null:
			child.material_overlay=mat
			painted.append(child)
		paint(child,mat)

func in_cone(camera:Camera3D,at:Vector3,distance:float,cosine:float)->bool:
	var ray:=at-camera.global_position
	return ray.length()<=distance and ray.normalized().dot(-camera.global_basis.z)>cosine

func _physics_process(dt):
	if not g.running:
		select(0)
		return
	timer-=dt
	if timer>0.: return
	timer=.18
	clean()
	var p=g.session.get_local_player()
	panel.visible=p.movement_enabled
	if mode==4: return
	var e=g.mimic_lab.actor if g.mimic_lab.running else g.echo
	var active:bool=is_instance_valid(e) and e.visible
	if mode==5:
		if watching:
			timer=.10
			update_watch(p)
			return
		var camera:=feed.get_camera_3d()
		var dist:=camera.global_position.distance_to(p.global_position)
		if dist>42.:
			line.text="Sinyal yok   ·   42 m sınırı"
			return
		feed.render_target_update_mode=SubViewport.UPDATE_ONCE
		line.text="Kamera   ·   %.1f m   ·   Kayıt kapalı"%dist
		return
	if mode==3:
		var inside:bool=active and e.position.distance_to(alarm.position)<5.
		if inside and not triggered:
			g.event_sound(alarm,"axe",Vector3.UP*.55,1.8)
			note("Alarm")
		triggered=inside
		line.text="Hareket algılandı!" if inside else "Nöbette   ·   5 m   ·   Mod değişince toplanır"
		return
	var scan:bool=active and in_cone(p.camera,e.position+Vector3.UP,11. if mode==1 else 22.,.9 if mode==1 else .62) and e.clear_line(p)
	if mode==1:
		var count:=0
		if active:
			for mark in e.footprints:
				if in_cone(p.camera,mark.global_position,11.,.9):
					paint(mark,track)
					count+=1
		if count>0: note("Pençe izi")
		if scan:
			e.reveal=.33
			note("Gözler")
		line.text="İz sayısı %d    /    %s"%[count,"Göz yansıması" if scan else "Işığı hedefe tut"]
	else:
		for peer in g.players.get_children():
			if peer!=p and in_cone(p.camera,peer.position+Vector3.UP,22.,.62):
				paint(peer.get_node("Visuals"),warm)
		if scan:
			paint(e.pose,cold)
			note("Soğuk beden")
		line.text="Soğuk beden tespit edildi" if scan else "Turuncu insan   /   Mavi kopya"

# A local optical effect. The server only shares observation eligibility.
const GHOST:=1<<19
const SCREEN:=1<<18
var station:Node3D
var sensor:Node3D
var display:MeshInstance3D
var watching:=false
var apparition:Node3D
var subject:Node3D
var eyes_camera:Camera3D
var old_mask:=0
var elapsed:=0.
var next_visit:=0.
var visit_age:=0.
var picture:TextureRect
var last_update:=0

func powered(unit)->bool:
	return is_instance_valid(unit) and unit.is_inside_tree() and unit.state.hp>0 and unit.state.lit

func watch(unit):
	if watching and station==unit:
		select(0)
		return
	if not powered(unit): return
	var nearest=null
	var best:=32.01
	for device in g.structures.get_children():
		if device.structure_type!="cctv" or not powered(device): continue
		var distance:float=unit.position.distance_to(device.position)
		if distance<best:
			nearest=device
			best=distance
	if not nearest:
		g.feedback("Sinyal yok · 32 m içinde çalışan dış kamera gerekli")
		return
	select(5)
	watching=true
	station=unit
	sensor=nearest
	eyes_camera=g.session.get_local_player().camera
	old_mask=eyes_camera.cull_mask
	eyes_camera.cull_mask=old_mask & ~GHOST
	var cam:=feed.get_camera_3d()
	cam.cull_mask=(old_mask | GHOST) & ~SCREEN & ~(1<<10)
	infrared=SpotLight3D.new()
	infrared.layers=GHOST
	infrared.spot_range=24.
	infrared.spot_angle=48.
	infrared.light_energy=9.
	infrared.light_color=Color("a8ffbb")
	infrared.visible=false
	cam.add_child(infrared)
	cam.fov=57.
	cam.far=82.
	feed.size=Vector2i(640,360)
	panel.get_child(0).text="◀ ▶ Kamera    ▲ Gece    ▼ Kayıt"
	panel.get_child(0).size.x=360.
	picture=panel.get_child(-1)
	panel.position.x-=112
	panel.size=Vector2(374,259)
	picture.size=Vector2(360,202)
	line.position.y=232.
	line.size.x=360.
	display=MeshInstance3D.new()
	display.name="LiveScreen"
	var quad:=QuadMesh.new()
	quad.size=Vector2(.952,.535)
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture=feed.get_texture()
	mat.albedo_color=Color(.79,1.,.91)
	quad.material=mat
	display.mesh=quad
	display.layers=SCREEN
	display.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	station.get_node("Display").add_child(display)
	display.position.z=.019
	frames.clear()
	replaying=false
	false_live=false
	closer=0
	capture_at=.5
	elapsed=0.
	next_visit=1.25 if g.test_room else 5.
	last_update=Time.get_ticks_msec()
	update_watch(g.session.get_local_player())

func clear_copy():
	if is_instance_valid(apparition):
		apparition.hide()
		apparition.queue_free()
	apparition=null
	subject=null

func stop_watch():
	if not watching: return
	watching=false
	frames.clear()
	replaying=false
	infrared=null
	clear_copy()
	if is_instance_valid(eyes_camera): eyes_camera.cull_mask=(eyes_camera.cull_mask & ~GHOST) | (old_mask & GHOST)
	if is_instance_valid(display):
		display.hide()
		display.queue_free()
	station=null
	sensor=null
	display=null
	picture=null
	eyes_camera=null

func eligible(peer)->bool:
	if not is_instance_valid(peer) or not peer.is_inside_tree() or peer.is_downed: return false
	if peer.global_position.distance_to(station.global_position)>4.: return false
	if g.test_room: return true
	if g.multiplayer.is_server():
		var id:=int(str(peer.name))
		return g.day+g.phase-g.stats.get(id,{}).get("observed_since",g.day+g.phase)>=2+id%2
	return peer.get_meta("camera_observed",false)

func outside(cam:Camera3D)->Vector3:
	var world:=sensor.get_world_3d().direct_space_state
	for delta in [Vector2(5.,0.),Vector2(6.,1.45),Vector2(4.,-1.),Vector2(7.,-1.7)]:
		var pos:Vector3=cam.global_position-sensor.global_basis.z*maxf(2.65,delta.x-closer*.68)+sensor.global_basis.x*delta.y
		pos.y=g.forest.valley.height(pos)
		if g.forest.valley.in_pool(pos,.35): continue
		var chest:=pos+Vector3.UP*1.22
		if not world.intersect_ray(PhysicsRayQueryParameters3D.create(cam.global_position,chest,1023)).is_empty(): continue
		if not world.intersect_ray(PhysicsRayQueryParameters3D.create(pos+Vector3.UP*.18,pos+Vector3.UP*5.,128)).is_empty(): continue
		return pos
	return Vector3.INF

func visit(p,cam:Camera3D):
	var who=null
	for peer in g.players.get_children():
		if peer==p or not eligible(peer): continue
		who=peer
		if peer.seated: break
	if who==null and g.test_room and g.players.get_child_count()==1: who=p
	if who==null: return
	var at:=outside(cam)
	if not at.is_finite(): return
	subject=who
	apparition=Node3D.new()
	apparition.name="SignalEcho"
	apparition.set_meta("persistent",false)
	apparition.set_meta("hide_nametag_for_clone",true)
	feed.add_child(apparition)
	preload("res://scripts/models.gd").camper(apparition,int(str(who.name)))
	for mesh in apparition.find_children("*","MeshInstance3D",true,false):
		mesh.layers=GHOST
		mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	var fill:=OmniLight3D.new()
	fill.light_cull_mask=GHOST
	fill.light_color=Color("add2ce")
	fill.light_energy=1.45
	fill.omni_range=3.
	apparition.add_child(fill)
	fill.position=Vector3(0,1.6,-1.2)
	apparition.global_position=at
	apparition.look_at(Vector3(cam.global_position.x,at.y,cam.global_position.z))
	visit_age=0.

func update_watch(p):
	if not powered(station) or not powered(sensor) or p.is_downed or p.global_position.distance_to(station.global_position)>4.5:
		select(0)
		g.feedback("Güvenlik ekranı kapandı · Mesafe veya güç kaybı")
		return
	var cam:=feed.get_camera_3d()
	cam.global_transform=sensor.global_transform*Transform3D(Basis(Vector3.RIGHT,-.25),Vector3(0,2.27,-.48))
	var now:=Time.get_ticks_msec()
	var dt:=minf(.3,(now-last_update)*.001)
	last_update=now
	elapsed+=dt
	if not replaying and not apparition and elapsed>=next_visit:
		next_visit=elapsed+1.
		visit(p,cam)
	if apparition:
		visit_age+=dt
		if visit_age>6. or not eligible(subject):
			clear_copy()
			next_visit=elapsed+(4. if g.test_room else 70.)
		else:
			var stare:=smoothstep(.65,2.1,visit_age)
			apparition.get_node("Face").rotation=Vector3(-.27*(1.-stare),.87*(1.-stare),.29*smoothstep(3.,5.,visit_age))
			apparition.get_node("Arm1").rotation.x=2.22*smoothstep(2.4,3.7,visit_age)
			apparition.get_node("Arm1").rotation.z=.15+.24*sin(visit_age*6.)*smoothstep(3.6,4.,visit_age)
	var glitch:=apparition!=null and (visit_age<.15 or visit_age>5.82)
	picture.modulate=Color(.25,.43,.4) if glitch else Color(.84,1.,.91)
	if not replaying and elapsed>=capture_at and DisplayServer.get_name()!="headless":
		capture_at=elapsed+.5
		var still:=feed.get_texture().get_image()
		if still and not still.is_empty():
			still.resize(320,180)
			frames.append(ImageTexture.create_from_image(still))
			if frames.size()>30: frames.pop_front()
			if frames.size()==30 and apparition and visit_age<2. and (g.test_room or g.day>=8):
				start_replay(true)
	if replaying:
		playhead+=dt*2.
		if int(playhead)>=frames.size() or (false_live and playhead>=5.):
			live()
		else:
			show_texture(frames[int(playhead)])
			picture.modulate=Color(.84,1.,.91)
	var status:="KAYIT" if replaying and not false_live else "CANLI"
	if glitch and not replaying: status="PARAZİT"
	line.text="KAM %02d   /   %s   %s    •    %s Kapat"%[camera_number(),status,"GECE" if infrared.visible else "",g.ui.prefs.binds.key("interact")]
	feed.render_target_update_mode=SubViewport.UPDATE_ONCE

var infrared:SpotLight3D
var frames:Array[Texture2D]=[]
var replaying:=false
var false_live:=false
var playhead:=0.
var capture_at:=0.
var closer:=0

func show_texture(texture:Texture2D):
	picture.texture=texture
	display.mesh.material.albedo_texture=texture

func live():
	replaying=false
	false_live=false
	show_texture(feed.get_texture())

func start_replay(deception:bool):
	replaying=true
	false_live=deception
	playhead=0.

func camera_number()->int:
	var n:=0
	for obj in g.structures.get_children():
		if obj.structure_type=="cctv": n+=1
		if obj==sensor: break
	return n

func switch_camera(direction:int):
	if not powered(station): return
	var options:=[]
	for obj in g.structures.get_children():
		if obj.structure_type=="cctv" and powered(obj) and station.position.distance_to(obj.position)<=32.:
			options.append(obj)
	if options.size()<2:
		g.feedback("Başka aktif kamera yok")
		return
	var following:=apparition!=null
	clear_copy()
	live()
	frames.clear()
	capture_at=elapsed+.5
	sensor=options[posmod(options.find(sensor)+direction,options.size())]
	if following:
		closer=mini(3,closer+1)
		next_visit=elapsed+.25
