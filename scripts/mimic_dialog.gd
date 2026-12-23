extends Node
const Bridge=preload("res://scripts/mimic_bridge.gd")
var bridge:=Bridge.new()
var opened:=false
var panel:Control
var prompt:LineEdit
var response:Label
var heard:Label
var indicator:Label
var sample:Button
var ask:Button
var consent:CheckBox
var actor
var busy:=false
var ref:=PackedByteArray()
var player:AudioStreamPlayer3D
var fifo:Array[PackedVector2Array]=[]
var queued:=0
var last_topic:=""
var turn:=0
var in_lab:=false
var previous:=""
@onready var g=get_parent()

func _ready():
	name="MimicDialog"
	bridge.received.connect(receive)
	set_process(false)

func _exit_tree():
	bridge.stop()
	ref.clear()

func _input(event):
	if not g.running or not event is InputEventKey or not event.pressed or event.echo: return
	var code:int=event.physical_keycode if event.physical_keycode else event.keycode
	if opened:
		if code in [KEY_F1,KEY_ESCAPE]:
			close()
			get_viewport().set_input_as_handled()
		return
	if code!=KEY_F1 or not g.session.get_local_player().movement_enabled: return
	if g.ui.settings.visible or g.ui.crafting.visible or g.ui.hud.get_node("TrailMap").visible: return
	open()
	get_viewport().set_input_as_handled()

func reachable()->bool:
	if not g.running or not is_instance_valid(actor) or not actor.visible or actor.is_queued_for_deletion(): return false
	if in_lab and (not g.mimic_lab.running or g.mimic_lab.actor!=actor): return false
	var p=g.session.get_local_player()
	return is_instance_valid(p) and not p.is_downed and actor.position.distance_to(p.position)<=23.

func open():
	if opened or not g.running: return
	in_lab=g.mimic_lab.running
	actor=g.mimic_lab.actor if in_lab else g.echo
	if not reachable():
		if bridge.pid>0:
			close()
			g.feedback("Yerel motor kapatıldı.")
		elif bridge.start():
			set_process(true)
			g.feedback("Karşılaşma öncesi modeller yükleniyor. F1 ile durdur.")
		else: g.feedback("Yakında Taklitçi yok. Test kampında F10 ile bir kopya çağır.")
		return
	g.voice.cancel()
	g.session.get_local_player().set_movement_enabled(false)
	opened=true
	build()
	set_process(true)
	if bridge.ready: show_ready()
	elif bridge.pid>0 or bridge.start(): indicator.text="Yerel modeller yükleniyor. Yazılı kısa yanıtlar hazır."
	else: indicator.text="Kısa yanıt modu   •   Ses ve dil modeli için Koz6AI / Kur.cmd"
	prompt.grab_focus()

func close():
	bridge.stop()
	set_process(false)
	if not opened: return
	opened=false
	stop_sound()
	g.voice.cancel()
	ref.clear()
	busy=false
	last_topic=""
	previous=""
	turn=0
	if is_instance_valid(panel):
		panel.hide()
		panel.queue_free()
	panel=null
	actor=null
	if g.running and is_instance_valid(g.session.get_local_player()):
		g.session.get_local_player().set_movement_enabled(true)

func build():
	var ui=g.ui
	panel=Control.new()
	ui.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.mouse_filter=Control.MOUSE_FILTER_STOP
	var card:=Panel.new()
	ui.place(card,panel,17,-296,493,278,Control.PRESET_BOTTOM_LEFT)
	card.add_theme_stylebox_override("panel",ui.skin(Color("0a191efb"),Color("547a72")))
	ui.caption(card,"TAKLİTÇİ    /    ÖZEL KONUŞMA",14,15,9,315,23,0,ui.MINT)
	ui.button(card,"F1  Kapat",377,7,101,28).pressed.connect(close)
	heard=ui.caption(card,"",12,15,36,461,20)
	heard.clip_text=true
	response=ui.caption(card,"Seni duydum. Neden bu kadar yakına geldin?",14,15,56,464,54,0,ui.GOLD)
	response.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	prompt=LineEdit.new()
	prompt.max_length=180
	prompt.placeholder_text="Bir şey sor…"
	ui.place(prompt,card,15,117,363,34)
	prompt.mouse_filter=Control.MOUSE_FILTER_STOP
	prompt.add_theme_font_size_override("font_size",14)
	prompt.text_submitted.connect(submit)
	ui.button(card,"Gönder",386,117,91,34).pressed.connect(func(): submit(prompt.text))
	ask=ui.button(card,"Basılı tut · Konuş",15,161,187,33)
	ask.disabled=true
	ask.button_down.connect(begin_capture.bind("speech"))
	ask.button_up.connect(end_capture.bind("speech"))
	sample=ui.button(card,"Basılı tut · Sesimi örnekle (4–7 sn)",210,161,267,33)
	sample.disabled=true
	sample.button_down.connect(begin_capture.bind("ref"))
	sample.button_up.connect(end_capture.bind("ref"))
	consent=CheckBox.new()
	consent.text="Kendi sesimi bu konuşmada yerel olarak klonlamaya izin ver"
	consent.add_theme_font_size_override("font_size",12)
	consent.disabled=true
	ui.place(consent,card,11,199,470,30)
	consent.mouse_filter=Control.MOUSE_FILTER_STOP
	consent.toggled.connect(permission)
	indicator=ui.caption(card,"",12,15,229,463,41,0,ui.MINT)
	indicator.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART

func permission(on:bool):
	if not opened: return
	sample.disabled=not (on and bridge.voice)
	if on:
		indicator.text="Yalnızca kendi sesini kullan. Örnek panel kapanınca silinir."
		return
	g.voice.cancel()
	stop_sound()
	ref.clear()
	bridge.stop()
	busy=false
	ask.disabled=true
	consent.disabled=true
	indicator.text="Örnek silindi. Metin modeli yeniden yükleniyor." if bridge.start() else "Örnek silindi."

func begin_capture(kind:String):
	if not opened or busy or not bridge.ready or not reachable(): return
	if kind=="ref" and (not consent.button_pressed or not bridge.voice): return
	stop_sound()
	g.voice.begin_clip(false,kind)
	indicator.text="Dinliyorum… Bıraktığında gönderilir." if g.voice.recording else "Mikrofon kullanılamıyor."

func end_capture(kind:String):
	if opened and g.voice.private_kind==kind: g.voice.finish()

func captured(kind:String,pcm:PackedByteArray):
	if not opened or not reachable() or not bridge.ready: return
	if kind=="ref" and consent.button_pressed and bridge.voice:
		if pcm.size()<76800:
			indicator.text="En az 4 saniye net konuş. Sessiz kayıtlar kabul edilmez."
			return
		ref=pcm.duplicate()
		indicator.text="Örnek RAM’de. Yeni yanıtları kendi sesinle duyacaksın."
	elif kind=="speech":
		if pcm.size()<6000: indicator.text="Ses anlaşılmadı."
		else: submit("",pcm)

func environment_hint()->String:
	var d:Dictionary=g.stats.get(multiplayer.get_unique_id(),{})
	var place:String=d.get("zone_id","")
	if place!="": place=g.forest.valley.title(place)
	else: place="orman"
	var day:int=actor.mind.DAYS[g.mimic_lab.era] if in_lab else g.day
	var style:int=actor.mind.style if in_lab or multiplayer.is_server() else posmod(g.session.world_seed+actor.mask_id*31,8)
	var memory:Dictionary=g.echo.mind.profiles.get(multiplayer.get_unique_id(),{})
	var habit:="ateşe sığınıyor" if memory.get("fire",0.)>.4 else ("sık yalnız geziyor" if memory.get("alone",0.)>.45 else "iz bırakıyor")
	return "%d. gün, %s, %s, %s. Oyuncu %s. Taklitçi %s."%[day,place,"gece" if g.phase>=g.Visuals.DUSK else "gündüz",actor.mind.TYPES[style],habit,["saklanıyor","gözetliyor","yem bırakıyor","avlanıyor","kaçıyor"][actor.state]]

func short_answer(text:String)->String:
	var q:=text.replace("İ","i").replace("I","ı").to_lower()
	var topic:="other"
	var answers:=[]
	if q.contains("kims") or q.contains("adın") or q.contains("taklit"):
		topic="identity"
		answers=["Senin dün burada bıraktığın kişiyim.","Benim adımı sen de biliyorsun. Aynı adı taşıyoruz."]
	elif q.contains("nerede") or q.contains("nerdes") or q.contains("nereye"):
		topic="place"
		answers=["Sana en yakın ayak izinin sonundayım.","İki adım geri git. Beni daha iyi duyacaksın."]
	elif q.contains("ateş") or q.contains("meşale") or q.contains("ışık"):
		topic="fire"
		answers=["Meşaleyi biraz indir. Gözlerim acıyor.","Ateşin yanına gelmemi isteme."]
	elif q.contains("yardım") or q.contains("yaralı"):
		topic="aid"
		answers=["Kolumu tut, ama önce elindeki baltayı indir.","Kampa yalnız dönme. Birini daha gördüm."]
	elif q.contains("kamp") or q.contains("evin") or q.contains("üss"):
		topic="camp"
		answers=["Senin kampının kapısı da böyle mi gıcırdıyor?","Pencerenin önündeki izleri gördün mü?"]
	elif q.contains("neden") or q.contains("niye") or q.contains("nasıl"):
		return {"fire":"Çünkü ışıkta gölgem bana uymuyor.","identity":"Her gece biraz daha senin gibi yürüdüm.","place":"Ayak seslerini saydım.","aid":"Çünkü ikimizi birden taşıyamazsın.","camp":"Pencerenden bakarak öğrendim."}.get(last_topic,"Çünkü dün gece beni fark etmedin.")
	elif q.contains("merhaba") or q.contains("selam"):
		answers=["Selam. Biraz önce de aynı şeyi söyledin.","Sonunda sesimi duydun."]
	else:
		answers=["Bunu diğerine de sordun mu?","Sesini biraz alçalt. Ağaçların arasında biri var.","Bana adımı sor. Belki hatırlarım."]
	var index:=turn%answers.size()
	if previous==answers[index]: index=(index+1)%answers.size()
	last_topic=topic
	return answers[index]

func submit(text:String,speech:=PackedByteArray()):
	if not opened or not reachable() or busy or g.voice.recording: return
	text=text.strip_edges().left(180)
	if text.is_empty() and speech.is_empty(): return
	stop_sound()
	prompt.clear()
	heard.text="Sen   /   "+text
	if not bridge.ready:
		previous=short_answer(text)
		response.text=previous
		turn+=1
		return
	var req:={"question":text,"context":environment_hint()}
	if not speech.is_empty(): req.speech=Marshalls.raw_to_base64(speech)
	if consent.button_pressed and bridge.voice and not ref.is_empty(): req.ref=Marshalls.raw_to_base64(ref)
	busy=bridge.send(req)
	if busy:
		response.text="…"
		indicator.text="Yanıt hazırlanıyor…"

func show_ready():
	ask.disabled=false
	consent.disabled=not bridge.voice
	indicator.text="Yerel model hazır   •   "+("GPU" if bridge.gpu else "CPU")+("   •   Klonlama isteğe bağlı" if bridge.voice else "   •   Yazılı yanıt")

func receive(msg:Dictionary):
	if not opened:
		if msg.event=="ready": g.feedback("Yerel model hazır. Taklitçiye yaklaşınca F1 ile konuş.")
		if msg.event=="failed":
			g.feedback("Konuşma modeli yüklenemedi.")
			set_process(false)
		return
	if not reachable(): return
	match msg.event:
		"ready": show_ready()
		"heard": heard.text="Sen   /   "+str(msg.get("text","")).left(180)
		"answer":
			response.text=str(msg.get("text","")).left(140)
			turn+=1
			if not ref.is_empty(): indicator.text="Ses hazırlanıyor…"
		"pcm":
			if consent.button_pressed and not ref.is_empty() and not g.sound.muted:
				stream(Marshalls.base64_to_raw(msg.get("data","")))
		"end":
			busy=false
			show_ready()
		"error","failed":
			busy=false
			if response.text=="…": response.text="Tekrar sor."
			indicator.text=msg.get("text","Yerel motor açılamadı. Kısa yanıt modu etkin.")
			if msg.event=="failed":
				ref.clear()
				stop_sound()
				consent.set_pressed_no_signal(false)
				consent.disabled=true
				ask.disabled=true
				sample.disabled=true

func stream(pcm:PackedByteArray):
	if pcm.size()<2 or pcm.size()%2 or pcm.size()>196608 or queued>300000: return
	if not is_instance_valid(player):
		var gen:=AudioStreamGenerator.new()
		gen.mix_rate=24000
		gen.buffer_length=1.
		player=AudioStreamPlayer3D.new()
		player.bus="Voice"
		player.stream=gen
		add_child(player)
		g.voice.spatialize(player,actor.global_position+Vector3.UP*1.45)
		player.play()
	for start in range(0,pcm.size(),2048):
		var packet:=PackedVector2Array()
		for i in range(start,mini(start+2048,pcm.size()),2):
			packet.append(Vector2.ONE*(pcm.decode_s16(i)/32768.))
		fifo.append(packet)
		queued+=packet.size()

func stop_sound():
	if is_instance_valid(player):
		player.stop()
		player.queue_free()
	player=null
	fifo.clear()
	queued=0

func _process(_dt):
	if not opened:
		if g.running: bridge.poll()
		else: close()
		return
	if not reachable() or g.ui.settings.visible or g.ui.crafting.visible:
		close()
		return
	bridge.poll()
	if not is_instance_valid(player): return
	if g.sound.muted:
		stop_sound()
		return
	g.voice.spatialize(player,actor.global_position+Vector3.UP*1.45)
	if not player.has_stream_playback() or (busy and not bridge.gpu): return
	var output:=player.get_stream_playback() as AudioStreamGeneratorPlayback
	while output and not fifo.is_empty() and output.can_push_buffer(fifo[0].size()):
		var packet:=fifo.pop_front() as PackedVector2Array
		output.push_buffer(packet)
		queued-=packet.size()
