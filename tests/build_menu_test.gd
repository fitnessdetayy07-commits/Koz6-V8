extends SceneTree

func _initialize():
	run.call_deferred()

func tap(code:int):
	for state in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=code
		e.physical_keycode=code
		e.pressed=state
		Input.parse_input_event(e)
		Input.flush_buffered_events()
	await physics_frame
	await physics_frame

func mouse(button:int,point:=Vector2(400,320)):
	for state in [true,false]:
		var e:=InputEventMouseButton.new()
		e.button_index=button
		e.position=point
		e.global_position=point
		e.pressed=state
		root.push_input(e,true)
		await process_frame
	await physics_frame
	await physics_frame
	await process_frame

func run():
	var main=load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene=main
	var g=main.get_node("NetworkManager")
	g.start(true,"")
	await physics_frame
	await physics_frame
	var p=g.session.get_local_player()
	var m=g.ui.build_menu
	var d=g.stats[1]
	await tap(KEY_B)
	assert(m.visible and not p.movement_enabled and m.grid.get_child_count()==8)
	var old=d.wood
	for i in 3:
		m.tabs[i].pressed.emit()
		assert(m.grid.get_child_count()==m.GROUPS[i].size())
	m.tabs[0].pressed.emit()
	await process_frame
	await mouse(MOUSE_BUTTON_LEFT,m.grid.get_node("stairs").get_global_rect().get_center())
	assert(not m.visible and p.builder.mode=="stairs" and p.movement_enabled)
	assert(p.hands.hammer.visible and not p.hands.tools[p.hands.active_tool].visible)
	await tap(KEY_R)
	assert(p.builder.turns==1 and old==d.wood and not p.attack)
	await mouse(MOUSE_BUTTON_RIGHT)
	assert(not m.visible and p.builder.mode=="" and not p.hands.hammer.visible)
	for group in m.GROUPS:
		for kind in group:
			p.builder.choose(kind)
			await physics_frame
			assert(p.builder.mode==kind)
	p.builder.choose("")
	print("PASS build menu, grid click, hammer, rotation and cancel")
	await tap(KEY_F4)
	assert(m.visible)
	await tap(KEY_TAB)
	assert(not m.visible and g.ui.crafting.visible and not p.movement_enabled)
	g.ui.crafting.close_menu()
	await tap(KEY_B)
	await tap(KEY_ESCAPE)
	assert(not m.visible and p.captured)
	d.wood=5
	g.record(["fire",Vector3(0,0,-.1)])
	p.get_node("Head").rotation.x=-.53
	await physics_frame
	await physics_frame
	await mouse(MOUSE_BUTTON_RIGHT)
	assert(m.visible and m.page==3 and m.grid.get_child_count()==8)
	await mouse(MOUSE_BUTTON_LEFT,m.grid.get_child(1).get_global_rect().get_center())
	assert(not m.visible and d.wood==4 and p.captured and g.fires.get_child(0).state.left>50)
	print("PASS crafting isolation, escape and one fuel submission")
	d.wood=6
	d.stone=4
	for cell in range(625):
		p.position=g.forest.valley.seat(Vector3((cell%25-12)*4,0,(floori(cell/25.)-12)*4+3.1))
		if p.builder.layout(g,p,"base",0,d).error=="": break
	await tap(KEY_B)
	m.tabs[0].pressed.emit()
	m.grid.get_node("base").pressed.emit()
	await physics_frame
	await physics_frame
	assert(p.builder.active)
	var n:int=g.structures.get_child_count()
	await mouse(MOUSE_BUTTON_LEFT)
	assert(g.structures.get_child_count()==n+1 and d.wood==0 and d.stone==0)
	await mouse(MOUSE_BUTTON_LEFT)
	assert(g.structures.get_child_count()==n+1 and d.wood==0 and d.stone==0)
	await mouse(MOUSE_BUTTON_RIGHT)
	var base=g.structures.get_child(n)
	p.position=base.position+Vector3(0,.1,2.68)
	p.get_node("Head").rotation.x=-.81
	await physics_frame
	await physics_frame
	await mouse(MOUSE_BUTTON_RIGHT)
	assert(m.visible and m.focus_object==base)
	m.grid.get_child(-1).pressed.emit()
	assert(g.structures.get_child_count()==n+1)
	m.grid.get_child(-1).pressed.emit()
	await physics_frame
	assert(g.structures.get_child_count()==n and d.wood==3 and d.stone==2 and not m.visible and p.captured)
	print("PASS single placement charge, invalid repeat, confirmed removal and refund")
	quit()
