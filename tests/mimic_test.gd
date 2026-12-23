extends SceneTree
func _initialize(): run.call_deferred()
func run():
	var main=load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene=main
	var g=main.get_node("NetworkManager")
	g.start(true,"")
	g.prepare(81780)
	await physics_frame
	await physics_frame
	var e=g.echo
	var p=g.session.get_local_player()
	var v=g.voice
	assert(not v.enabled and not v.mic)
	var frames:=PackedVector2Array()
	for i in 48000: frames.append(Vector2.ONE*sin(i*.05)*.5)
	var clip=v.encode(frames,48000.)
	assert(clip.size()==24000)
	v.accept(1,clip)
	assert(v.clips.is_empty())
	v.consent(true)
	v.accept(1,clip)
	assert(v.clips[1]==clip)
	print("PASS opt-in, PCM and clip")
	g.act(1,"whistle",false)
	assert(e.calls.has(1))
	var key=InputEventKey.new()
	key.keycode=KEY_F7
	key.pressed=true
	v._input(key)
	assert(e.visible and e.demo and e.mask_id==1)
	var initial_yaw:float=p.rotation.y
	var start:Transform3D=e.global_transform
	for i in 4: e._process(1./60.)
	p.rotation.y+=.82
	for i in 24: e._process(1./60.)
	assert(absf(e.pose.get_node("Face").rotation.y)<.01)
	for i in 19: e._process(1./60.)
	assert(e.pose.get_node("Face").rotation.y>.28)
	p.rotation.y=initial_yaw
	assert(e.global_transform==start)
	e.remaining=0
	e.simulate(.016)
	assert(e.state==e.LURE and e.bait.visible)
	for i in 52: e._process(1./60.)
	assert(e.pose.get_node("Arm1").rotation.x>1.75)
	for i in 96: e._process(1./60.)
	assert(absf(e.pose.get_node("Arm1").rotation.x)<.4)
	print("PASS delayed glance and lure gesture")
	print("PASS preview, disguise, lure")
	v.consent(false)
	assert(v.clips.is_empty())
	e.state=e.HUNT
	e.position=p.position+Vector3.FORWARD*1.2
	e.simulate(.016)
	assert(g.stats[1].hp==100 and e.state==e.FLEE)
	e.active(false)
	assert(e.lure_clock==0. and e.memory.is_empty())
	e.demo=false
	g.phase=.7
	e.simulate(.016)
	e.wait=0
	e.simulate(.016)
	assert(e.visible and e.state==e.WATCH)
	e.position=p.position+Vector3.FORWARD*1.2
	g.stats[1].torch=true
	e.simulate(.016)
	assert(e.state==e.FLEE)
	print("PASS revoke, practice and light")
	g.stats[1].torch=false
	g.stats[1].practice=false
	e.state=e.HUNT
	e.simulate(.016)
	assert(g.stats[1].hp<100 and e.state==e.FLEE)
	g.phase=.1
	e.simulate(.016)
	assert(not e.visible)
	print("PASS hunt, retreat, dawn")
	main.queue_free()
	await process_frame
	await process_frame
	quit()
