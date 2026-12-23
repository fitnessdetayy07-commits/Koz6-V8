extends SceneTree
const Mind=preload("res://scripts/mimic_mind.gd")

func _initialize(): run.call_deferred()

func tap(code:int):
	for pressed in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=code
		e.physical_keycode=code
		e.pressed=pressed
		Input.parse_input_event(e)
		Input.flush_buffered_events()
	await physics_frame
	await physics_frame

func decisions():
	var m:=Mind.new()
	for day in 17:
		var stage:int=0 if day<3 else (1 if day<5 else (2 if day<8 else (3 if day<11 else (4 if day<16 else 5))))
		assert(m.level(day)==stage)
	for i in 8:
		m.begin(i,8,1,Vector3.ZERO)
		assert(m.style==posmod(i+31,8))
	m.observe(1,Vector3.ZERO,true,false)
	m.clock=45.
	m.observe(1,Vector3.RIGHT*8,true,false)
	m.observe(1,Vector3.ZERO,true,false)
	assert(m.heat(1,Vector3.ZERO)>1.5 and m.priority(1)>m.priority(2))
	m.clock+=1000.
	assert(m.heat(1,Vector3.ZERO)<.1)
	for i in 65: m.observe(1,Vector3(i*5,0,0),true,false)
	assert(m.profiles[1].cells.size()==32)
	m.begin(9,8,1,Vector3.ZERO,3)
	var at:=Vector3.BACK*9.
	m.sense(1,.2,at,Vector3.FORWARD,Vector3.ZERO,true,false,0.,false,"")
	assert(m.cue=="Görüş")
	m.tactic(at,.1,false,true)
	assert(m.reason=="Sahte kaçış")
	m.sense(1,.2,at,Vector3.FORWARD,Vector3.RIGHT,false,false,0.,false,"")
	assert(m.cue=="Son iz" and m.target==Vector3.ZERO)
	m.sound(1,Vector3.RIGHT,20.,"Kazma")
	m.sense(1,.2,at,Vector3.FORWARD,Vector3.ZERO,false,false,0.,false,"mine")
	assert(m.cue=="Kazma" and m.target==Vector3.RIGHT)
	m.clock+=3.
	m.sense(1,10.,at,Vector3.FORWARD,Vector3.ZERO,false,false,0.,false,"")
	assert(m.tactic(at,.1,true,false).is_zero_approx())
	m.begin(8,3,1,Vector3.ZERO)
	m.sense(1,.2,at,Vector3.FORWARD,Vector3.ZERO,true,true,3.,true,"snow")
	assert(m.lost>0.)
	m.repel(1)
	assert(m.fear>.4 and m.profiles[1].scares>0.)
	print("PASS 6 stages, 8 profiles, bounded memory, sight, noise, concealment, feint and retreat")

func run():
	decisions()
	var main=load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene=main
	var g=main.get_node("NetworkManager")
	g.start(true,"",true,81780,true)
	await physics_frame
	await physics_frame
	var lab=g.mimic_lab
	var d=g.stats[1]
	var original_hp=d.hp
	var records:int=g.history.size()
	await tap(KEY_F10)
	assert(lab.running and lab.panel.visible and lab.actor.visible)
	await tap(KEY_UP)
	await tap(KEY_END)
	assert(lab.era==4 and lab.personality==4)
	await tap(KEY_HOME)
	for i in lab.SHOWS.size():
		assert(lab.index==i and lab.scene.is_inside_tree())
		if lab.actor:
			assert(lab.actor.collision_layer==0 and lab.actor.collision_mask==0 and not lab.actor.is_physics_processing())
			assert(not lab.actor.get_meta("persistent") and lab.actor!=g.echo)
		for j in 40:
			lab._physics_process(.1)
			if lab.actor: lab.actor._process(.1)
		match lab.SHOWS[i][0]:
			"change": assert(lab.actor.pursuit>.9 and lab.actor.spines[0].visible)
			"copy": assert(not lab.actor.memory.is_empty())
			"beckon": assert(lab.actor.bait.visible)
			"hurt": assert(lab.actor.injured)
			"noise": assert(lab.actor.position.distance_to(lab.center)>1.)
			"fire": assert(lab.actor.state==lab.actor.FLEE)
			"snow": assert(lab.actor.footprints.size()>=2)
			"devices":
				for step in [1,2,3,4,5,0]:
					await tap(KEY_F12)
					assert(g.detector.mode==step)
					if step==1: assert(lab.actor.reveal>0.)
					if step==2: assert(not g.detector.painted.is_empty())
					if step==3: assert(g.detector.triggered)
					if step==4: assert(g.detector.logbook.size()>=3)
					if step==5:
						assert(g.detector.feed.get_camera_3d().current)
						assert(g.session.get_local_player().camera.current)
					if step==0: assert(not g.detector.feed)
				assert(g.detector.painted.is_empty())
			"tell":
				g.act(1,"whistle",false)
				assert(lab.actor.reveal>0.)
		await tap(KEY_RIGHT)
	assert(lab.index==0)
	await tap(KEY_LEFT)
	assert(lab.index==lab.SHOWS.size()-1)
	await tap(KEY_F10)
	await process_frame
	assert(not lab.running and not lab.actor and not lab.panel and not lab.scene)
	assert(not g.echo.visible and d.hp==original_hp and g.history.size()==records and g.day==1)
	print("PASS F10, keyboard, all 27 scenes, no collision, world changes or persistent copies")
	g.test_room=false
	await tap(KEY_F10)
	assert(not lab.running)
	g.day=12
	g.phase=.7
	d.practice=false
	d.observed_since=1.
	var gen=g.Structure.new()
	gen.structure_type="generator"
	g.structures.add_child(gen)
	gen.position=Vector3(8,0,0)
	gen.state.power=80.
	var lamp=g.Structure.new()
	lamp.structure_type="lamp"
	g.structures.add_child(lamp)
	lamp.position=Vector3(9,0,0)
	g.advance_camp(.5)
	assert(lamp.state.lit)
	assert(g.try_fright("blackout",1,RandomNumberGenerator.new()))
	g.advance_camp(.5)
	assert(not lamp.state.lit)
	g.advance_camp(8.)
	assert(lamp.state.lit and gen.state.power>70.)
	assert(not g.try_fright("blackout",1,RandomNumberGenerator.new()))
	assert(g.history.size()==records)
	print("PASS survival lockout, temporary generator outage, recovery and cooldown")
	var r:=RandomNumberGenerator.new()
	r.seed=382
	d.observed_since=g.day
	assert(not g.try_fright("double",1,r))
	d.observed_since=1.
	d.torch=false
	d.warm=false
	d.sheltered=false
	g.tracks.clear()
	var spawned:=false
	for i in 12:
		if g.try_fright("double",1,r):
			spawned=true
			break
	assert(spawned and g.echo.visible and not g.echo.demo and g.echo.mind.stage==4)
	assert(not g.echo.get_meta("persistent") and g.history.size()==records)
	g.echo.simulate(.16)
	assert(g.echo.mind.cue!="İz yok")
	g.phase=.1
	g.echo.simulate(.16)
	assert(not g.echo.visible)
	print("PASS observation gate, director spawn, nonpersistent hunt, dawn cleanup")
	main.queue_free()
	await process_frame
	await process_frame
	quit()
