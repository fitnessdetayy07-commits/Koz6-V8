extends SceneTree
func _initialize():
	run.call_deferred()

func run():
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene=main
	var g=main.get_node("NetworkManager")
	g.save_path="user://test_sandbox_"+str(Time.get_ticks_usec())+".save"
	g.start(true,"")
	g.prepare(81780)
	await create_timer(0.18).timeout
	var p=g.session.get_local_player()
	var d: Dictionary=g.stats[1]
	var rock=g.forest.nodes.H0
	var count:=0
	for node in g.forest.nodes.values():
		if node.get_meta("kind")=="rock":
			count+=1
			assert(node.get_node("RockHull").shape==rock.get_node("RockHull").shape)
			assert(node.get_node("Crag").mesh==rock.get_node("Crag").mesh)
	assert(count>1)
	assert(rock.get_node("Crag").visibility_range_end==rock.get_node("FarCrag").visibility_range_begin)
	assert(rock.get_node("Crag").mesh.surface_get_material(0).normal_enabled)
	print("PASS ",count," granite rocks, hulls and materials")
	p.position=Vector3(5.7,0,-2)
	p.get_node("Head").rotation.x=-.36
	g.stores[1].pick=1
	await physics_frame
	await physics_frame
	assert(p.ray.get_collider()==rock)
	p.attack=true
	await physics_frame
	await physics_frame
	p.attack=false
	assert(g.damage.H0==2 and g.notice.contains("Kazma"))
	d.hit_wait=0
	g.act(1,"hit/H0",false)
	assert(not g.forest.nodes.has("H0") and g.stores[1].ore==4 and g.stores[1].coal==3 and d.flat==1)
	for i in range(1001,1004):
		assert(g.forest.get_node("Items/R%d"%i).is_in_group("stone"))
	print("PASS pickaxe ray, two strikes and resource drops")
	quit()
