extends SceneTree

func _initialize():
	run.call_deferred()

func tap(code:int):
	for state in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=code
		e.physical_keycode=code
		e.pressed=state
		Input.parse_input_event(e)
		Input.flush_buffered_events()
	await physics_frame
	await physics_frame

func run():
	var main=load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene=main
	var g=main.get_node("NetworkManager")
	g.start(true,"")
	await physics_frame
	await physics_frame
	var p=g.session.get_local_player()
	var d=g.stats[1]
	d.wood=5
	d.wet=1
	d.resin=1
	d.flat=1
	d.raw=1
	g.record(["fire",Vector3(0,0,-0.1)])
	var f=g.fires.get_child(0)
	p.get_node("Head").rotation.x=-0.53
	await physics_frame
	await physics_frame
	assert(p.hint.contains("Dal"))
	await tap(KEY_F)
	assert(d.wood==4 and f.state.left>50)
	await tap(KEY_G)
	assert(d.wet==0 and f.heat()<2)
	await tap(KEY_Y)
	assert(d.hot>110 and d.flat==0)
	await tap(KEY_E)
	assert(f.stage()==1)
	f.advance(40)
	assert(f.stage()==3)
	await tap(KEY_E)
	await tap(KEY_6)
	assert(d.burnt==0 and d.water<81)
	f.advance(100)
	assert(f.heat()==0 and f.state.ash==2)
	await tap(KEY_R)
	await tap(KEY_R)
	assert(d.ash==2)
	d.hp=40
	await tap(KEY_J)
	assert(d.hp>=65 and d.ash==1 and d.bottle==0)
	await tap(KEY_T)
	assert(f.heat()==8 and d.resin==0)
	g.record(["tent",Vector3(2.8,0,2),0.0])
	g.act(1,"garden/0",false)
	assert(d.ash==0)
	g.tents.get_child(0).advance(46)
	g.act(1,"garden/0",false)
	assert(d.berry==3)
	await tap(KEY_V)
	assert(d.whistle>0 and g.sound.call_sound.get_length()>2)
	p.position=Vector3(0,0,10)
	g.phase=0.71
	d.heat=50
	g.Survival.advance(g,p,d,1)
	assert(d.heat>50 and not d.warm)
	d.hot=0.25
	g.Survival.advance(g,p,d,1)
	assert(d.flat==1 and d.hot==0)
	await create_timer(g.sound.call_sound.get_length()+0.3).timeout
	print("PASS camp controls, fuel, cooking, stone, ash, soap, garden, whistle")
	quit()
