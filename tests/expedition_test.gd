extends "res://tests/camera_test.gd"
func run():
	var g=branch(1)
	var client=branch(2)
	await create_timer(.6).timeout
	assert(client.running)
	var p=g.players.get_node("2")
	var bike=device(g,"atv",Vector3(3,0,2))
	var gen=device(g,"generator",Vector3(-5,0,0))
	var alarm=device(g,"sensor",Vector3(-3,0,0))
	var fence=device(g,"shock",Vector3(-6,0,-4))
	var trap=device(g,"snare",Vector3(-3,0,-4))
	gen.state.power=90.
	await create_timer(.35).timeout
	await physics_frame
	var foe=g.spawn_wolf("W99",Vector3(-3,0,-3.6),"wolf")
	foe.hp=12
	g.advance_camp(.55)
	assert(alarm.state.alert and fence.state.lit)
	assert(not trap.state.armed and foe.hp==9)
	g.advance_camp(.55)
	assert(foe.hp==9)
	trap.operate({},false)
	assert(trap.state.armed)
	foe.position=Vector3(-6,0,-3.5)
	g.advance_camp(.55)
	assert(foe.hp==7)
	print("PASS alarm, trap, reset and powered fence")
	p.position=Vector3(3,0,3.5)
	g.stats[2].resin=2
	g.act(2,p.structure_key(bike,"refill"),false)
	assert(bike.state.tank>240)
	g.stats[2].wood=4
	g.act(2,p.structure_key(bike,"deposit"),false)
	assert(bike.state.items.wood>0)
	g.act(2,p.structure_key(bike,"withdraw"),false)
	assert(bike.state.items.is_empty())
	g.act(2,p.structure_key(bike,"operate"),false)
	assert(p.ride==bike)
	var initial=bike.position
	var fuel=bike.state.tank
	p.throttle=Vector2(0,-1)
	for i in 15: g.Expedition.drive(g,p,.016)
	assert(bike.position.z<initial.z and bike.state.tank<fuel)
	assert(g.Expedition.navigation(g,p).length()>0)
	await create_timer(.35).timeout
	var driver=client.players.get_node("2")
	assert(driver.ride and driver.ride.structure_type=="atv")
	client.dismount.rpc_id(1)
	await create_timer(.4).timeout
	assert(not driver.ride and not p.ride)
	var pos=bike.position
	bike.position=Vector3.ZERO
	bike.refresh_module()
	assert(bike.position.is_equal_approx(pos))
	print("PASS two peers, vehicle, fuel, cargo, driving, navigation, dismount and parking")
	quit()
