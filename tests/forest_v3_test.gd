extends SceneTree

func _initialize(): run.call_deferred()

func run():
	var main=load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene=main
	var g=main.get_node("NetworkManager")
	g.prepare(81780)
	g.add_player(1)
	g.begin()
	g.set_physics_process(false)
	var p=g.session.get_local_player()
	p.set_physics_process(false)
	var f=g.forest
	var sky=f.get_node("Sky")
	sky.set_process(false)
	await physics_frame
	await physics_frame
	sky.ground_contacts([],2.)
	sky.ground_contacts([Vector3.ZERO],.01)
	assert(sky.leaves[0].get_shader_parameter("active_count")==1)
	sky.ground_contacts([],.42)
	assert(absf(sky.footprints[0].w-.5)<.01)
	sky.ground_contacts([],.45)
	assert(sky.traces.is_empty())
	for i in 18: sky.ground_contacts([Vector3(i,0,0)],.01)
	assert(sky.traces.size()==12)
	sky.apply(.425)
	sky.settle(4.)
	sky.apply(.32)
	sky.settle(2.)
	assert(sky.film_level>.9)
	sky.settle(70.)
	assert(sky.film_level==0.)
	assert(f.nodes.P0.has_node("ScotsPine/Collar"))
	p.position=Vector3(0,0,-5.7)
	p.get_node("Head").rotation.x=-.08
	p.ray.force_raycast_update()
	for i in 4:
		g.stats[1].hit_wait=0
		g.act(1,"hit/P0",false)
	assert(not f.nodes.has("P0"))
	var history=g.history.size()
	var s=f.stream.sites
	var pool:Vector3=f.valley.pools[1]
	s.stream_shores([pool])
	var water=s.shores[1].get_node("Runoff")
	water.set_process(false)
	p.position=pool+Vector3(0,0,4.7)
	assert(f.valley.shore(p.position)==1)
	water.advance(.01,[p])
	assert(water.waves[0].w>.9)
	water.advance(.82,[p])
	assert(absf(water.waves[0].w-.5)<.06)
	water.advance(.86,[p])
	assert(water.waves[0].w==0. and water.cursor==1)
	s.stream_shores([Vector3.ZERO])
	await process_frame
	await process_frame
	assert(not is_instance_valid(water))
	s.stream_zones([f.valley.zones.falls])
	assert(s.active_zones.falls.has_node("Cascade"))
	s.stream_zones([Vector3.ZERO])
	p.position=Vector3(0,0,-5.7)
	f.stream.ensure(p.position)
	assert(g.history.size()==history and not f.nodes.has("P0"))
	print("FOREST V3 PASS")
	main.queue_free()
	await process_frame
	await process_frame
	quit()
