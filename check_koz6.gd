extends SceneTree
const Assets = preload("res://scripts/koz6_assets.gd")
const Structure = preload("res://scenes/buildings/structure.gd")

func _initialize():
	run.call_deferred()

func run():
	for key in Assets.PAIRS:
		var body := StaticBody3D.new()
		root.add_child(body)
		var group := Assets.mount(body,key)
		assert(group != null and body.get_shape_owners().size()>0)
		var near_count := 0
		var far_count := 0
		for m in group.find_children("*","MeshInstance3D",true,false):
			assert(m.name not in ["Water","Bulb","Power","Meat0","Meat1","Meat2","Ruins"])
			if m.visibility_range_begin > 0: far_count += 1
			if m.visibility_range_end > 0: near_count += 1
		assert(near_count > 0 and near_count == far_count)
		if key == "crate_supply":
			assert(group.has_node("Hinge/Lid") and group.has_node("Hinge/LidFar"))
		body.free()
	for kind in ["panel","door","window","wall","chest"]:
		var host := Structure.new()
		host.structure_type = kind
		root.add_child(host)
		assert(host.has_node("SupplyChest" if kind=="chest" else "K6Model"))
		if kind == "door":
			assert(host.has_node("Leaf") and host.has_node("Slide"))
			host.state.open = true
			host.refresh_structure()
			assert(host.get_node("Slide").disabled)
		if kind == "panel":
			host.damage_structure(500)
			assert(host.get_node("Ruins").visible and host.get_node("K6Damage").visible)
			host.state.hp = 60
			host.refresh_structure()
			assert(host.get_node("K6Model").visible and not host.get_node("K6Damage").visible)
		host.queue_free()
	await process_frame
	print("PASS Koz6 GLB pairs, LOD ranges, shapes, V6 nodes, door and repair")
	quit()

