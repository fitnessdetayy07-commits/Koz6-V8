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
	var p=g.session.get_local_player()
	var sky=g.forest.get_node("Sky")
	assert(g.forest.nodes.P0.get_node("ScotsPine").get_surface_override_material(2)==sky.leaf_surface(2))
	sky.apply(.425)
	assert(sky.ground_splat.get_shader_parameter("rain")>.95)
	assert(sky.leaf_surface(2).get_shader_parameter("wind")==sky.get_wind_vec())
	g.sound.weather(p,true)
	assert(g.sound.rain_fx.emitting and g.sound.rain_fx.process_material.gravity.x!=0)
	g.forest.set_lod_quality(0)
	assert(g.forest.meadow_cells[0].visibility_range_end==17)
	g.forest.set_lod_quality(2)
	assert(g.forest.meadow_cells[0].visibility_range_end==42)
	print("PASS canopy, grass LOD, wind and storm")
	var aim:Transform3D=p.ray.global_transform
	var hands=p.hands
	p.velocity=Vector3(0,0,-7.5)
	for i in 18: hands._process(1./60.)
	assert(hands.position.is_finite() and p.ray.global_transform==aim)
	p.velocity=Vector3.ZERO
	hands.turn_lag=Vector2(.05,.05)
	for i in 75: hands._process(1./60.)
	assert(hands.sway.length()<.001 and hands.rotation.is_finite())
	print("PASS damped hands, stationary interaction ray")
	g.record(["fire",Vector3(0,0,-1)])
	var fire=g.fires.get_child(0)
	fire._process(.02)
	assert(fire.smoke.draw_pass_1.material is ShaderMaterial)
	assert(fire.get_node("Glow").light_energy>0)
	print("PASS smoke material and firelight")
	quit()
