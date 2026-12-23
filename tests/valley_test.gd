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
	var f=g.forest
	var v=f.valley
	var top:=0.
	var error:=0.
	var sampled:=0
	for x in range(-93,95,13):
		for z in range(-96,97,11):
			var pos:=Vector3(x+.38,0,z+.24)
			var q:=PhysicsRayQueryParameters3D.create(pos+Vector3.UP*28,pos-Vector3.UP*10,1)
			var ray:Dictionary=f.get_world_3d().direct_space_state.intersect_ray(q)
			assert(not ray.is_empty())
			top=maxf(top,ray.position.y)
			error=maxf(error,absf(v.height(pos)-ray.position.y))
			sampled+=1
	print("Height ",top," max delta ",error)
	assert(top>5.0 and error<.045 and v.height(Vector3.ZERO)==0)
	print("PASS ",sampled," terrain raycasts")
	for node in f.nodes.values(): assert(absf(node.position.y-v.height(node.position))<.002)
	for node in f.get_node("Items").get_children(): assert(absf(node.position.y-v.height(node.position))<.002)
	print("PASS resource and tree heights")
	var p=g.session.get_local_player()
	p.position=v.seat(Vector3(78,0,81))+Vector3.UP*.08
	for i in 30: await physics_frame
	assert(p.is_on_floor() and absf(p.position.y-v.height(p.position))<.1)
	assert(g.accept_pose(1,500,p.position,Vector2.ZERO,false))
	var target=g.Build.spot(p,"fire")
	g.record(["fire",target])
	assert(is_equal_approx(g.fires.get_child(0).position.y,v.height(target)))
	var wolf=g.spawn_wolf("W99",p.position+Vector3.LEFT*6)
	wolf.hunt(g,.016)
	assert(is_equal_approx(wolf.position.y,v.height(wolf.position)))
	print("PASS high ground player, network pose, building, wolf")
	quit()
