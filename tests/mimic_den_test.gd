extends SceneTree
func _initialize(): run.call_deferred()
func run():
	var main=load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene=main
	var g=main.get_node("NetworkManager")
	var path:="user://test_den_only.json"
	g.save_path=path
	g.start(true,"",false,81780)
	await physics_frame
	await physics_frame
	var d:Dictionary=g.stats[1]
	d.observed_since=1.
	g.day=9
	g.phase=.71
	g.echo.mind.observe(1,Vector3(12,0,8),true,false)
	g.echo.mind.sound(1,Vector3.ONE,20.,"Kazma")
	g.echo.mind.repel(1)
	var original:int=d.wood
	for i in 110:
		g.den.advance(g,6.)
		if g.den.step==3: break
	print("İnşaat ",g.den.step," ",g.den.status," ",g.den.anchor)
	assert(g.den.step==3 and d.wood==original)
	assert(g.save_camp())
	var snapshot=g.Session.read_world(path)
	assert(snapshot.players.host.mimic_memory.routes.size()>0)
	assert(not snapshot.players.host.mimic_memory.has("sound"))
	g.reset("reload")
	await process_frame
	await process_frame
	g=current_scene.get_node("NetworkManager")
	g.save_path=path
	g.load_camp()
	assert(g.running and not g.test_room and g.den.step==3)
	assert(g.echo.mind.heat(1,Vector3(12,0,8))>.95)
	assert(g.echo.mind.profile(1).scares>.95)
	assert(not g.echo.mind.profile(1).sound.is_finite())
	var p=g.session.get_local_player()
	var start:Vector3=p.position
	p.position=g.den.anchor
	for i in 10: g.den.advance(g,6.)
	assert(g.den.step==3)
	p.position=start
	for i in 30: g.den.advance(g,6.)
	assert(g.den.done and g.den.step==6 and g.structures.get_child_count()==6)
	assert(g.history.size()==6)
	for i in 15: g.den.advance(g,6.)
	assert(g.structures.get_child_count()==6)
	print("PASS memory, save/reload mid-build, player safety, bounded six-part den")
	current_scene.queue_free()
	await process_frame
	await process_frame
	quit()
