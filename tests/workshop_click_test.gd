extends SceneTree
func _initialize():
	run.call_deferred()
func click(control):
	await process_frame
	await process_frame
	var pos:Vector2=control.get_global_rect().get_center()
	var motion:=InputEventMouseMotion.new()
	motion.position=pos
	root.push_input(motion,true)
	for state in [true,false]:
		var ev:=InputEventMouseButton.new()
		ev.position=pos
		ev.pressed=state
		ev.button_index=MOUSE_BUTTON_LEFT
		root.push_input(ev,true)
		await process_frame
func run():
	var b=load("res://ui/crafting_menu.tscn").instantiate()
	root.add_child(b)
	await click(b.rows["pick"])
	assert(b.selected=="pick")
	await click(b.get_node("%Materials/Material_iron").get_child(-1))
	assert(b.selected=="iron")
	await click(b.get_node("%Craft"))
	assert(b.job.item=="iron")
	b.queue_free()
	await process_frame
	await process_frame
	print("PASS click recipe, ingredient, craft")
	quit()
