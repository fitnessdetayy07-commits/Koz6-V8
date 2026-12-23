extends "res://tests/build_menu_test.gd"

func run():
	var main=load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene=main
	var g=main.get_node("NetworkManager")
	g.start(true,"")
	await physics_frame
	await physics_frame
	var p=g.session.get_local_player()
	g.stats[1].raw=1
	g.record(["fire",Vector3(0,0,-.1)])
	p.get_node("Head").rotation.x=-.53
	await physics_frame
	await physics_frame
	var e:=InputEventKey.new()
	e.keycode=KEY_E
	e.physical_keycode=KEY_E
	e.pressed=true
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await create_timer(.45).timeout
	assert(g.ui.build_menu.visible and g.ui.build_menu.page==3 and g.stats[1].raw==1)
	e.pressed=false
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await tap(KEY_ESCAPE)
	await tap(KEY_E)
	assert(g.stats[1].raw==0 and g.fires.get_child(0).stage()==1)
	print("PASS hold opens actions without cooking, tap cooks once")
	quit()
