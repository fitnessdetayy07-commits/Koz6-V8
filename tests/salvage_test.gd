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
	var h=p.hands
	h.set_process(false)
	var aim:Transform3D=p.ray.global_transform
	assert(h.digits.size()==8 and h.sleeves.size()==2)
	for key in ["axe","pick","sword"]:
		h.show_tool(key)
		h.swing=h.swing_duration
		for j in 36:
			h._process(1./60.)
			assert(h.get_node("ToolHolder").transform.is_finite())
			for sleeve in h.sleeves: assert(sleeve.transform.is_finite())
	h.show_tool("axe")
	h.inspect()
	h._process(.48)
	assert(h.inspection>0.)
	h.draw_bow()
	for i in 41:
		h._process(1./60.)
		if i==22:
			assert(h.arrow.visible and h.grip_blend>.95)
			assert(h.cords[1].basis.y.length()>.7)
	assert(not h.bow.visible and h.get_node("ToolHolder").visible)
	h.reach_out()
	h._process(.21)
	assert(h.get_node("LeftHand").position.z<-.6)
	h._process(.29)
	h.consume({"food_serial":0})
	for i in 3:
		var meal={"food_serial":i+1,"last_food":["bottle","berry","cooked"][i]}
		h.consume(meal)
		h._process(.4)
		assert(h.ration.visible and h.ration.mesh and h.ration.transform.is_finite())
		h._process(1.)
		h.consume(meal)
		assert(not h.ration.visible and h.bite==0.)
	assert(p.ray.global_transform==aim)
	print("PASS tools, grip, bow release, inspection, pickup, consumption and aim")
	var f=g.forest
	var sky=f.get_node("Sky")
	var sites=f.stream.sites
	for key in ["snow","facility","radio","village","facility"]:
		var point:Vector3=f.valley.zones[key]
		sites.stream_zones([point])
		assert(sites.active_zones.has(key))
		var area=sites.active_zones[key]
		sky.local_climate(f.valley,point)
		sky.winter_weather(.016)
		if key=="snow":
			assert(sky.snowfall.emitting and sky.vapor.emitting)
			assert(sky.vapor.mesh.material.billboard_keep_scale)
		if key=="facility":
			assert(area.has_node("Hatch") and area.has_node("Vent"))
			assert(not sky.snowfall.visible and not sky.vapor.visible)
		await process_frame
	sites.stream_zones([Vector3.ZERO])
	assert(not sites.active_zones.has("facility"))
	print("PASS winter, indoors, industrial kit and zone reload")
	quit()
