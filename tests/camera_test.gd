extends "res://tests/rpc_test.gd"

func device(g,kind,at):
	g.record(["structure",kind,at,0.])
	return g.structures.get_child(-1)

func run():
	var g=branch(1)
	var client=branch(2)
	await create_timer(.6).timeout
	assert(client.running)
	var p=g.players.get_node("1")
	var friend=g.players.get_node("2")
	var gen=device(g,"generator",Vector3(-3,0,0))
	var monitor=device(g,"monitor",Vector3.ZERO)
	var cam=device(g,"cctv",Vector3(0,0,-4))
	gen.operate({"unlimited":true},false)
	assert(gen.state.power==480.)
	gen.state.power=80.
	g.advance_camp(.51)
	assert(cam.state.lit and monitor.state.lit)
	await physics_frame
	p.position=Vector3(0,0,1.6)
	friend.position=Vector3(1,0,1.6)
	friend.is_crouching=true
	friend.monitor_seat(0.,1.)
	assert(friend.seated)
	var d=g.detector
	var mask=p.camera.cull_mask
	var events=g.history.size()
	d.watch(monitor)
	assert(d.watching and d.display.visible)
	g.test_room=false
	d.elapsed=6.
	d.update_watch(p)
	assert(not d.apparition)
	g.stats[2].observed_since=g.day-3
	d.elapsed=8.
	d.update_watch(p)
	assert(d.subject==friend and d.apparition!=null)
	assert(not (p.camera.cull_mask & d.GHOST) and d.feed.get_camera_3d().cull_mask & d.GHOST)
	for mesh in d.apparition.find_children("*","MeshInstance3D",true,false):
		assert(mesh.layers==d.GHOST)
	assert(friend.position==Vector3(1,0,1.6) and friend.seated)
	gen.set_meta("outage",2.)
	g.advance_camp(.51)
	d.update_watch(p)
	assert(not d.watching and not d.feed and not d.apparition and p.camera.cull_mask==mask)
	g.advance_camp(3.)
	assert(monitor.state.lit and cam.state.lit and events==g.history.size())
	g.stats[1].observed_since=g.day-4
	client.test_room=false
	await create_timer(.85).timeout
	await physics_frame
	var viewer=client.players.get_node("2")
	var buddy=client.players.get_node("1")
	viewer.position=Vector3(.8,0,1.6)
	buddy.position=Vector3(0,0,1.6)
	assert(buddy.get_meta("camera_observed",false))
	var screen=client.structures.get_child(monitor.get_index())
	assert(screen.state.lit)
	client.detector.watch(screen)
	client.detector.elapsed=7.
	client.detector.update_watch(viewer)
	assert(client.detector.subject==buddy and not d.apparition)
	client.detector.visit_age=6.1
	client.detector.update_watch(viewer)
	assert(not client.detector.apparition)
	client.detector.watch(screen)
	assert(not client.detector.watching)
	var panel=device(g,"fuse",Vector3(3,0,0))
	var battery=device(g,"battery",Vector3(4,0,0))
	var cam2=device(g,"cctv",Vector3(3,0,-5))
	g.advance_camp(5.)
	assert(battery.state.charge>0 and panel.state.lit)
	gen.set_meta("outage",8.)
	g.advance_camp(1.)
	assert(monitor.state.lit and cam2.state.lit and battery.state.charge<10.)
	d.watch(monitor)
	d.switch_camera(1)
	assert(d.sensor==cam2)
	var key:=InputEventKey.new()
	key.keycode=KEY_UP
	key.pressed=true
	d._input(key)
	assert(d.infrared.visible)
	d.frames.append(GradientTexture1D.new())
	d.frames.append(GradientTexture1D.new())
	d.start_replay(false)
	d.update_watch(p)
	assert(d.picture.texture==d.frames[0])
	d.live()
	assert(d.picture.texture==d.feed.get_texture())
	panel.operate(g.stats[1],false)
	g.advance_camp(1.)
	d.update_watch(p)
	assert(not monitor.state.lit and not d.watching)
	print("PASS client power sync, local feed and disappearance")
	print("PASS two peers, seat, observation, camera-only double, outage, recovery")
	quit()
