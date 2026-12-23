extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var main=load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene=main
	var g=main.get_node("NetworkManager")
	var ui=g.ui
	g.save_path="user://free_test_only.json"
	ui.room_mode.select(1)
	ui.new_camp()
	await physics_frame
	await physics_frame
	var d:Dictionary=g.stats[1]
	var p=g.session.get_local_player()
	assert(g.test_room and g.free_test and d.unlimited and d.practice)
	for key in g.Craft.MASS: assert(g.combined(1)[key]>0)
	for key in g.forest.FIELD_ITEMS: assert(d.field_kit[key]>0)
	assert(g.Craft.mass(g.combined(1))==0)
	assert(g.lock_hint("R865")=="")
	ui.workshop()
	var menu=ui.crafting
	menu.jump("steel")
	assert(not menu.get_node("%Craft").disabled)
	menu.quantity=99
	menu.produce()
	assert(g.stores[1].steel==198 and g.orders.is_empty() and g.stores[1].ore==99)
	menu.close_menu()
	print("PASS test menu, equipment, field kit, instant tier II craft and free weight")
	for x in range(625):
		p.position=g.forest.valley.seat(Vector3((x%25-12)*4,0,(floori(x/25.)-12)*4+3.1))
		if g.Build.layout(g,p,"base",0,d).error=="": break
	g.act(1,"house/base/0",false)
	assert(g.structures.get_child_count()==1 and d.wood==99 and d.stone==99)
	g.act(1,"house/base/0",false)
	assert(g.structures.get_child_count()==1)
	g.record(["fire",p.position+Vector3.RIGHT])
	g.act(1,"resin/0",false)
	g.act(1,"test_meat/0",false)
	assert(d.resin==99 and d.raw==99 and g.fires.get_child(0).stage()==1 and not g.fires.get_child(0).state.get("fish",false))
	g.act(1,"cook/0",false)
	g.act(1,"cook/0",false)
	assert(g.fires.get_child(0).state.fish and d.fish==99)
	d.stamina=0
	g.survive(p,d,.1)
	assert(d.stamina==100)
	print("PASS free placement, collision rejection, fire, meat, fish and stamina")
	assert(g.save_camp())
	var path=g.save_path
	g.reset("reload")
	await process_frame
	await process_frame
	var restored=current_scene.get_node("NetworkManager")
	restored.save_path=path
	restored.load_camp()
	await physics_frame
	assert(restored.free_test and restored.stats[1].unlimited and restored.structures.get_child_count()==1)
	restored.reset("normal")
	await process_frame
	await process_frame
	var normal=current_scene.get_node("NetworkManager")
	normal.start(true,"",false,81780,true)
	await physics_frame
	assert(not normal.free_test and not normal.stats[1].has("unlimited"))
	normal.new_order("instant/steel",99)
	normal.new_order("steel",99)
	assert(normal.stores[1].get("steel",0)==0 and normal.stats[1].wood==0)
	print("PASS test save/load and normal room isolation")
	quit()
