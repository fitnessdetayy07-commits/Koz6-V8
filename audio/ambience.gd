extends Node
var sounds := {}
var wind := AudioStreamPlayer.new()
var flame := AudioStreamPlayer.new()
var hollow := AudioStreamPlayer.new()
var shower:=AudioStreamPlayer.new()
var presence:=preload("res://scripts/field_presence.gd").new()
var stride := 0.0
var tracking_steps := false
var previous := Vector3.ZERO
var rand := RandomNumberGenerator.new()
var rain_fx: GPUParticles3D
var mix:=preload("res://audio/game_mix.gd").new()
var muted := false:
	set(value):
		muted=value
		if mix.is_inside_tree(): mix.mute(value)
const water_sfx_enabled := false
var breeze := Vector2.ZERO

func synth(kind: String, length: float, repeat: bool) -> AudioStreamWAV:
	var sound := AudioStreamWAV.new()
	sound.format=AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate=22050
	var n := int(length*sound.mix_rate)
	var data := PackedByteArray()
	data.resize(n*2)
	var low := 0.0
	var crack := 0.0
	for i in n:
		var t := i/22050.0
		var noise := rand.randf_range(-1,1)
		low=lerpf(low,noise,0.075)
		var sample := 0.0
		match kind:
			"whistle": sample=note(t)+0.32*note(t-0.54)+0.14*note(t-1.08)
			"hollow": sample=.105*sin(TAU*82*t+.45*sin(PI*t))+.055*sin(TAU*123*t)+.08*low
			"thunder":
				var roll:=exp(-1.65*t)+.42*exp(-5.*absf(t-.64))
				sample=(low*1.7+.24*sin(TAU*(68.-7.*t)*t)+noise*.27*exp(-31.*t))*roll*smoothstep(.0,.017,t)
			"rain":
				if rand.randf()<.003: crack=rand.randf_range(.13,.42)
				crack*=.928
				sample=(noise-low)*(.119+crack)+.28*low
			"mud":
				sample=(.32*sin(TAU*t*(93.-76.*t))+low*.89+.11*noise)*exp(-14.*t)+low*.49*exp(-36.*absf(t-.128))
			"snap":
				sample=(noise*.53+sin(1290.*t)*.4)*exp(-56.*t)+(.56*low+.21*noise)*exp(-29.*absf(t-.081))
			"trunk":
				sample=(low*1.32+sin(TAU*t*(72.-14.*t))*.31)*exp(-4.1*t)+noise*.31*exp(-48.*absf(t-.08))
			"murmur":
				var env:=sin(PI*t/length)
				sample=env*env*(.65*low+.14*sin(TAU*(171.+5.*sin(4.*t))*t)+.08*sin(1621.*t))
			"wind": sample=low*(0.32+0.16*sin(t*TAU/length))
			"flame":
				if rand.randf()<0.0008: crack=rand.randf_range(0.18,0.54)
				crack*=0.95
				sample=low*0.42+noise*(0.027+crack)
			"axe": sample=(0.44*sin(TAU*(142-146*t)*t)+0.58*noise*exp(-45*t))*exp(-17*t)
			"step": sample=(low+0.11*noise+0.22*sin(TAU*65*t))*exp(-25*t)
			"hurt": sample=(0.36*sin(TAU*(107-84*t)*t)+low)*exp(-10*t)
		data.encode_s16(i*2,int(clampf(sample,-1,1)*30000))
	sound.data=data
	if repeat:
		sound.loop_mode=AudioStreamWAV.LOOP_FORWARD
		sound.loop_end=n
	return sound

func _ready():
	add_child(mix)
	mix.mute(muted)
	for channel in [wind,flame,hollow,shower]: channel.bus="Nature"
	add_child(hollow)
	add_child(shower)
	if AudioServer.get_driver_name()=="Dummy":
		add_child(wind)
		add_child(flame)
		return
	shower.volume_db=-80.
	shower.stream=synth("rain",1.72,true)
	for key in ["mud","snap","trunk","murmur"]:
		sounds[key]=synth(key,1.42 if key in ["trunk","murmur"] else .39,false)
	sounds.thunder=synth("thunder",2.65,false)
	hollow.stream=synth("hollow",2.,true)
	hollow.volume_db=-80.
	for key in ["step","axe","hurt"]:
		sounds[key]=synth(key,0.38,false)
	for channel in [wind,flame]:
		add_child(channel)
		channel.volume_db=-70
		channel.stream=synth("wind" if channel==wind else "flame",2.8,true)
		channel.play()

func play(key: String):
	if muted or not sounds.has(key): return
	if not water_sfx_enabled and key not in ["step","axe","hurt","thunder"]: return
	var one := AudioStreamPlayer.new()
	one.bus="Nature" if key=="thunder" else "Effects"
	one.stream=sounds[key]
	one.volume_db=-9
	add_child(one)
	one.finished.connect(one.queue_free)
	one.play()

func cue(key:String,at:Vector3,db:float,pitch:float):
	if muted or not sounds.has(key) or not is_inside_tree(): return
	var one:=AudioStreamPlayer3D.new()
	one.bus="Nature" if key=="thunder" else "Effects"
	one.stream=sounds[key]
	one.name="LocalCue"
	one.set_meta("field_cue",true)
	one.volume_db=db
	one.unit_size=6. if key!="murmur" else 14.
	one.max_distance=43.
	one.pitch_scale=pitch
	one.finished.connect(one.queue_free)
	add_child(one)
	one.global_position=at
	one.play()

func weather(p, wet: bool):
	var sky=p.game.forest.get_node("Sky")
	var intensity:float=sky.rain_strength*(1.-sky.snow_mix)
	wet=wet and intensity>.01 and sky.cover<.45 and sky.interior<.45
	if shower.stream:
		var gain:=intensity*(.23 if not wet else 1.)
		if muted or gain<.008 or p.game.stillness>0.:
			shower.stop()
		else:
			if not shower.playing: shower.play()
			shower.volume_db=lerpf(shower.volume_db,-13.+linear_to_db(gain),.095)
			shower.pitch_scale=.91+.085*sky.gust_amp
	if not rain_fx and wet:
		rain_fx=GPUParticles3D.new()
		var mat := ParticleProcessMaterial.new()
		mat.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_BOX
		mat.emission_box_extents=Vector3(7,0.2,7)
		mat.direction=Vector3.DOWN
		mat.particle_flag_align_y=true
		mat.spread=3
		mat.initial_velocity_min=9
		mat.initial_velocity_max=12
		mat.gravity=Vector3(1,-6,0)
		rain_fx.process_material=mat
		rain_fx.amount=820
		rain_fx.lifetime=0.74
		rain_fx.visibility_aabb=AABB(Vector3(-9,-12,-9),Vector3(18,14,18))
		var drop := BoxMesh.new()
		drop.size=Vector3(.006,.172,.006)
		var m := StandardMaterial3D.new()
		m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color=Color(0.66,0.84,0.96,0.42)
		drop.material=m
		rain_fx.draw_pass_1=drop
		rain_fx.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(rain_fx)
	if rain_fx:
		var air:Vector2=p.game.forest.get_node("Sky").get_wind_vec()
		var drift:=Vector3(air.x,0,air.y)
		rain_fx.process_material.gravity=drift*4.2+Vector3.DOWN*6.
		rain_fx.global_position=p.global_position+Vector3.UP*7-drift*.7
		rain_fx.amount_ratio=intensity*[.28,.47,.78,1.][sky.particle_level]
		rain_fx.visible=wet
		if wet and not rain_fx.emitting: rain_fx.restart()
		rain_fx.emitting=wet

func update_footsteps(p, sheltered: bool, wet: bool):
	var source: AudioStreamPlayer3D = p.get_node("Footsteps")
	var travel: Vector3 = p.position-previous
	previous=p.position
	travel.y=0.0
	var distance:=travel.length() if tracking_steps else 0.0
	tracking_steps=true
	var speed:=Vector2(p.velocity.x,p.velocity.z).length()
	var mode: String=p.sprint_footstep_mode
	var sprint: bool=p.is_sprinting
	var silent:=muted or (sprint and mode in ["off","mute_sprint"])
	if mode=="off" and speed>p.walk_speed: silent=true
	if silent or p.is_downed or not p.is_on_floor() or distance>1.5 or speed<.15:
		stride=0.0
		if silent or p.is_downed: source.stop()
		return
	var pace:=smoothstep(p.walk_speed,p.sprint_speed,speed)
	var damp:=wet and not sheltered
	var interval:=2.05
	if sprint and mode=="realistic":
		interval=lerpf(1.72,2.15,pace)*(.93 if damp else 1.0)
	stride+=distance
	if stride<interval: return
	stride-=interval
	var hard:=sheltered
	for i in p.get_slide_collision_count():
		var contact: KinematicCollision3D=p.get_slide_collision(i)
		if contact.get_normal().y<.65: continue
		var ground:=contact.get_collider()
		if ground and (ground.get_meta("kind","")=="rock" or ground.has_meta("structure")):
			hard=true
			break
	var pitch:=1.0
	var gain:=-9.0
	if sprint and mode=="realistic":
		pitch=lerpf(.94,1.09,pace)+(.055 if hard else 0.0)-(.095 if damp else 0.0)
		gain=lerpf(-15.0,-11.0,pace)+(1.5 if hard else 0.0)-(2.0 if damp else 0.0)
		pitch+=rand.randf_range(-.035,.035)
		gain+=rand.randf_range(-1.0,1.0)
	var sky=p.game.forest.get_node("Sky")
	var muddy:bool=not hard and sky.cover<.4 and sky.film_level>.42 and sky.snowpack<.4
	var sound:AudioStream=sounds.mud if muddy else sounds.step
	if source.stream!=sound: source.stream=sound
	if muddy: pitch*=rand.randf_range(.86,1.06)
	pitch*=1.-.09*p.pack_load
	source.pitch_scale=pitch
	source.bus="Effects"
	source.volume_db=gain
	source.unit_size=2.0
	source.max_distance=16.0
	source.play()

func wind_loss(offset: Vector3) -> float:
	var path := Vector2(offset.x,offset.z)
	var headwind := maxf(0.0,-path.normalized().dot(breeze))
	return minf(9.0,headwind*4.0)*smoothstep(0.0,10.0,path.length())

func flame_level(p) -> float:
	var level := -70.0
	for fire in p.game.fires.get_children():
		if fire.heat()<=0: continue
		var offset: Vector3 = p.global_position-fire.global_position
		var gain := 1.0-smoothstep(1.0,14.0,offset.length())
		if gain>0.001:
			level=maxf(level,-10.0+linear_to_db(gain*gain)-wind_loss(offset))
	return level

func update(p,d: Dictionary,night: bool,wet: bool):
	mix.night=night
	mix.shelter=1. if d.sheltered or d.get("roofed",false) else p.game.forest.get_node("Sky").interior
	if muted:
		for child in get_children():
			if child.has_meta("field_cue"): child.queue_free()
	presence.update(p,d,p.game.forest.get_node("Sky"),self,night,p.get_physics_process_delta_time())
	weather(p,not d.sheltered and not d.get("roofed",false))
	if sounds.is_empty(): return
	var sky=p.game.forest.get_node("Sky")
	if sky.thunder_due>=0 and Time.get_ticks_msec()>=sky.thunder_due:
		if Time.get_ticks_msec()-sky.thunder_due<650: play("thunder")
		sky.thunder_due=-1
	breeze=sky.get_wind_vec()
	if muted or sky.damp_zone<.01:
		if hollow.playing: hollow.stop()
	else:
		hollow.pitch_scale=.85+.16*sky.cave_shade+.04*sky.gust_amp
		hollow.volume_db=-17.+linear_to_db(sky.damp_zone)
		if not hollow.playing: hollow.play()
	var level := (-17.0 if night else -22.0)+minf(6.0,3.0*breeze.length())
	wind.volume_db=-80.0 if muted else level-(12.0 if d.sheltered else 0.0)
	flame.volume_db=-80.0 if muted else flame_level(p)
	update_footsteps(p,d.sheltered,wet)


var call_sound:AudioStreamWAV
func whistle(pos:Vector3):
	if muted: return
	if not call_sound: call_sound=synth("whistle",2.15,false)
	if AudioServer.get_driver_name()=="Dummy": return
	var source:=AudioStreamPlayer3D.new()
	source.bus="Effects"
	source.stream=call_sound
	var cam := get_viewport().get_camera_3d()
	if cam: source.volume_db=-wind_loss(cam.global_position-pos)
	source.unit_size=24
	source.max_distance=240
	source.max_db=-4
	source.panning_strength=1.5
	add_child(source)
	source.global_position=pos
	source.finished.connect(source.queue_free)
	source.play()

func note(t:float) -> float:
	if t<0 or t>0.91: return 0
	var second:=t>=0.4
	var u:=t-0.4 if second else t
	var envelope:=smoothstep(0,0.04,u)*(1-smoothstep(0.42 if second else 0.24,0.51 if second else 0.32,u))
	var a:=TAU*((1000 if second else 790)*u-1.4*(1-exp(-35*u)))+0.5*sin(32*u)
	return envelope*(0.57*sin(a)+0.09*sin(2*a))

func _exit_tree():
	presence.clear()
	for channel in [wind,flame,shower]:
		if is_instance_valid(channel):
			channel.stop()
			channel.stream=null
