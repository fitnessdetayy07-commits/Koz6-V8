extends SceneTree
func _initialize():
	run.call_deferred()

func run():
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene=main
	var g=main.get_node("NetworkManager")
	g.save_path="user://test_sandbox_"+str(Time.get_ticks_usec())+".save"
	var path: String=g.save_path
	g.start(true,"")
	g.prepare(81780)
	await create_timer(0.18).timeout
	var p=g.session.get_local_player()
	var d: Dictionary=g.stats[1]
	var body=g.forest.get_node("Items/R203")
	var chest=body.get_node("SupplyChest")
	var lid=chest.get_node("Hinge/Lid")
	assert(lid.mesh.surface_get_material(0).normal_enabled)
	assert(chest.get_node("Chest").mesh.get_surface_count()==3)
	p.position=body.position+Vector3(0,0,1.8)
	p.get_node("Head").rotation.x=-.58
	await physics_frame
	await physics_frame
	assert(p.ray.get_collider()==body)
	p.use=true
	await physics_frame
	await physics_frame
	assert(g.gone.has("R203"))
	g.act(1,"R203",false)
	assert(g.stores[1].ore==4 and g.stores[1].coal==3 and g.stores[1].hide==2 and g.stores[1].strap==1)
	await create_timer(.35).timeout
	assert(lid.get_parent().rotation.x < -1.1)
	print("PASS chest ray, E interaction, opening and single grant")
	await create_timer(1.25).timeout
	assert(not is_instance_valid(chest))
	g.save_camp()
	g.reset("Test")
	await process_frame
	await process_frame
	var restored=current_scene.get_node("NetworkManager")
	restored.save_path=path
	restored.load_camp()
	await create_timer(.15).timeout
	assert(not restored.forest.has_node("Items/R203") and restored.stores[1].ore==4)
	assert(not restored.forest.has_node("Terrain/SupplyChest"))
	print("PASS chest state and stock restored without replay")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	quit()
