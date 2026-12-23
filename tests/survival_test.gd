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
	p.position=Vector3(0,0,-5.7)
	p.get_node("Head").rotation.x=-0.08
	await physics_frame
	await physics_frame
	assert(p.ray.get_collider()==g.forest.nodes.P0)
	p.attack=true
	await physics_frame
	await physics_frame
	assert(g.damage.P0==1)
	for i in 3:
		d.hit_wait=0
		g.act(1,"hit/P0",false)
	assert(not g.forest.nodes.has("P0"))
	assert(g.stores[1].fiber==3 and g.notice.contains("+3 lif"))
	assert(g.forest.get_node("Items/R1001").is_in_group("wood"))
	p.position=Vector3(5.7,0,-2)
	for i in 3:
		d.hit_wait=0
		g.act(1,"hit/H0",false)
	assert(not g.forest.nodes.has("H0") and g.next_item==1007)
	print("PASS axe, drops and rock")
	p.position=Vector3(0,0,2)
	d.wood=8
	d.stone=2
	p.builder.choose("fire")
	await physics_frame
	await physics_frame
	assert(p.builder.active)
	p.attack=true
	await create_timer(0.15).timeout
	assert(g.fires.get_child_count()==1 and d.wood==5)
	d.raw=1
	g.act(1,"cook",false)
	var fire=g.fires.get_child(0)
	assert(d.raw==0 and d.cooked==0 and fire.stage()==1)
	fire.advance(9)
	g.act(1,"cook",false)
	assert(d.cooked==1 and d.raw==0)
	d.food=10
	d.water=20
	g.act(1,"eat/cooked",false)
	g.act(1,"eat/bottle",false)
	assert(d.food==75 and d.water==90)
	p.rotation.y=-PI/2
	assert(g.Build.reason(g,p,"tent",d)=="", "Test alanı çadır için uygun değil")
	g.act(1,"tent",false)
	assert(g.tents.get_child_count()==1 and d.wood==0)
	assert(d.resin==1 and d.flat==1 and d.boost>0)
	g.act(1,"resin/0",false)
	g.act(1,"stone/0",false)
	g.act(1,"bed/0",false)
	assert(d.hot==0 and g.tents.get_child(0).state.hot>0)
	g.phase=0.6
	g.act(1,"rest",false)
	assert(d.heat==100)
	assert(g.day==2 and g.phase<0.5 and FileAccess.file_exists(path))
	print("PASS build, cook, consume, tent sleep and save")
	g.phase=0.7
	g.wave_wait=0
	g.wild(0.02)
	d.stamina=100
	var wolf=g.enemies.get_child(0)
	wolf.position=Vector3(1,0,0)
	wolf.hunt(g,0.02)
	assert(wolf.velocity.x>0)
	p.position=Vector3(0,0,6)
	d.warm=false
	wolf.position=Vector3(1.1,0,6)
	var health: float=d.hp
	wolf.hunt(g,0.016)
	assert(d.hp==health and d.practice)
	g.new_order("practice",1)
	wolf.cooldown=0
	wolf.hunt(g,0.016)
	assert(d.hp<health)
	for i in 3:
		d.hit_wait=0
		g.act(1,"hit/W1",false)
	assert(g.enemies.get_child_count()==0 and g.next_item==1009)
	print("PASS wolf spawn, fear, bite, kill and meat")
	g.reset("Test")
	await process_frame
	await process_frame
	var restored=current_scene.get_node("NetworkManager")
	restored.save_path=path
	restored.load_camp()
	await create_timer(0.12).timeout
	assert(restored.day==2 and restored.tents.get_child_count()==1 and restored.fires.get_child_count()==1)
	assert(restored.fires.get_child(0).state.kind=="resin" and restored.tents.get_child(0).state.hot>0)
	assert(not restored.forest.nodes.has("P0") and restored.next_item==1007)
	print("PASS world restore")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	quit()
