extends RefCounted

const ACCENT:=Color("efbc78")
const PALE:=Color("a9c7c0")
const MINT:=Color("87e7c2")
const TABS:=["Ses","Tuş atamaları","Fare","Grafik","Oyun","Mikrofon"]
const MIC:=5
var microphone:=preload("res://ui/microphone.gd").new()
var ui
var mix
var binds:=preload("res://ui/bindings.gd").new()
var pages:=[]
var tabs:=[]
var sliders:={}
var sensitivity_y:=HSlider.new()
var invert_x:=CheckBox.new()
var invert_y:=CheckBox.new()
var muted:=CheckBox.new()
var key_buttons:={}
var groups:={}
var search:=LineEdit.new()
var status:Label
var reset_button:Button
var scroll:=ScrollContainer.new()
var page:=0
var waiting:=""
var conflict:=0
var no_results:Label

func text(parent:Node,s:String,pt:=15,color:=Color("eaf5f1"))->Label:
	var l:=Label.new()
	l.text=s
	l.add_theme_font_size_override("font_size",pt)
	l.add_theme_color_override("font_color",color)
	parent.add_child(l)
	return l

func row(parent:Control)->HBoxContainer:
	var line:=HBoxContainer.new()
	line.add_theme_constant_override("separation",14)
	parent.add_child(line)
	return line

func button(parent:Control,s:String,fn:Callable,main:=false)->Button:
	var b:=Button.new()
	b.text=s
	b.custom_minimum_size.y=36
	b.add_theme_font_size_override("font_size",15)
	for state in ["normal","hover","pressed"]:
		var active:bool=state=="pressed" or main
		var style:StyleBoxFlat=ui.skin(Color("eeb975") if active else Color("315054" if state=="hover" else "1d3338"),Color("f6cd93" if active else "365054"),5)
		style.content_margin_left=12
		style.content_margin_right=12
		b.add_theme_stylebox_override(state,style)
		b.add_theme_color_override("font_"+("" if state=="normal" else state+"_")+"color",Color("122329") if active else Color("e8f5f2"))
	b.add_theme_color_override("font_focus_color",Color("142427") if main else Color.WHITE)
	b.add_theme_color_override("font_hover_pressed_color",Color("122329"))
	b.pressed.connect(fn)
	parent.add_child(b)
	return b

func line_slider(parent:Control,s:String,slider:HSlider,v:float,lo:=0,hi:=100):
	var r:=row(parent)
	r.custom_minimum_size.y=36
	var title:=text(r,s)
	title.custom_minimum_size.x=175
	slider.min_value=lo
	slider.max_value=hi
	slider.step=1
	slider.value=v
	slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	slider.custom_minimum_size.x=125
	slider.scrollable=false
	for state in ["slider","grabber_area","grabber_area_highlight"]:
		var bar:=StyleBoxFlat.new()
		bar.bg_color=Color("2c474a") if state=="slider" else (MINT if state=="grabber_area" else ACCENT)
		bar.set_corner_radius_all(3)
		bar.content_margin_top=3
		bar.content_margin_bottom=3
		slider.add_theme_stylebox_override(state,bar)
	r.add_child(slider)
	var value:=text(r,"%d%%"%slider.value,15,MINT)
	value.custom_minimum_size.x=55
	value.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	slider.value_changed.connect(func(x):value.text="%d%%"%x)

func setup(owner):
	ui=owner
	mix=ui.get_node("../AudioManager").mix
	binds.read(ui.options)
	var center:=CenterContainer.new()
	ui.settings.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var card:=PanelContainer.new()
	ui.panel(card,Color("102328fc"),21)
	center.add_child(card)
	var body:=VBoxContainer.new()
	body.add_theme_constant_override("separation",12)
	card.add_child(body)
	var header:=row(body)
	text(header,"AYARLAR",24,ACCENT).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	text(header,"KOZ  /  06       •       F2   Kapat",13,PALE)
	var nav:=row(body)
	nav.add_theme_constant_override("separation",6)
	body.add_child(scroll)
	scroll.follow_focus=true
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO
	for i in TABS.size():
		var t:=button(nav,TABS[i],select.bind(i))
		t.toggle_mode=true
		t.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		tabs.append(t)
		var list:=microphone if i==MIC else VBoxContainer.new()
		list.add_theme_constant_override("separation",8)
		list.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		scroll.add_child(list)
		pages.append(list)
	nav.move_child(tabs[MIC],1)
	microphone.setup(self)
	sound_page(pages[0])
	key_page(pages[1])
	mouse_page(pages[2])
	ui._graphics(pages[3])
	var footer:=row(body)
	reset_button=button(footer,"Sıfırla",reset_page)
	status=text(footer,"",13,PALE)
	status.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size.y=40
	status.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	button(footer,"Kaydet ve kapat",ui.toggle_settings,true)
	var fit:=func():
		scroll.custom_minimum_size=(ui.settings.size-Vector2(92,224)).clamp(Vector2(280,145),Vector2(706,386))
	ui.settings.resized.connect(fit)
	fit.call()
	select(0)

func sound_page(list:Control):
	text(list,"SES DÜZEYLERİ",13,ACCENT)
	for name in mix.CHANNELS:
		var master:bool=name=="Master"
		var slider:HSlider=ui.volume if master else HSlider.new()
		sliders[name]=slider
		var initial=ui.options.get_value("game","volume",100) if master else ui.options.get_value("audio",name,mix.DEFAULTS[name])
		line_slider(list,mix.CHANNELS[name],slider,initial)
		mix.level(name,slider.value)
		slider.value_changed.connect(mix_change.bind(name))
	var tools:=row(list)
	muted.text="Tümünü sustur"
	muted.button_pressed=ui.options.get_value("audio","muted",false)
	ui.get_node("../AudioManager").muted=muted.button_pressed
	muted.toggled.connect(func(on): ui.get_node("../AudioManager").muted=on)
	tools.add_child(muted)
	button(tools,"Efekti dene",mix.preview.bind("Effects"))
	button(tools,"Ortamı dene",mix.preview.bind("Nature"))
	button(tools,"Mikrofon ve izin",select.bind(MIC))

func mix_change(v:float,bus:String):
	mix.level(bus,v)

func mouse_page(list:Control):
	text(list,"KAMERA",13,ACCENT)
	line_slider(list,"Fare hassasiyeti",ui.sensitivity,ui.options.get_value("game","mouse",100),10,300)
	line_slider(list,"Dikey çarpan",sensitivity_y,ui.options.get_value("mouse","vertical",100),10,200)
	invert_x.text="Yatay ekseni ters çevir"
	invert_y.text="Dikey ekseni ters çevir"
	for box in [invert_x,invert_y]:
		box.button_pressed=ui.options.get_value("mouse","invert_x" if box==invert_x else "invert_y",false)
		list.add_child(box)
	text(list,"Fare düğmelerini değiştirmek için bir eylem seçip yeni düğmeye bas.",14,PALE)
	button(list,"Tuş atamalarını aç",select.bind(1))

func key_page(list:Control):
	search.placeholder_text="Eylem ara…"
	search.clear_button_enabled=true
	search.custom_minimum_size.y=36
	list.add_child(search)
	search.text_changed.connect(filter)
	for a in binds.ACTIONS:
		if binds.SECTIONS.has(a): groups[a]=text(list,binds.SECTIONS[a],13,ACCENT)
		var line:=row(list)
		text(line,binds.ACTIONS[a][1]).size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var b:=button(line,binds.key(a),listen.bind(a))
		b.custom_minimum_size.x=156
		key_buttons[a]=b
	no_results=text(list,"Eşleşen eylem bulunamadı.",15,PALE)
	no_results.hide()
	text(list,"Sabit kısayollar   •   Esc, F1–F12, I ve Z   •   Tekerlek inşa parçasını değiştirir.",13,PALE)

func filter(s:String):
	var group:Label
	var found:=false
	for a in key_buttons:
		if groups.has(a):
			group=groups[a]
			group.hide()
		var matches:bool=binds.ACTIONS[a][1].replace("İ","i").to_lower().contains(s.strip_edges().replace("İ","i").to_lower())
		key_buttons[a].get_parent().visible=matches
		if matches:
			group.show()
			found=true
	no_results.visible=not found
	scroll.scroll_vertical=0

func listen(a:String):
	waiting=a
	conflict=0
	key_buttons[a].text="Tuşa bas…"
	status.text="Yeni tuşa veya fare düğmesine bas. Esc ile vazgeç."

func refresh():
	for a in key_buttons: key_buttons[a].text=binds.key(a)
	ui.refresh_shortcuts()

func capture(e:InputEvent)->bool:
	if waiting=="": return false
	if not (e is InputEventKey or e is InputEventMouseButton) or not e.is_pressed() or e.is_echo(): return true
	var k:=binds.from_event(e)
	if k==KEY_ESCAPE:
		status.text="Atama iptal edildi."
	elif not binds.valid(k):
		status.text="Bu tuş ayrılmış. Başka tuş seç veya Esc ile vazgeç."
		return true
	else:
		var other=binds.keys.find_key(k)
		if other!=null and other!=waiting and conflict!=k:
			conflict=k
			status.text="%s → %s. Takas için aynı tuşa tekrar bas."%[binds.title(k),binds.ACTIONS[other][1]]
			key_buttons[waiting].text="Takas?   "+binds.title(k)
			return true
		binds.assign(waiting,k)
		status.text="%s   •   %s"%[binds.ACTIONS[waiting][1],binds.title(k)]
		mix.tick()
	waiting=""
	refresh()
	return true

func select(i:int):
	page=i
	for j in pages.size():
		pages[j].visible=i==j
		tabs[j].set_pressed_no_signal(i==j)
	scroll.scroll_vertical=0
	reset_button.visible=i<4
	status.text=["Ses düzeyleri anında değişir.","Bir eylemin yanındaki tuşa tıkla.","Dikey çarpan, genel hassasiyete uygulanır.","Değişiklikler menüyü kapatınca uygulanır.","Kamp ve oyun kısayolları.","Yakın sohbet için taklit izni gerekmez."][i]
	mix.previewing=ui.settings.visible and i==0
	if ui.settings.visible: tabs[i].grab_focus()
	if i!=0: mix.demo.stop()

func reset_page():
	match page:
		0:
			for a in sliders: sliders[a].value=mix.DEFAULTS[a]
			muted.button_pressed=false
		1:
			binds.reset()
			refresh()
			search.clear()
			filter("")
		2:
			ui.sensitivity.value=100
			sensitivity_y.value=100
			invert_x.button_pressed=false
			invert_y.button_pressed=false
		3:
			ui.preset.select(2)
			ui._select_profile(2)
			ui.adaptive.button_pressed=true
			ui.calm.button_pressed=false
			ui.dim.button_pressed=false
	status.text="Bu sekme varsayılana döndü."

func save():
	microphone.save(ui.options)
	mix.previewing=false
	mix.demo.stop()
	for a in sliders:
		if a!="Master": ui.options.set_value("audio",a,sliders[a].value)
	ui.options.set_value("audio","muted",muted.button_pressed)
	ui.options.set_value("mouse","vertical",sensitivity_y.value)
	ui.options.set_value("mouse","invert_x",invert_x.button_pressed)
	ui.options.set_value("mouse","invert_y",invert_y.button_pressed)
	binds.write(ui.options)
