extends SceneTree
func _initialize(): run.call_deferred()
func run():
	var main=load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene=main
	var g=main.get_node("NetworkManager")
	g.start(true,"")
	g.prepare(81780)
	var v=g.forest.valley
	var s=g.forest.stream
	var p=g.session.get_local_player()
	var max_error:=0.
	for pos in [Vector3(997,0,997),Vector3(-997,0,-997),Vector3(-99,0,101),Vector3(675,0,-635),v.wreck+Vector3.BACK*6,v.lodge+Vector3.BACK*4.3]:
		p.position=v.seat(pos)+Vector3.UP*.08
		p.velocity=Vector3.ZERO
		s.ensure(pos)
		var body=s.loaded[s.cell(pos)].root.get_node("Ground")
		for vertex in body.get_child(1).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			var world=body.position+vertex
			assert(absf(world.y-v.height(world))<.001)
		for j in 15: await physics_frame
		print(pos," -> ",p.position)
		assert(p.is_on_floor())
		assert(g.accept_pose(1,900+Engine.get_physics_frames(),p.position,Vector2.ZERO,false))
		var query:=PhysicsRayQueryParameters3D.create(pos+Vector3.UP*70,pos-Vector3.UP*50,1)
		var hit=p.get_world_3d().direct_space_state.intersect_ray(query)
		assert(not hit.is_empty())
		max_error=maxf(max_error,absf(hit.position.y-v.height(pos)))
	print("PASS outer terrain corners and elevation ",max_error)
	assert(max_error<.1)
	assert(g.stats[1].atlas.size()==2)
	g.use_site(1,"door")
	assert(s.sites.switches.door)
	for i in 35: await physics_frame
	Input.action_press("move_forward")
	for j in 56: await physics_frame
	Input.action_release("move_forward")
	assert(p.position.z<v.lodge.z+1.45)
	print("PASS walk inside ",p.position)
	p.velocity=Vector3.ZERO
	p.position=v.lodge+Vector3(0,.1,-.8)
	g.use_site(1,"drawer0")
	assert(s.sites.switches.drawer0)
	g.use_site(1,"drawer0")
	g.use_site(1,"drawer0")
	assert(g.stores[1].bandage==1)
	print("PASS exploration, door, single loot")
	var c=s.cell(p.position)
	var key=s.loaded[c].keys_list[0]
	g.record(["cut",key])
	s.unload(c)
	s.ensure(p.position)
	assert(not g.forest.nodes.has(key))
	print("PASS chunk reload and removed resources")
	g.save_path="user://test-forest-save.json"
	g.save_camp()
	var path=g.save_path
	var save=g.Session.read_world(path)
	assert(save.players.host.stats.atlas.size()==2)
	g.reset("Test")
	await process_frame
	await process_frame
	var game=current_scene.get_node("NetworkManager")
	game.save_path=path
	game.load_camp()
	for i in 18: await physics_frame
	assert(game.forest.stream.sites.switches.door)
	assert(game.gone.has("R820"))
	assert(game.stats[1].atlas.size()==2 and game.session.get_local_player().is_on_floor())
	assert(not game.forest.nodes.has(key))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("PASS remote position, cabin and discovery save")
	quit()
