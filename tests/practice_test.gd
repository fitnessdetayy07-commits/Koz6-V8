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
func run():
	var main=load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene=main
	var g=main.get_node("NetworkManager")
	g.start(true,"")
	await create_timer(0.2).timeout
	var d=g.stats[1]
	var p=g.session.get_local_player()
	assert(d.practice and not g.ui.has_node("InventoryUI"))
	d.food=0
	d.water=0
	d.heat=0
	g.phase=0.74
	g.survive(p,d,600.0)
	assert(d.hp==100 and d.down==0)
	print("PASS default protection during hunger, dehydration and freezing")
	g.phase=0.3
	p.position=g.forest.get_node("Items/R203").position
	g.act(1,"R203",false)
	g.act(1,"R203",false)
	g.act(1,"R204",false)
	assert(g.stores[1].ore==4 and g.stores[1].coal==3 and g.stores[1].strap==1 and g.stores[1].hide==2)
	assert(g.stores[1].fiber==3 and g.stores[1].herb==3)
	await create_timer(0.15).timeout
	assert(g.ui.bag.text.contains("Lif 3"))
	print("PASS field materials, single pickup, HUD fiber")
	await tap(KEY_TAB)
	var b=g.ui.crafting
	assert(b.visible and not p.movement_enabled and b.supply_button.visible)
	b.jump("axe")
	assert(not b.supply_button.disabled and b.get_node("%Craft").disabled)
	b.supply_button.pressed.emit()
	assert(d.stone==2 and d.wood==1 and g.stores[1].fiber==3)
	assert(not b.get_node("%Craft").disabled and b.supply_button.disabled)
	b.produce()
	assert(d.stone==0 and d.wood==0 and g.stores[1].fiber==1)
	await tap(KEY_F8)
	assert(not d.practice and not b.supply_button.visible)
	g.new_order("supply/axe",1)
	assert(d.wood==0)
	b.get_node("%Search").grab_focus()
	await tap(KEY_TAB)
	assert(not b.visible and p.movement_enabled)
	g.survive(p,d,1)
	assert(d.hp<100)
	await tap(KEY_F8)
	assert(d.practice and d.hp==100)
	print("PASS Tab, material top-up, crafting, F8 and normal damage")
	for k in b.RECIPES:
		g.new_order("supply/"+k,1)
		var bag=g.combined(1)
		for part in b.RECIPES[k][3]:
			assert(bag.get(part,0)>=b.RECIPES[k][3][part])
	print("PASS ingredients for all 18 recipes")
	quit()
