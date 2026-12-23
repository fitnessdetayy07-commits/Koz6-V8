extends SceneTree
func _initialize(): run.call_deferred()
func run():
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene=main
	var g=main.get_node("NetworkManager")
	g.save_path="user://pine_test_"+str(Time.get_ticks_usec())+".save"
	g.start(true,"")
	g.prepare(81780)
	await physics_frame
	var forest=g.forest
	var tree=forest.nodes.P0
	var near_mesh=tree.get_node("ScotsPine")
	var proxy=tree.get_node("DistantPine")
	var floor_mesh=tree.get_node("MossBase")
	var count:=0
	for node in forest.nodes.values():
		if node.has_node("ScotsPine"):
			count+=1
			assert(node.get_node("ScotsPine").mesh==near_mesh.mesh)
	assert(count>1 and proxy.visibility_range_begin==near_mesh.visibility_range_end)
	assert(proxy.mesh.surface_get_array_len(0)<near_mesh.mesh.surface_get_array_len(0))
	assert(proxy.mesh.surface_get_material(2)==near_mesh.mesh.surface_get_material(2))
	assert(proxy.mesh.surface_get_material(2).transparency==BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR)
	print("PASS ",count," Scots pines, shared materials and distance ranges")
	forest.fell("P0",true)
	await create_timer(.35).timeout
	assert(tree.rotation.x<0 and floor_mesh.rotation.is_zero_approx())
	await create_timer(1.35).timeout
	assert(not is_instance_valid(tree) and not is_instance_valid(floor_mesh))
	print("PASS detached roots and falling pine")
	quit()
