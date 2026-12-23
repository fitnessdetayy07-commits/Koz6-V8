extends "res://tests/rpc_test.gd"

func run():
	var host=branch(1)
	var client=branch(2)
	await create_timer(.35).timeout
	assert(host.running and client.running)
	var ui=client.ui
	var panel=ui.prefs.microphone
	ui.settings.show()
	ui.prefs.select(ui.prefs.MIC)
	assert(panel.is_visible_in_tree() and ui.echo_option.is_visible_in_tree() and not ui.echo_option.disabled)
	assert(not client.voice.enabled and not host.voice.allowed.has(2))
	panel.mode.item_selected.emit(2)
	assert(client.voice.mode==2)
	panel.gain.value=145
	assert(is_equal_approx(client.voice.gain,1.45))
	client.voice.mode=0
	ui.settings.hide()
	var voice=client.voice
	var cfg:=ConfigFile.new()
	panel.save(cfg)
	assert(cfg.get_value("voice","gain")==145 and not cfg.has_section_key("voice","enabled"))
	var frame:=PackedByteArray()
	frame.resize(host.VOICE_BYTES)
	frame.encode_s16(0,1024)
	client.voice_frame.rpc_id(1,1,frame)
	await create_timer(.10).timeout
	assert(host.voice.streams.has(2) and host.voice.streams[2].seq==1)
	assert(host.voice.streams[2].player.bus=="Voice")
	assert(host.voice.clips.is_empty() and host.voice.allowed.is_empty())
	host.voice.stream_frame(2,0,frame)
	assert(host.voice.streams[2].seq==1)
	host.route_voice(1,2,frame)
	await create_timer(.12).timeout
	assert(client.voice.streams.has(1) and client.voice.streams[1].seq==2)
	assert(not client.voice.streams.has(2))
	print("PASS bidirectional proximity chat without imitation consent, order, playback bus and settings")
	host.voice.drop_stream(2)
	var actor=host.session.get_player(2)
	var origin:Vector3=actor.global_position
	actor.global_position=host.session.get_player(1).global_position+Vector3(44,0,0)
	host.route_voice(2,3,frame)
	assert(not host.voice.streams.has(2))
	actor.global_position=origin
	host.route_voice(2,4,PackedByteArray())
	assert(not host.voice.streams.has(2))
	host.stats[2].down=5.
	host.route_voice(2,5,frame)
	assert(not host.voice.streams.has(2))
	host.stats[2].down=0.
	client.ui.settings.show()
	ui.echo_option.button_pressed=true
	await create_timer(.1).timeout
	assert(host.voice.allowed.has(2))
	var clip:=PackedByteArray()
	clip.resize(4800)
	host.voice.accept(2,clip)
	assert(host.voice.clips.has(2))
	ui.echo_option.button_pressed=false
	await create_timer(.15).timeout
	assert(not host.voice.allowed.has(2) and not host.voice.clips.has(2))
	assert(not client.voice.testing and not client.voice.talking)
	print("PASS 42 m boundary, invalid frame, downed, room-only sample permission and revocation")
	peers.clear()
	quit()
