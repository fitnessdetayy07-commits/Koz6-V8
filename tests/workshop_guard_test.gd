extends "res://tests/rpc_test.gd"

func run():
	var g=branch(1)
	var client=branch(2)
	await create_timer(.55).timeout
	var p=g.session.get_local_player()
	var d=g.stats[1]
	var here:Vector3=p.position
	g.record(["structure","bench",here+Vector3.RIGHT*2,0.])
	g.record(["structure","chest",here+Vector3.LEFT*2,0.])
	var a=g.structures.get_child(-1)
	g.record(["structure","chest",here+Vector3.BACK*2,0.])
	var b=g.structures.get_child(-1)
	a.state.items={"fiber":3,"ore":10}
	b.state.items={"fiber":3}
	g.stores[1].fiber=1
	g.start_order(1,"chain/cord",1)
	assert(not g.orders.has(1))
	for box in [a,b]: g.act(1,p.structure_key(box,"share"),false)
	g.query_stock()
	var c=g.ui.crafting
	assert(c.stock.depot.fiber==6 and c.stock.fiber==1 and not g.stores[1].has("depot"))
	c.jump("cord")
	assert(not c.get_node("%Craft").disabled)
	c.produce()
	assert(g.orders[1].sources.size()==2 and g.stores[1].fiber==0 and b.state.items.is_empty())
	g.session.get_player(2).position=here
	g.stores[2].fiber=1
	g.start_order(2,"chain/cord",1)
	assert(not g.orders.has(2) and g.stores[2].fiber==1)
	g.start_order(1,"cancel",1)
	assert(g.stores[1].fiber==1 and a.state.items.fiber==3 and b.state.items.fiber==3)
	b.state.hp=0
	g.start_order(1,"chain/cord",1)
	assert(not g.orders.has(1))
	b.state.hp=60
	g.start_order(1,"rope",1)
	assert(a.state.items.fiber==1 and g.stores[1].fiber==0)
	a.state.hp=0
	g.start_order(1,"cancel",1)
	assert(g.stores[1].fiber==3 and a.state.items.fiber==1)
	assert(g.Craft.duration("steel",{"forge":true})<g.Craft.duration("steel",{}))
	print("PASS linked stock, mixed chain, competing player, exact refund, missing chest and station speed")
	g.stores[1].merge({"sword":1,"sabre":1,"shield":1,"mail":1,"bracer":1,"bow":1,"longbow":1})
	g.start_order(1,"equip/sword",1)
	g.start_order(1,"equip/bow",1)
	assert(not g.preferred(1,"sabre") and not g.preferred(1,"longbow"))
	d.strain="shell"
	d.adapt_shell=100.
	assert(g.armor(1)==19 and g.armor(1,false)==15)
	d.stamina=100.
	d.hit_wait=0.
	p.rotation.y=0
	g.act(1,"guard",false)
	g.act(1,"guard",false)
	assert(d.stamina==92 and d.block_time>0)
	assert(g.bite(1,here+Vector3.FORWARD,25)==0 and d.counter>0)
	d.guard_wait=0.
	g.act(1,"guard",false)
	assert(g.bite(1,here+Vector3.BACK,25)==10)
	d.block_time=.15
	assert(g.bite(1,here+Vector3.FORWARD,25)==2)
	assert(not g.player_snapshot(1).stats.has("block_time"))
	print("PASS loadout, directional armor, shell, parry, recovery and late block")
	peers.clear()
	quit()
