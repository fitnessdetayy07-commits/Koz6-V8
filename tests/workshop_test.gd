extends SceneTree
const C=preload("res://ui/crafting_menu.gd")
func _initialize(): run.call_deferred()

func run():
	var main=load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene=main
	var g=main.get_node("NetworkManager")
	g.save_path="user://bench_%s.save"%Time.get_ticks_usec()
	g.start(true,"")
	await physics_frame
	var d=g.stats[1]
	assert(g.stores[1]=={"xp":0})
	g.ui.workshop()
	var b=g.ui.crafting
	assert(b.rows.size()==25 and b.get_node("%Craft").disabled)
	var loaded:={}
	for k in C.NAMES: loaded[k]=1
	b.sync_server(loaded,{})
	assert(b.slot_keys.has("arrow") and b.slot_keys.has("bandage"))
	g.query_stock()
	await process_frame
	await process_frame
	for k in C.RECIPES:
		b.jump(k)
		assert(b.hero.current==k and b.hero.item.mesh.get_aabb().size.length()>0.05)
		var bag=C.RECIPES[k][3].duplicate()
		assert(C.maximum(k,bag)==1)
		var before=bag.duplicate()
		assert(C.reserve(k,2,bag).is_empty() and bag==before)
		var order=C.reserve(k,1,bag)
		assert(C.advance(order,bag,10) and not C.advance(order,bag,1))
		assert(bag[k]==1 and bag.xp==10)
	print("PASS 25 recipes, costs, output and XP")
	b.jump("sword")
	b.get_node("%Materials/Material_steel").get_child(-1).pressed.emit()
	assert(b.selected=="steel")
	b.get_node("%Search").text="komur"
	b.refresh_list()
	assert(b.rows.has("iron") and b.rows.has("steel"))
	b.get_node("%Search").clear()
	g.grant(1,"fiber",12)
	d.wood=8
	d.stone=8
	g.query_stock()
	b.jump("rope")
	b.produce()
	b.jump("arrow")
	b.increment(2)
	b.produce()
	b.jump("plank")
	b.produce()
	b.jump("rope")
	b.produce()
	assert(b.job.waiting.size()==3 and b.get_node("%Craft").disabled)
	g.new_order("arrow",1)
	assert(d.wood==3 and d.stone==5 and g.stores[1].fiber==6)
	b.cancel.pressed.emit()
	assert(g.stores[1].fiber==9 and b.job.waiting.size()==2)
	b.close_menu()
	g.save_camp()
	var path=g.save_path
	g.reset("Test")
	await process_frame
	await process_frame
	g=current_scene.get_node("NetworkManager")
	g.save_path=path
	g.load_camp()
	assert(g.orders[1].waiting.size()==2)
	await create_timer(4.2).timeout
	assert(g.orders.is_empty() and g.stats[1].plank==1 and g.stores[1].arrow==3)
	assert(g.stores[1].rope==1 and C.level(g.stores[1])==2)
	print("PASS queue cap, refund, save, resume, completion and level")
	d=g.stats[1]
	d.hp=50
	g.grant(1,"bandage",1)
	g.ui.workshop()
	b=g.ui.crafting
	var ev:=InputEventMouseButton.new()
	ev.pressed=true
	ev.button_index=MOUSE_BUTTON_LEFT
	b.slot_click(ev,b.slot_keys.find("bandage"))
	assert(d.hp==70 and g.stores[1].bandage==0)
	g.grant(1,"vest",1)
	g.grant(1,"shield",1)
	g.grant(1,"wrap",1)
	assert(g.armor(1)==11)
	g.grant(1,"bow",1)
	g.grant(1,"torch",1)
	g.phase=0.61
	g.spawn_wolf("W90",Vector3(0,0,-3))
	var player=g.session.get_local_player()
	player.get_node("Head").rotation.x=-0.15
	await create_timer(0.12).timeout
	assert(player.lantern.visible)
	g.act(1,"shoot",false)
	assert(g.stores[1].arrow==2 and g.enemies.get_node("W90").hp==1)
	player.hands.show_tool("sword")
	assert(player.hands.tools.sword.visible and not player.hands.tools.axe.visible)
	player.hands.show_tool("pick")
	assert(player.hands.tools.pick.visible and not player.hands.tools.sword.visible)
	print("PASS consumables, armor, torch, ranged hit")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	quit()
