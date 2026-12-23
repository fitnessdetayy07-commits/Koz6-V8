extends "res://tests/rpc_test.gd"
func run():
	var g=branch(1)
	var client=branch(2)
	await create_timer(.55).timeout
	var p=g.session.get_local_player()
	var d=g.stats[1]
	var e=g.encounters
	g.stores[1].fiber=7
	g.start_order(1,"chain/cord",1)
	assert(g.orders[1].steps.size()==2 and g.stores[1].fiber==0)
	g.start_order(1,"cancel",1)
	assert(g.stores[1].fiber==7)
	g.stores[1].merge({"mail":1,"vest":1,"bracer":1,"wrap":1,"sabre":1})
	assert(g.armor(1)==11)
	print("PASS chain refund and armor slots")
	g.test_room=false
	assert(not e.known(g,1,d))
	g.test_room=true
	g.act(1,"talk/village",false)
	assert(not d.has("task_from"))
	for k in e.FACES:
		p.position=e.point(g,k,false)+Vector3.BACK*1.45
		e.refresh(g,p,d)
		assert(e.bodies.has("talk/"+k) and e.bodies.has("nest/"+k))
	p.position=e.point(g,"village",false)+Vector3.BACK*1.45
	g.act(1,"talk/village",false)
	assert(d.get("task_to","")=="mine")
	p.position=e.point(g,"mine",true)+Vector3.BACK*1.5
	e.timer=0.
	g.wild(.1)
	assert(g.enemies.get_child_count()==1 and g.enemies.get_child(0).archetype=="blind")
	var guard=g.enemies.get_child(0)
	guard.position=p.position+Vector3.FORWARD*1.3
	guard.hp=8
	d.counter=1.4
	g.strike(1,str(guard.name))
	assert(guard.hp==3 and d.counter==0 and d.stamina==86)
	g.strike(1,str(guard.name))
	assert(guard.hp==3)
	print("PASS sabre riposte and cooldown")
	for i in 3:
		d.hit_wait=0.
		g.act(1,"nest/mine",false)
	assert(e.health.get("mine",8)==0)
	g.wild(.1)
	assert(g.enemies.get_child_count()==0)
	p.position=e.point(g,"village",false)+Vector3.BACK*1.45
	g.act(1,"talk/village",false)
	g.act(1,"talk/village",false)
	assert(d.casebook.village=="mine" and g.stores[1].steel==1)
	await create_timer(.4).timeout
	assert(client.encounters.health.get("mine",8)==0)
	print("PASS 8 disguises, range check, guard, destruction, reward once and client sync")
	peers.clear()
	quit()
