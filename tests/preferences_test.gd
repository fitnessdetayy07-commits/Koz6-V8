extends SceneTree

func _initialize(): run.call_deferred()

func tap(code:int):
	for pressed in [true,false]:
		var e
		if code<0:
			e=InputEventMouseButton.new()
			e.button_index=-code
			e.position=Vector2(2,2)
		else:
			e=InputEventKey.new()
			e.physical_keycode=code
			e.keycode=code
		e.pressed=pressed
		root.push_input(e,true)
	await process_frame

func run():
	var m=load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	current_scene=m
	var g=m.get_node("NetworkManager")
	var ui=g.ui
	var panel=ui.prefs
	var binds=panel.binds
	var mix=g.sound.mix
	var old:=ConfigFile.new()
	var loaded:bool=old.load(ui.SETTINGS_PATH)==OK
	g.prepare(81780,true)
	g.add_player(1)
	g.begin()
	await physics_frame
	await physics_frame
	var actor=g.session.get_local_player()
	await tap(KEY_F2)
	assert(ui.settings.visible and not actor.movement_enabled)
	assert(mix.music.stream.loop and mix.canopy.stream.loop and not mix.click.stream.loop)

	assert(mix.music.stream.get_length()>22. and mix.canopy.stream.get_length()>13.)
	assert(mix.music.bus=="Music" and mix.click.bus=="Interface" and g.sound.wind.bus=="Nature")
	panel.select(0)
	panel.reset_page()
	panel.sliders.Voice.value=0
	panel.sliders.Effects.value=35
	assert(AudioServer.is_bus_mute(AudioServer.get_bus_index("Voice")))
	assert(is_equal_approx(AudioServer.get_bus_volume_linear(AudioServer.get_bus_index("Effects")),.35))
	panel.muted.button_pressed=true
	assert(AudioServer.is_bus_mute(0))
	panel.muted.button_pressed=false
	assert(not AudioServer.is_bus_mute(0))
	print("PASS audio assets, buses, levels and mute")
	panel.select(1)
	panel.reset_page()
	assert(binds.keys.size()==binds.reverse.size())
	for a in binds.keys: assert(binds.valid(binds.keys[a]))
	panel.search.text_changed.emit("ileri")
	assert(panel.key_buttons.move_forward.get_parent().visible and not panel.key_buttons.jump.get_parent().visible)
	panel.search.text_changed.emit("")
	panel.listen("interact")
	await tap(KEY_F5)
	assert(panel.waiting=="interact")
	await tap(KEY_ESCAPE)
	assert(ui.settings.visible and panel.waiting=="")
	panel.listen("interact")
	await tap(KEY_F)
	assert(binds.keys.interact==KEY_E)
	await tap(KEY_F)
	assert(binds.keys.interact==KEY_F and binds.keys.deposit==KEY_E)
	assert(binds.prompt("[E] al [F] ver")=="[F] al [E] ver")
	panel.listen("controls_help")
	await tap(-8)
	assert(binds.keys.controls_help==-8)
	panel.listen("move_forward")
	await tap(KEY_UP)
	assert(binds.keys.move_forward==KEY_UP)
	panel.select(2)
	panel.reset_page()
	panel.invert_y.button_pressed=true
	panel.sensitivity_y.value=75
	ui.sensitivity.value=150
	await tap(KEY_F2)
	assert(not ui.settings.visible and actor.movement_enabled)
	var check:=ConfigFile.new()
	var valid:bool=check.load(ui.SETTINGS_PATH)==OK
	if loaded: old.save(ui.SETTINGS_PATH)
	elif valid: DirAccess.remove_absolute(ui.SETTINGS_PATH)
	assert(valid and check.get_value("audio","Effects")==35 and check.get_value("mouse","invert_y"))
	binds.reset()
	binds.read(check)
	assert(binds.keys.interact==KEY_F and binds.keys.controls_help==-8)
	assert(InputMap.action_get_events("move_forward")[0].physical_keycode==KEY_UP)
	assert(is_equal_approx(actor.mouse_sensitivity,.003) and actor.mouse_axes==Vector2(1,-.75))
	var motion:=InputEventMouseMotion.new()
	motion.relative=Vector2(10,10)
	var before:float=actor.get_node("Head").rotation.x
	actor._unhandled_input(motion)
	assert(is_equal_approx(actor.get_node("Head").rotation.x-before,.0225))
	await tap(KEY_H)
	assert(not ui.help_panel.visible)
	await tap(-8)
	assert(ui.help_panel.visible)
	await tap(-8)
	await tap(KEY_P)
	assert(ui.journal.visible)
	await tap(KEY_P)
	assert(not ui.journal.visible)
	await tap(KEY_L)
	assert(ui.hud.get_node("TrailMap").visible)
	await tap(KEY_L)
	assert(not ui.hud.get_node("TrailMap").visible)
	print("PASS %d bindings, conflict, cancellation, search, mouse, settings reload, journal and map"%binds.keys.size())
	binds.reset()
	assert(InputMap.action_get_events("interact")[0].physical_keycode==KEY_E)
	quit()
