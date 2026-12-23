extends "res://tests/rpc_test.gd"

const Quiet=preload("res://scripts/quiet_hunt.gd")
const Shapes=preload("res://scripts/shapes.gd")

func frame(value:int)->PackedByteArray:
	var pcm:=PackedByteArray()
	pcm.resize(960)
	for i in 480: pcm.encode_s16(2*i,value if i%2==0 else -value)
	return pcm

func lab_key(lab,key:int):
	var e:=InputEventKey.new()
	e.keycode=key
	e.pressed=true
	lab._input(e)

func run():
	var g=branch(1)
	var client=branch(2)
	await create_timer(.45).timeout
	assert(client.running)
	var q=g.quiet
	var p=g.session.get_player(1)
	var friend=g.session.get_player(2)
	var base:Vector3=p.position
	var original:Vector3=friend.position
	var history:int=g.history.size()
	var soft:=frame(240)
	var normal:=frame(1400)
	var loud:=frame(6800)
	assert(Quiet.classify(frame(0))==0 and Quiet.classify(soft)==1)
	assert(Quiet.classify(normal)==2 and Quiet.classify(loud)==3)
	assert(Quiet.through_wall(loud).decode_s16(0)==1700 and loud.decode_s16(0)==6800)
	assert(Quiet.reach(3,false,1.)<Quiet.reach(3,false))
	var lab=g.mimic_lab
	lab_key(lab,KEY_F10)
	lab_key(lab,KEY_INSERT)
	assert(lab.voice_scene() and lab.SHOWS[lab.index][0]=="mic_range")
	lab_key(lab,KEY_END)
	assert(not lab.heard and lab.shown_range==6.)
	lab_key(lab,KEY_END)
	assert(lab.heard and lab.shown_range==21.)
	lab_key(lab,KEY_RIGHT)
	await physics_frame
	await physics_frame
	lab.listen(2)
	assert(lab.test_wall and not lab.heard and is_equal_approx(lab.shown_range,7.98))
	lab.listen(3)
	assert(lab.heard)
	lab_key(lab,KEY_RIGHT)
	lab.listen(2)
	for j in 47: lab._physics_process(.1)
	assert(lab.actor.state==lab.actor.HUNT)
	lab_key(lab,KEY_RIGHT)
	lab.listen(3)
	for j in 32: lab._physics_process(.1)
	assert(lab.response.contains("Düdük") and g.voice.clips.is_empty())
	lab_key(lab,KEY_F10)
	await physics_frame
	assert(not lab.running and g.history.size()==history and q.traces.is_empty())
	print("PASS four local scenarios, no mic fallback, no live voice sent or game state saved")
	var wall:=StaticBody3D.new()
	wall.collision_layer=256
	wall.collision_mask=0
	g.add_child(wall)
	wall.position=base+Vector3(5,1.,0)
	Shapes.collider(wall,Vector3.ZERO,Vector3(.3,4.,6.))
	var unit=g.WOLF.instantiate()
	unit.archetype="blind"
	g.add_child(unit)
	unit.position=base+Vector3(11,0,0)
	await physics_frame
	await physics_frame
	assert(q.blocked(unit,base))
	friend.position=base+Vector3(11,0,0)
	g.route_voice(2,1,soft)
	assert(not g.voice.streams.has(2))
	g.route_voice(2,2,normal)
	assert(not g.voice.streams.has(2))
	g.route_voice(2,3,loud)
	assert(g.voice.streams.has(2) and g.voice.streams[2].seq==3)
	g.voice.drop_stream(2)
	g.route_voice(2,3,soft)
	assert(q.traces[2].band==3)
	g.route_voice(1,1,normal)
	g.hearing[1]=0.
	var sky=g.forest.get_node("Sky")
	sky.rain_strength=0.
	g.hunt_pack.sense(g,unit,[1],sky)
	assert(unit.alert<=0.)
	g.route_voice(1,2,loud)
	g.hunt_pack.sense(g,unit,[1],sky)
	assert(unit.alert>0. and unit.noise.is_equal_approx(base) and unit.focus_id<0)
	p.position+=Vector3(2,0,0)
	g.hunt_pack.sense(g,unit,[1],sky)
	assert(unit.noise.is_equal_approx(base))
	p.position=base
	wall.queue_free()
	await physics_frame
	await physics_frame
	q.tick(g,.6)
	assert(q.pulse(1).is_empty())
	unit.alert=0.
	g.hearing[1]=0.
	q.note(1,base,2)
	g.hunt_pack.sense(g,unit,[1],sky)
	assert(unit.alert>0. and not q.blocked(unit,base))
	unit.queue_free()
	print("PASS wall ray, PCM attenuation, server rate and sequence checks, blind hunter tracks last sound only")
	g.phase=.75
	g.day=6
	g.stats[1].practice=false
	g.stats[1].warm=false
	g.stats[1].sheltered=false
	g.stats[1].observed_since=1.
	g.stats[2].observed_since=1.
	friend.position=base+Vector3.RIGHT*23.
	g.voice.permit(2,true)
	g.voice.accept(2,frame(1400))
	assert(not g.voice.clips.has(2))
	var clip:=PackedByteArray()
	for i in 4: clip.append_array(normal)
	g.voice.accept(2,clip)
	assert(g.voice.clips.has(2) and not g.voice.can_imitate(2))
	g.voice.observed_since[2]=1.
	assert(g.voice.can_imitate(2) and q.choose_face(g,1)==2)
	g.quiet_left=0.
	q.reset()
	for i in 18: q.note(1,base,3)
	q.tick(g,1.)
	assert(q.last=="voice_trap" and g.echo.visible and g.echo.victim==1 and g.echo.mask_id==2)
	assert(g.echo.listen_left>0. and g.echo.ambush_goal.is_finite())
	g.echo.simulate(.1)
	assert(g.echo.mind.reason=="Ses dinliyor")
	for i in 36: g.echo.simulate(.1)
	assert(g.echo.state==g.echo.LURE and g.echo.bait.visible)
	assert(g.voice.cues.has(2))
	g.voice.permit(2,false)
	assert(not g.voice.cues.has(2) and not g.voice.clips.has(2))
	g.echo.active(false)
	g.quiet_left=0.
	for i in 16: q.note(1,base,3)
	q.tick(g,1.)
	assert(not g.echo.visible)
	q.tick(g,40.)
	for i in 28: q.note(1,base,2)
	q.tick(g,1.)
	assert(q.last=="answer_steps" and g.history.size()==history)
	g.quiet_left=0.
	q.tick(g,40.)
	for i in 28: q.note(1,base,2)
	q.tick(g,1.)
	assert(q.last=="silence" and g.stillness>0.)
	q.forget(1)
	assert(not q.traces.has(1))
	friend.position=original
	print("PASS consent, observation, flank, bait, revocation, director cooldown, different events and cleanup")
	peers.clear()
	quit()
