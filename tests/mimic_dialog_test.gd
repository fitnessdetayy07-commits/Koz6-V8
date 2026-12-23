extends SceneTree
func _initialize(): run.call_deferred()

func press(key:int):
	for value in [true,false]:
		var e:=InputEventKey.new()
		e.pressed=value
		e.physical_keycode=key
		e.keycode=key
		Input.parse_input_event(e)
		Input.flush_buffered_events()
	await physics_frame
	await physics_frame

func run():
	var main=load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene=main
	var g=main.get_node("NetworkManager")
	g.prepare(81780,true)
	g.add_player(1)
	g.begin()
	await physics_frame
	await physics_frame
	var p=g.session.get_local_player()
	var ui=g.dialog
	await press(KEY_F1)
	assert(not ui.opened)
	await press(KEY_F10)
	await press(KEY_LEFT)
	assert(g.mimic_lab.SHOWS[g.mimic_lab.index][0]=="dialog")
	await press(KEY_F1)
	assert(ui.opened and not p.movement_enabled and ui.prompt.has_focus())
	ui.bridge.stop()
	ui.submit("Ateşten korkuyor musun?")
	assert(ui.last_topic=="fire")
	ui.submit("Neden?")
	assert(ui.response.text.contains("gölgem"))
	await press(KEY_F9)
	assert(not g.voice.enabled and not g.voice.recording and not g.voice.talking)
	var pcm:=PackedByteArray()
	pcm.resize(120000)
	for i in 60000: pcm.encode_s16(2*i,int(21000*sin(.08*i)))
	var python:=OS.get_environment("KOZ_TEST_PYTHON")
	if python!="":
		assert(ui.bridge.launch(python,ProjectSettings.globalize_path("res://Koz6AI/test_transport.py")))
		var end:=Time.get_ticks_msec()+9000
		while not ui.bridge.ready and Time.get_ticks_msec()<end: await process_frame
		assert(ui.bridge.ready and ui.bridge.voice)
		ui.captured("ref",pcm)
		assert(ui.ref.is_empty())
		ui.consent.button_pressed=true
		ui.captured("ref",pcm)
		assert(ui.ref.size()==120000 and g.voice.clips.is_empty())
		ui.captured("speech",pcm)
		assert(ui.busy)
		while ui.busy and Time.get_ticks_msec()<end: await process_frame
		assert(not ui.busy and ui.response.text=="Deneme tamam." and ui.heard.text.contains("Merhaba"))
		assert(is_instance_valid(ui.player))
		var save=g.player_snapshot(1)
		assert(not JSON.stringify(save).contains(Marshalls.raw_to_base64(pcm).left(100)))
		assert(g.history.is_empty() and g.voice.clips.is_empty() and g.voice.streams.is_empty())
		ui.consent.button_pressed=false
		assert(ui.ref.is_empty() and not ui.player and ui.fifo.is_empty())
		print("PASS test double, 320 KB local request, streamed PCM, revocation, no save or voice RPC")
	await press(KEY_ESCAPE)
	assert(not ui.opened and p.movement_enabled and not ui.bridge.ready and ui.ref.is_empty())
	await press(KEY_LEFT)
	await press(KEY_LEFT)
	assert(g.mimic_lab.SHOWS[g.mimic_lab.index][0]=="den")
	for i in 85: g.mimic_lab._physics_process(.1)
	assert(g.mimic_lab.built==6 and g.structures.get_child_count()==0)
	await press(KEY_F10)
	assert(not g.mimic_lab.running)
	print("PASS F1 guard, contextual fallback, F9 separation, close and six-part preview")
	main.queue_free()
	await process_frame
	await process_frame
	quit()
