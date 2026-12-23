extends VBoxContainer

const GOLD:=Color("efbc78")
const MINT:=Color("85e4be")
const SOFT:=Color("b7ceca")
const RED:=Color("ff927d")
var game
var voice
var devices:=OptionButton.new()
var mode:=OptionButton.new()
var gain:=HSlider.new()
var test:Button
var meter:ProgressBar
var message:Label
var permission:Label
var details:Label
var badge:Panel
var activity:Label
var incoming:Label
var transmit:ProgressBar
var elapsed:=0.
var device_names:=PackedStringArray()

class MicIcon extends Control:
	func _draw():
		var col:=Color("8ae7c6")
		draw_line(Vector2(11,6),Vector2(11,13),col,7.,true)
		for y in [6,13]: draw_circle(Vector2(11,y),3.5,col,true,-1,true)
		draw_arc(Vector2(11,13),7.,0,PI,20,col,1.8,true)
		draw_line(Vector2(11,20),Vector2(11,24),col,1.7,true)
		draw_line(Vector2(6,24),Vector2(16,24),col,1.7,true)

func block(prefs,edge:Color)->VBoxContainer:
	var panel:=PanelContainer.new()
	var skin:StyleBoxFlat=prefs.ui.skin(Color("172e33"),Color("2b494d"),8)
	skin.set_content_margin_all(12)
	skin.content_margin_left=16
	skin.border_width_left=3
	skin.border_color=edge.darkened(.35)
	panel.add_theme_stylebox_override("panel",skin)
	add_child(panel)
	var list:=VBoxContainer.new()
	list.add_theme_constant_override("separation",6)
	panel.add_child(list)
	return list

func bar(parent:Control)->ProgressBar:
	var b:=ProgressBar.new()
	b.show_percentage=false
	b.max_value=1.
	b.step=.005
	b.size_flags_horizontal=SIZE_EXPAND_FILL
	b.size_flags_vertical=SIZE_SHRINK_CENTER
	b.custom_minimum_size.y=9
	b.add_theme_stylebox_override("background",game.ui.skin(Color("081c20"),Color.TRANSPARENT,4))
	b.add_theme_stylebox_override("fill",game.ui.skin(MINT,Color.TRANSPARENT,4))
	b.mouse_filter=MOUSE_FILTER_IGNORE
	parent.add_child(b)
	return b

func setup(prefs):
	game=prefs.ui.get_node("../NetworkManager")
	voice=game.voice
	var cfg:ConfigFile=prefs.ui.options
	voice.mode=clampi(int(cfg.get_value("voice","mode",0)),0,2)
	voice.select_input(str(cfg.get_value("voice","device","Default")))
	voice.change_gain(float(cfg.get_value("voice","gain",100))*.01)
	var talk:=block(prefs,MINT)
	var top:=prefs.row(talk) as HBoxContainer
	top.add_theme_constant_override("separation",9)
	var icon:=MicIcon.new()
	icon.custom_minimum_size=Vector2(23,27)
	top.add_child(icon)
	prefs.text(top,"Yakın sesli sohbet",17,MINT).size_flags_horizontal=SIZE_EXPAND_FILL
	prefs.text(top,"F6   •   6 – 42 m",14,SOFT)
	for item in ["Basılı tut","Aç / kapat","Kapalı"]: mode.add_item(item)
	mode.select(voice.mode)
	mode.custom_minimum_size.x=151
	top.add_child(mode)
	mode.item_selected.connect(func(i): voice.mode=i)
	var input:=prefs.row(talk) as HBoxContainer
	prefs.text(input,"Giriş cihazı",15).custom_minimum_size.x=112
	devices.fit_to_longest_item=false
	devices.clip_text=true
	devices.size_flags_horizontal=SIZE_EXPAND_FILL
	input.add_child(devices)
	devices.item_selected.connect(choose)
	prefs.button(input,"Yenile",refresh_devices)
	prefs.line_slider(talk,"Mikrofon kazancı",gain,voice.gain*100.,10,200)
	gain.value_changed.connect(func(v): voice.change_gain(v*.01))
	var check:=prefs.row(talk) as HBoxContainer
	test=prefs.button(check,"Mikrofonu dene",voice.toggle_test)
	test.custom_minimum_size.x=175
	meter=bar(check)
	message=prefs.text(talk,"",13,SOFT)
	message.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var echo:=block(prefs,GOLD)
	var title:=prefs.row(echo) as HBoxContainer
	prefs.text(title,"Taklitçi  /  Ses izni",17,GOLD).size_flags_horizontal=SIZE_EXPAND_FILL
	permission=prefs.text(title,"",13,SOFT)
	var consent:CheckBox=prefs.ui.echo_option
	consent.text="Bu odada sesimin taklit edilmesine izin ver"
	consent.add_theme_font_size_override("font_size",15)
	consent.toggled.connect(func(on):
		voice.consent(on)
		update_consent())
	echo.add_child(consent)
	details=prefs.text(echo,"",13,SOFT)
	details.name="EchoHelp"
	details.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var local:Label=prefs.text(echo,"Yerel ses klonlama için F1 ile konuşma ekranını aç ve orada ayrıca izin ver.",13,GOLD)
	local.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	setup_badge(prefs.ui)
	visibility_changed.connect(on_visibility)
	refresh_devices()
	update_consent()
	update_test()

func setup_badge(ui):
	badge=ui.plate("VoiceStatus",-202,164,182,37,Control.PRESET_TOP_RIGHT)
	activity=ui.caption(badge,"",13,5,1,172,27,HORIZONTAL_ALIGNMENT_CENTER,MINT)
	activity.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	transmit=bar(badge)
	transmit.position=Vector2(10,27)
	transmit.custom_minimum_size.y=5
	transmit.size=Vector2(162,5)
	incoming=ui.caption(badge,"",12,4,36,174,21,HORIZONTAL_ALIGNMENT_CENTER,GOLD)
	incoming.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	badge.hide()

func refresh_devices():
	device_names=voice.devices()
	devices.clear()
	for d in device_names: devices.add_item("Sistem varsayılanı" if d=="Default" else d)
	if not device_names.has(voice.device):
		devices.add_item("Bağlı değil · "+voice.device)
		devices.set_item_disabled(device_names.size(),true)
		devices.select(device_names.size())
	else:
		devices.select(device_names.find(voice.device))
	devices.tooltip_text=devices.get_item_text(devices.selected)

func choose(index:int):
	if index<0 or index>=device_names.size(): return
	voice.select_input(device_names[index])
	devices.tooltip_text=devices.get_item_text(index)
	update_test()

func update_consent():
	var opt:CheckBox=game.ui.echo_option
	opt.disabled=not game.running
	opt.set_pressed_no_signal(game.running and voice.enabled)
	permission.text="ODAYA GİRİNCE" if not game.running else ("İZİN AÇIK" if voice.enabled else "İZİN KAPALI")
	permission.modulate=MINT if voice.enabled else Color.WHITE
	details.text="F9’u basılı tutarak en fazla 2 sn örnek ver. Son örnek oda sunucusunun belleğinde tutulur. İzni kaldırınca silinir." if game.running else "Kamp kurduğunda veya bir odaya katıldığında F9 ile ses örneği vermeyi seçebilirsin."

func on_visibility():
	if not is_visible_in_tree():
		if voice.testing: voice.cancel()
		return
	refresh_devices()
	update_consent()
	update_test()

func update_test():
	test.text="Testi durdur" if voice.testing else "Mikrofonu dene"
	meter.value=voice.level if voice.testing else 0.
	meter.modulate=GOLD if meter.value>.96 else Color.WHITE
	message.add_theme_color_override("font_color",SOFT)
	if not device_names.has(voice.device):
		message.text="Seçili cihaz yok. Başka bir mikrofon seç."
		message.add_theme_color_override("font_color",RED)
	elif not voice.diagnostic.is_empty():
		message.text=voice.diagnostic
		message.add_theme_color_override("font_color",RED)
	elif voice.testing:
		var now:=Time.get_ticks_msec()
		message.text="Konuşmayı dene. Test sesi diğer oyunculara gönderilmez."
		if now-voice.last_signal<1200:
			message.text="Ses algılandı. Test yalnızca sende çalışıyor."
			message.add_theme_color_override("font_color",MINT)
		elif now-voice.started>2300:
			message.text="Ses gelmiyor. Giriş cihazını ve sistem mikrofon iznini kontrol et."
			message.add_theme_color_override("font_color",GOLD)
	else:
		message.text="Fısıltı 6 m   •   Konuşma 21 m   •   Bağırma 42 m   /   Duvarlar sesi azaltır."

func update_badge():
	badge.visible=game.running and game.ui.hud.visible and not game.ui.settings.visible and not game.dialog.opened and not game.ui.build_menu.visible
	if not badge.visible: return
	badge.position.y=164 if game.ui.mimic_button.visible else 129
	var now:=Time.get_ticks_msec()
	var speakers:=PackedStringArray()
	for id in voice.streams:
		if now-voice.streams[id].time<280: speakers.append(game.Tools.teammate_name(id))
	incoming.visible=not speakers.is_empty()
	if incoming.visible: incoming.text="Konuşan   "+" · ".join(speakers)
	badge.size.y=59 if incoming.visible else 37
	transmit.visible=voice.talking or voice.recording
	activity.position.y=1 if transmit.visible else 5
	activity.modulate=Color.WHITE
	if voice.recording:
		activity.text="F9  •  Ses bekleniyor" if voice.sample_frames.is_empty() else "F9  •  Taklit örneği"
		transmit.value=voice.sample_frames.size()/(AudioServer.get_mix_rate()*2.)
	elif voice.talking:
		transmit.value=voice.level
		activity.text="●  Mikrofon açık"
		if now-voice.last_signal<440 and voice.band>0:
			activity.text="●  %s   ·   %d m"%[game.quiet.LABELS[voice.band],game.quiet.RANGE[voice.band]]
			activity.modulate=[SOFT,MINT,GOLD,RED][voice.band]
		if now-voice.started>2200 and now-voice.last_signal>2000:
			activity.text="Ses yok  •  F2 Mikrofon"
			activity.modulate=GOLD
	else:
		activity.modulate=SOFT
		activity.text=["F6   Bas konuş","F6   Mikrofonu aç","Mikrofon kapalı  •  F2"][voice.mode]

func _process(dt:float):
	elapsed-=dt
	if elapsed>0.: return
	elapsed=.05
	if is_visible_in_tree(): update_test()
	update_badge()

func save(cfg:ConfigFile):
	if voice.testing: voice.cancel()
	cfg.set_value("voice","mode",voice.mode)
	cfg.set_value("voice","gain",gain.value)
	cfg.set_value("voice","device",voice.device)
