extends SceneTree
const Art=preload("res://scripts/models.gd")
const View=preload("res://ui/item_view.gd")
const Craft=preload("res://ui/crafting_menu.gd")
func _initialize(): run.call_deferred()
func run():
	var tree_mesh=Art.geometry("Crown")
	assert(Art.meshes.size()==55 and tree_mesh==Art.geometry("Crown"))
	var surfaces:=0
	var vertices:=0
	var triangles:=0
	for id in Art.meshes:
		var mesh:ArrayMesh=Art.geometry(id)
		assert(mesh.get_aabb().is_finite() and mesh.get_aabb().size.length()>.01)
		for i in mesh.get_surface_count():
			var material=mesh.surface_get_material(i)
			assert(material is StandardMaterial3D and material.vertex_color_use_as_albedo)
			if material.normal_enabled: assert(material.normal_texture!=null)
			var arrays=mesh.surface_get_arrays(i)
			assert(arrays[Mesh.ARRAY_NORMAL].size()==arrays[Mesh.ARRAY_VERTEX].size())
			vertices+=mesh.surface_get_array_len(i)
			triangles+=int(mesh.surface_get_array_index_len(i)/3.0)
			surfaces+=1
	assert(tree_mesh.surface_get_material(0).transparency==BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR)
	print("PASS 55 meshes, ",surfaces," surfaces, ",vertices," vertices, ",triangles," triangles")
	var preview=View.new()
	root.add_child(preview)
	for key in Craft.RECIPES:
		preview.show_item(key)
		assert(preview.item.mesh==Art.geometry(key.capitalize()))
		assert((preview.item.transform*preview.item.mesh.get_aabb()).get_center().length()<.001)
	var initial=preview.pivot.basis
	var btn:=InputEventMouseButton.new()
	btn.button_index=MOUSE_BUTTON_LEFT
	btn.pressed=true
	preview._gui_input(btn)
	var drag:=InputEventMouseMotion.new()
	drag.relative=Vector2(60,-20)
	drag.button_mask=MOUSE_BUTTON_MASK_LEFT
	preview._gui_input(drag)
	assert(not preview.pivot.basis.is_equal_approx(initial))
	print("PASS 18 centered previews and rotation")
	preview.queue_free()
	var main=load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene=main
	var g=main.get_node("NetworkManager")
	g.start(true,"")
	await create_timer(.2).timeout
	var p=g.session.get_local_player()
	p.hands.draw_bow()
	assert(p.hands.bow.visible)
	await create_timer(.8).timeout
	assert(not p.hands.bow.visible and p.hands.get_node("ToolHolder").visible)
	var f=g.FIRE.instantiate()
	g.fires.add_child(f)
	f.state.meat=0
	for key in ["Raw","Roast","Burnt"]:
		f._process(.01)
		assert(f.steak.mesh==Art.geometry(key))
		f.advance(9)
	f.advance(60)
	f._process(.01)
	assert(not f.get_node("Flames").visible and f.ash_mesh.visible)
	print("PASS bow return and grill stages")
	quit()
