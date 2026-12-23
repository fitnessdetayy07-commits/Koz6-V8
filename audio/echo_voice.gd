extends Node
# One mono 12 kHz clip per consenting peer, RAM only.
const RATE:=12000
const MAX_BYTES:=RATE*4
var clips:={}
var allowed:={}
var sent:={}
var enabled:=false
var observed_since := {}
var talking := false
var sequence := 0
var streams := {}
var cues := {}
var capture:AudioEffectCapture
var mic:AudioStreamPlayer
var recording:=false
var private_kind:=""
var started:=0
var bus:=""
@onready var game=get_parent()

enum ChatMode { HOLD, TOGGLE, OFF }
var mode:int=ChatMode.HOLD
var device:="Default"
var gain:=1.
var testing:=false
var level:=0.
var band:=0
var last_signal:=-10000
var sample_frames:=PackedVector2Array()
var diagnostic:=""
var next_probe:=0
var restart_at:=0
var pending_start:=false
const TEST_TIME:=15000

func devices()->PackedStringArray:
	var result:=AudioServer.get_input_device_list()
	if not result.has("Default"): result.insert(0,"Default")
	return result

func select_input(name_in:String):
	if device!=name_in:
		cancel()
		device=name_in
		diagnostic=""

func start_input()->bool:
	diagnostic=""
	if AudioServer.get_driver_name()=="Dummy" or not ProjectSettings.get_setting("audio/driver/enable_input",false):
		diagnostic="Mikrofon kullanılamıyor. Ses sürücüsünü kontrol et."
		return false
	if not devices().has(device):
		diagnostic="Seçili cihaz yok. Başka bir mikrofon seç."
		return false
	if AudioServer.input_device!=device: AudioServer.input_device=device
	if not mic:
		bus="EchoInput"+str(get_instance_id())
		AudioServer.add_bus()
		var idx:=AudioServer.bus_count-1
		AudioServer.set_bus_name(idx,bus)
		AudioServer.set_bus_mute(idx,true)
		capture=AudioEffectCapture.new()
		capture.buffer_length=8.5
		AudioServer.add_bus_effect(idx,capture)
		mic=AudioStreamPlayer.new()
		mic.stream=AudioStreamMicrophone.new()
		mic.bus=bus
		add_child(mic)
	mic.volume_linear=gain
	capture.clear_buffer()
	started=Time.get_ticks_msec()
	# Let the audio thread finish a previous stop before opening another capture.
	pending_start=started<restart_at
	if not pending_start: mic.play()
	next_probe=started+1000
	last_signal=-10000
	level=0.
	return true

func change_gain(value:float):
	gain=clampf(value,.1,2.)
	if mic: mic.volume_linear=gain

func toggle_test():
	if testing:
		cancel()
		return
	if recording or talking or not game.ui.settings.visible or not get_window().has_focus(): return
	testing=start_input()

func measure(frames:PackedVector2Array):
	var peak:=0.
	for frame in frames: peak=maxf(peak,absf((frame.x+frame.y)*.5))
	level=maxf(level,clampf((linear_to_db(maxf(.00001,peak))+54.)/54.,0.,1.))
	if peak>.002: last_signal=Time.get_ticks_msec()

func live_allowed()->bool:
	if not game.running or game.ui.settings.visible or game.ui.crafting.visible or game.ui.build_menu.visible or game.dialog.opened: return false
	var local=game.session.get_local_player()
	return is_instance_valid(local) and not local.is_downed and local.movement_enabled

func _notification(what:int):
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and (testing or talking or recording): cancel()


func consent(value:bool):
	if not game.running: return
	enabled=value
	game.session.get_local_player().consent_voice_clone=value
	if not value:
		if recording: cancel()
		stop_cue(multiplayer.get_unique_id())
	if multiplayer.is_server(): permit(1,value)
	else: opt_in.rpc_id(1,value)

func permit(id:int,value:bool):
	if not multiplayer.is_server() or not game.running or not game.stats.has(id): return
	if not value and not allowed.has(id): return
	game.session.get_player(id).consent_voice_clone=value
	if value:
		if not allowed.has(id): observed_since[id]=game.day+game.phase
		allowed[id]=true
	else:
		forget(id)
		for peer in game.stats:
			if peer!=1: stop_cue.rpc_id(peer,id)

func can_imitate(id:int) -> bool:
	if not multiplayer.is_server() or not allowed.has(id) or not clips.has(id) or not game.stats.has(id): return false
	var source=game.session.get_player(id)
	if not is_instance_valid(source) or not source.consent_voice_clone: return false
	return observed_since.has(id) and game.day+game.phase-observed_since[id]>=2+(id%2)

func clear_room():
	cancel()
	game.voice_limits.clear()
	enabled=false
	for id in streams.keys(): drop_stream(id)
	for id in cues.keys(): stop_cue(id)
	for id in allowed.keys(): forget(id)
	var local=game.session.get_local_player()
	if local: local.consent_voice_clone=false

func forget(id:int):
	var actor=game.session.get_player(id)
	if actor: actor.consent_voice_clone=false
	stop_cue(id)
	observed_since.erase(id)
	clips.erase(id)
	allowed.erase(id)
	sent.erase(id)

@rpc("any_peer","call_remote","reliable")
func opt_in(value:bool):
	if multiplayer.is_server(): permit(multiplayer.get_remote_sender_id(),value)

func begin_clip(live:=false,kind:=""):
	if kind!="":
		if live or kind not in ["ref","speech"] or not game.dialog.opened or not game.dialog.bridge.ready: return
		if kind=="ref" and not game.dialog.consent.button_pressed: return
	if recording or talking or testing or not game.running or not get_window().has_focus(): return
	if kind=="" and not live_allowed(): return
	if live and mode==ChatMode.OFF:
		game.feedback("Sesli sohbet kapalı · F2 → Mikrofon")
		return
	var local=game.session.get_local_player()
	if not local or local.is_downed or (kind=="" and not live and not (enabled and local.consent_voice_clone)): return
	if not start_input():
		game.feedback(diagnostic)
		return
	private_kind=kind
	started=Time.get_ticks_msec()
	talking=live
	recording=not live
	if recording and kind=="": game.feedback("F9 · Ses algılanınca en fazla 2 sn örnek alınır.")

func cancel():
	sample_frames.clear()
	testing=false
	level=0.
	band=0
	private_kind=""
	talking=false
	recording=false
	pending_start=false
	if mic:
		if mic.playing: restart_at=Time.get_ticks_msec()+180
		mic.stop()
		capture.clear_buffer()

func _exit_tree():
	cancel()
	if bus!="" and AudioServer.get_bus_index(bus)>0: AudioServer.remove_bus(AudioServer.get_bus_index(bus))
	clips.clear()

func _process(dt):
	for id in streams.keys():
		var actor=game.session.get_player(id)
		if not actor or game.sound.muted or Time.get_ticks_msec()-streams[id].time>320:
			drop_stream(id)
		else:
			spatialize(streams[id].player,actor.global_position+Vector3.UP*1.5)
			drain_chat(streams[id])
	if not recording and not talking and not testing: return
	var now:=Time.get_ticks_msec()
	level=move_toward(level,0.,dt*2.)
	if not get_window().has_focus():
		cancel()
		return
	if pending_start:
		if now<restart_at: return
		if (testing and not game.ui.settings.visible) or (not testing and private_kind=="" and not live_allowed()) or (private_kind!="" and not game.dialog.opened):
			cancel()
			return
		capture.clear_buffer()
		mic.play()
		started=now
		pending_start=false
	if now>=next_probe:
		next_probe=now+1000
		if not devices().has(device):
			diagnostic="Mikrofon bağlantısı kesildi."
			cancel()
			if game.running: game.feedback(diagnostic)
			return
	if testing:
		if not game.ui.settings.visible or not game.ui.prefs.microphone.is_visible_in_tree() or now-started>=TEST_TIME:
			cancel()
			return
		var n:=capture.get_frames_available()
		if n>0: measure(capture.get_buffer(n))
		return
	if not game.running or (private_kind=="" and not live_allowed()) or (private_kind!="" and (not game.dialog.opened or game.session.get_local_player().is_downed)):
		cancel()
	elif talking:
		if mode==ChatMode.OFF: cancel()
		else: pump_chat()
	elif private_kind!="":
		if now-started>=7000: finish()
	else:
		pump_sample()
		if sample_frames.size()>=roundi(AudioServer.get_mix_rate()*2.) or now-started>=5000 or (sample_frames.is_empty() and now-started>=3000):
			finish()

# A slow device can deliver silence while starting. Keep at most two seconds
# beginning with the first audible block. Releasing F9 always ends capture.
func pump_sample():
	var count:=capture.get_frames_available()
	if count<=0: return
	var frames:=capture.get_buffer(count)
	var first:=0
	if sample_frames.is_empty():
		while first<count and absf((frames[first].x+frames[first].y)*.5)<=.002: first+=1
		if first==count: return
		first=maxi(first-128,0)
	var room:=roundi(AudioServer.get_mix_rate()*2.)-sample_frames.size()
	if room>0: sample_frames.append_array(frames.slice(first,mini(count,first+room)))

func pump_chat():
	var rate := AudioServer.get_mix_rate()
	var block := roundi(rate*.04)
	if capture.get_frames_available()>block*5:
		capture.clear_buffer()
		return
	while capture.get_frames_available()>=block:
		var frames:=capture.get_buffer(block)
		measure(frames)
		var pcm := encode(frames,block*25.0)
		if pcm.size()!=game.VOICE_BYTES: continue
		band=game.quiet.classify(pcm)
		if band==0: continue
		if game.mimic_lab.voice_scene():
			game.mimic_lab.listen(band)
			continue
		sequence+=1
		if multiplayer.is_server(): game.route_voice(1,sequence,pcm)
		else: game.voice_frame.rpc_id(1,sequence,pcm)

func spatialize(player: AudioStreamPlayer3D, pos: Vector3):
	player.global_position=pos
	player.unit_size=10.0
	player.max_distance=42.0
	var listener=game.session.get_local_player()
	if listener: player.volume_db=-game.sound.wind_loss(listener.global_position-pos)

func drop_stream(id: int):
	if not streams.has(id): return
	streams[id].player.stop()
	streams[id].player.queue_free()
	streams.erase(id)

func stream_frame(id: int, seq: int, pcm: PackedByteArray):
	if game.sound.muted or pcm.size()!=game.VOICE_BYTES or not is_instance_valid(game.session.get_player(id)): return
	if not streams.has(id):
		var generator := AudioStreamGenerator.new()
		generator.mix_rate=RATE
		generator.buffer_length=.24
		var player := AudioStreamPlayer3D.new()
		player.bus="Voice"
		player.stream=generator
		add_child(player)
		spatialize(player,game.session.get_player(id).global_position+Vector3.UP*1.5)
		if AudioServer.get_driver_name()!="Dummy": player.play()
		streams[id]={"player":player,"seq":-1,"time":0,"pending":[],"primed":false}
	var channel: Dictionary=streams[id]
	if seq<=channel.seq: return
	channel.seq=seq
	channel.time=Time.get_ticks_msec()
	if channel.pending.size()>=4: channel.pending.pop_front()
	var samples := PackedVector2Array()
	samples.resize(game.VOICE_BYTES/2)
	for i in samples.size(): samples[i]=Vector2.ONE*(pcm.decode_s16(2*i)/32768.0)
	channel.pending.append(samples)

func drain_chat(channel: Dictionary):
	if channel.pending.is_empty() or not channel.player.has_stream_playback(): return
	var output := channel.player.get_stream_playback() as AudioStreamGeneratorPlayback
	if not output: return
	if not channel.primed:
		var lead := PackedVector2Array()
		lead.resize(RATE/25)
		output.push_buffer(lead)
		channel.primed=true
	while not channel.pending.is_empty() and output.can_push_buffer(RATE/25):
		output.push_buffer(channel.pending.pop_front())

func finish():
	if not recording: return
	if pending_start or (private_kind=="" and not live_allowed()):
		cancel()
		return
	if private_kind!="":
		var mode:=private_kind
		var count:=capture.get_frames_available()
		var frames_local:=capture.get_buffer(count) if count>0 else PackedVector2Array()
		cancel()
		if game.running and game.dialog.opened and get_window().has_focus():
			game.dialog.captured(mode,encode(frames_local,AudioServer.get_mix_rate(),RATE*14))
		return
	if not enabled or not game.running or not game.session.get_local_player().consent_voice_clone:
		cancel()
		return
	pump_sample()
	var data:=encode(sample_frames,AudioServer.get_mix_rate())
	cancel()
	if data.size()<2400:
		game.feedback("Ses algılanmadı. Mikrofon iznini kontrol et.")
		return
	if multiplayer.is_server(): accept(1,data)
	else: upload.rpc_id(1,data)

func encode(frames:PackedVector2Array,rate:float,cap:=MAX_BYTES)->PackedByteArray:
	var data:=PackedByteArray()
	var ratio:=rate/RATE
	var peak:=0.
	var count := mini(int(frames.size()/ratio),cap/2)
	data.resize(count*2)
	for i in count:
		var sample:=0.
		var a:=int(i*ratio)
		var b:=maxi(a+1,int((i+1)*ratio))
		for j in range(a,b): sample+=(frames[j].x+frames[j].y)*.5
		sample/=b-a
		peak=maxf(peak,absf(sample))
		data.encode_s16(i*2,int(clampf(sample,-1.,1.)*32767))
	return data if peak>.002 else PackedByteArray()

@rpc("any_peer","call_remote","reliable")
func upload(data:PackedByteArray):
	if multiplayer.is_server(): accept(multiplayer.get_remote_sender_id(),data)

func accept(id:int,data:PackedByteArray):
	if not game.running or not multiplayer.is_server() or not allowed.has(id) or not game.stats.has(id): return
	if not game.session.get_player(id).consent_voice_clone or game.stats[id].down>0: return
	if data.size()<2400 or data.size()>MAX_BYTES or data.size()%2: return
	if Time.get_ticks_msec()-sent.get(id,-2000)<1000: return
	sent[id]=Time.get_ticks_msec()
	clips[id]=data
	game.tell(id,"Taklit örneği bu oda için alındı. F2 ile silebilirsin.")

func broadcast(id:int,pos:Vector3,echo:bool):
	if not echo or not can_imitate(id): return
	for peer in game.stats:
		var listener=game.session.get_player(peer)
		if not is_instance_valid(listener): continue
		var distance:float=listener.global_position.distance_to(pos)
		if distance>42.: continue
		var data:PackedByteArray=clips[id]
		var ray:=PhysicsRayQueryParameters3D.create(listener.global_position+Vector3.UP*1.2,pos,1|8|16|256|512,[listener.get_rid(),game.echo.get_rid()])
		if not listener.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			if distance>42.*game.quiet.WALL: continue
			data=game.quiet.through_wall(data)
		if peer==1: playback(pos,data,id)
		else: playback.rpc_id(peer,pos,data,id)

@rpc("authority","call_remote","reliable")
func stop_cue(id:int):
	if not cues.has(id): return
	var player=cues[id]
	cues.erase(id)
	if is_instance_valid(player):
		player.stop()
		player.queue_free()

@rpc("authority","call_remote","reliable")
func playback(pos:Vector3,data:PackedByteArray,id:int=0):
	if not game.running or not game.session.get_player(id) or game.sound.muted: return
	if multiplayer.is_server() and not can_imitate(id): return
	if id==multiplayer.get_unique_id() and not enabled: return
	if data.size()<2400 or data.size()>MAX_BYTES or data.size()%2: return
	stop_cue(id)
	var wav:=AudioStreamWAV.new()
	wav.format=AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate=RATE
	wav.data=data
	var player:=AudioStreamPlayer3D.new()
	player.bus="Voice"
	player.stream=wav
	player.pitch_scale=.96
	player.panning_strength=1.5
	cues[id]=player
	player.finished.connect(func(): cues.erase(id))
	add_child(player)
	spatialize(player,pos)
	player.finished.connect(player.queue_free)
	player.play()

func _input(event):
	if game.dialog.opened or not game.running or not event is InputEventKey or event.echo: return
	var key:int=event.physical_keycode if event.physical_keycode else event.keycode
	if key==KEY_F6 and not event.pressed and talking and mode==ChatMode.HOLD:
		cancel()
		return
	if key==KEY_F9 and not event.pressed and recording:
		if get_window().has_focus() and not game.ui.settings.visible and not game.ui.crafting.visible: finish()
		else: cancel()
		return
	if not event.pressed or game.ui.settings.visible or game.ui.crafting.visible: return
	if key==KEY_F6:
		if talking and mode==ChatMode.TOGGLE: cancel()
		else: begin_clip(true)
		return
	if key==KEY_F9:
		if talking: game.feedback("Önce F6 ile sesli sohbeti kapat.")
		elif enabled: begin_clip()
		else: game.feedback("Taklit izni kapalı · F2 → Mikrofon")
	if key==KEY_F7 and multiplayer.is_server() and game.test_room:
		if game.echo.visible and game.echo.demo:
			game.echo.active(false)
			game.echo.demo=false
			game.feedback("Deneme bitti.")
		elif not game.echo.visible and game.stats[1].practice:
			game.echo.appear(true)
			game.feedback("Taklitçi denemesi · F7 ile bitir." if game.echo.visible else "Açık bir alanda tekrar dene.")
		else: game.feedback("Deneme için test koruması açık olmalı ve Taklitçi uzakta olmalı.")
