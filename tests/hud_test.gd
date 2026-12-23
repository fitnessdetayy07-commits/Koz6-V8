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
	await physics_frame
	await physics_frame
	var p=g.session.get_local_player()
	var ui=g.ui
	var env=g.forest.get_node("Sky")
	assert(env.environment.tonemap_mode==Environment.TONE_MAPPER_ACES and env.sun.shadow_enabled)
	assert(env.soil.normal_texture is NoiseTexture2D and env.soil.roughness_texture is NoiseTexture2D)
	assert(ui.time_label.text.contains("17.51") and ui.bars.size()==5 and ui.slot_buttons.size()==5)
	assert(not ui.help_panel.visible and p.active_slot()==4)
	await tap(KEY_H)
	assert(ui.help_panel.visible)
	await tap(KEY_H)
	assert(not ui.help_panel.visible)
	await tap(KEY_4)
	assert(not p.equipped and not p.hands.get_node("ToolHolder").visible)
	await tap(KEY_5)
	assert(p.builder.mode=="fire" and p.active_slot()==5)
	await tap(KEY_4)
	assert(p.builder.mode=="" and p.equipped)
	await tap(KEY_ESCAPE)
	assert(not p.captured)
	ui.slot_buttons[4].pressed.emit()
	assert(p.captured and p.builder.mode=="fire")
	await tap(KEY_5)
	assert(p.builder.mode=="")
	print("PASS clock, meters, H, axe, preview and mouse slots")
	var d:Dictionary=g.stats[1]
	d.food=1.0
	d.water=1.0
	d.berry=1
	d.cooked=1
	for i in 3:
		await create_timer(0.18).timeout
		await tap(KEY_1+i)
		assert(d[ui.SLOT_KEYS[i]]==0 and ui.slot_text[i].text.ends_with("×0"))
	assert(d.food>90 and d.water>95)
	await tap(KEY_TAB)
	await tap(KEY_5)
	await tap(KEY_H)
	assert(ui.crafting.visible and not ui.help_panel.visible and p.builder.mode=="")
	await tap(KEY_TAB)
	await tap(KEY_Z)
	await tap(KEY_5)
	assert(ui.crafting.visible and not ui.hud.visible and p.builder.mode=="")
	ui.crafting.close_menu()
	assert(ui.hud.visible and p.movement_enabled)
	print("PASS food, water, Tab and workbench isolation")
	quit()

