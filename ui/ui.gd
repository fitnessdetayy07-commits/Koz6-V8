extends CanvasLayer
var crafting=preload("res://ui/crafting_menu.tscn").instantiate()
var menu := PanelContainer.new()
var hud := Control.new()
var fps_label: Label
var fps_wait := 0.0
var ip := LineEdit.new()
var host := Button.new()
var join := Button.new()
var cancel := Button.new()
var status: Label
var bars := {}
var levels := {}
const Growth=preload("res://scripts/growth.gd")
var camp_label:Label
var career_label:Label
var career_bar:ProgressBar
var seen_rank:=0
var previous_hp := 100.0
var flash := 0.0
var shade := ColorRect.new()

var bearing: Label

const Session=preload("res://scripts/game_manager.gd")
var resume := Button.new()
var room_mode:=OptionButton.new()
var replace_campaign:=ConfirmationDialog.new()

func selected_path()->String:
	return Session.TEST_SAVE if room_mode.selected==1 else Session.SAVE

func select_room(index:int):
	resume.visible=Session.has_save(selected_path())
	resume.text="Test kaydını aç" if index==1 else "Hayatta kalma kaydını aç"
	host.text="Yeni test kampı kur" if index==1 else "Yeni kamp kur"
	status.text="Sınırsız malzeme · Anında üretim · Ayrı kayıt" if index==1 else "Otomatik kayıt · 2 dk     /     UDP 7777"

func new_camp():
	get_node("../NetworkManager").start(true,"",room_mode.selected==1,-1,room_mode.selected==1)

func confirm_camp():
	if not Session.has_save(selected_path()):
		new_camp()
		return
	replace_campaign.dialog_text="Bu modda kayıtlı bir kamp var. Yeni kamp ilk kayıtta onun yerini alacak."
	replace_campaign.popup_centered(Vector2i(510,165))
var work_panel:Panel
var work_label:Label
var practice_label:Label
var mimic_button:Button
var region_label:Label

class FrontierMap extends "res://ui/trail_map.gd":
	func destinations()->Array:
		var points:=super.destinations()
		for key in game.forest.P5.keys()+game.forest.OUTPOSTS.keys()+game.forest.EXPEDITION.keys():
			points.append([game.forest.valley.zones[key],game.forest.valley.title(key)])
		return points

	var labels:Array[Rect2]=[]
	var pins:Array[Vector2]=[]

	func clear_label(box:Rect2)->bool:
		for pin in pins:
			if box.grow(6.).has_point(pin): return false
		for label in labels:
			if label.grow(2.).intersects(box): return false
		return true

	func text_at(at:Vector2,s:String,color:Color,px:=15):
		if px==14 and s.ends_with(" m") and not s.begins_with("[L]"):
			var pin:=pins[labels.size()]
			px=13
			var bounds:=ThemeDB.fallback_font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px)
			var box:=Rect2(Vector2.ZERO,bounds)
			var left:=(size.x-map_width())*.5
			var top:=(size.y-map_width())*.5
			for j in 52:
				var offset:=floorf((j+2.)/4.)*18.*(1 if j%4<2 else -1)
				box.position=pin+Vector2(9 if j%2==0 else -9-bounds.x,offset-12)
				if box.position.x<left or box.end.x>left+map_width(): continue
				if box.position.y<top or box.end.y>top+map_width(): continue
				if clear_label(box): break
			labels.append(box)
			at=box.position+Vector2(0,13)
			if absf(at.y-pin.y)>10:
				draw_line(pin,Vector2(clampf(pin.x,at.x,box.end.x),at.y-5),Color("ffe7aa90"),1.)
			draw_rect(box.grow(1.),Color("101d22cd"))
		super.text_at(at,game.ui.prefs.binds.prompt(s) if not s.ends_with(" m") or s.begins_with("[L]") else s,color,px)

	func _draw():
		if not game.running: return
		labels.clear()
		pins.clear()
		for pair in destinations(): pins.append(size*.5+xy(pair[0])*map_width()/SPAN)
		for center in game.forest.valley.pools: pins.append(size*.5+xy(center)*map_width()/SPAN)
		super._draw()
		var d:Dictionary=game.stats[multiplayer.get_unique_id()]
		var kit:Dictionary=d.get("field_kit",{})
		var scale_map:=map_width()/SPAN
		var player=game.session.get_local_player()
		for spot in game.forest.valley.pools:
			var pond:=size*.5+xy(spot)*scale_map
			if player.position.distance_squared_to(spot)<55.*55.:
				draw_arc(pond,10.,0.,TAU,24,Color("65daf5"),2.)
			else:
				draw_circle(pond,6.,Color("112631"))
				draw_circle(pond,4.,Color("65daf5"))
		if game.ending==0:
			var next:=size*.5+xy(game.destination(game.objective()))*scale_map
			draw_arc(next,11.,0.,TAU,32,GOLD,2.)
			text_at(next+Vector2(-10,-14),game.ui.prefs.binds.key("journal"),GOLD,13)
		var legend:=Vector2(minf(size.x-197.,(size.x+map_width())*.5+18.),size.y*.5-165.)
		draw_rect(Rect2(legend,Vector2(187,98)),Color("101d22f5"))
		text_at(legend+Vector2(12,23),"●  BALIKÇILIK",Color("65daf5"),15)
		text_at(legend+Vector2(12,45),"Kıyıda [Q] at / çek" if d.get("rod",false) else "[Q] 2 odun + 3 lif",MINT,14)
		text_at(legend+Vector2(12,66),"Ateşte [E] pişir · [2] ye",Color("ede4c8"),13)
		text_at(legend+Vector2(12,87),"Toplam av · %d balık"%d.get("fish_total",0),GOLD,13)
		if kit.has("radio_set"):
			for peer in game.players.get_children():
				if peer==player: continue
				var dot:=size*.5+xy(peer.position)*scale_map
				var tint:=Color("ff815e") if peer.is_downed else MINT
				draw_circle(dot,6.,Color("0d211f"))
				draw_circle(dot,4.,tint)
				text_at(dot+Vector2(8,-7),game.Tools.teammate_name(int(str(peer.name))),tint,13)
			for fire in game.fires.get_children():
				if fire.state.left>0: draw_circle(size*.5+xy(fire.position)*scale_map,4.,Color("ff9240"))
		var left:float=d.get("scan_left",0.)
		if left>0.:
			for wolf in game.enemies.get_children():
				if player.position.distance_to(wolf.position)<=250.:
					draw_circle(size*.5+xy(wolf.position)*scale_map,3.5,Color("ff4747"))
			for number in game.forest.ZONE_CACHES:
				var box=game.forest.get_node_or_null("Items/R%d"%number)
				if box and player.position.distance_to(box.position)<=250.:
					draw_arc(size*.5+xy(box.position)*scale_map,8.,0.,TAU,20,MINT,2.)
			var radar:=Vector2(minf(size.x-181.,(size.x+map_width())*.5+18.),size.y*.5-55.)
			draw_rect(Rect2(radar,Vector2(172,94)),Color("101d22f5"))
			text_at(radar+Vector2(12,24),"TARAMA   %d sn"%ceili(left),GOLD,16)
			text_at(radar+Vector2(12,51),"●  Düşman",Color("ff7474"),15)
			text_at(radar+Vector2(12,77),"○  İkmal sandığı",MINT,15)
		if kit.is_empty(): return
		var origin:=Vector2(size.x*.5-map_width()*.5-230.,size.y*.5-182.)
		if origin.x<0: origin.x=8.
		draw_rect(Rect2(origin,Vector2(214,39+kit.size()*46)),Color("101d22f5"))
		text_at(origin+Vector2(10,22),"SAHA ÇANTASI",GOLD,14)
		var effects:={"radio_set":"Ekip ve ateşler haritada","electronics":"[P] 250 m tara · 1 parça",
			"documents":"Konum adlarını gösterir","military":"Isırık hasarı −2",
			"fuel":"Ateşte [O] · +90 sn","equipment":"Üretim hızı +%25","parka":"Dağ soğuğu −%80"}
		var row:=0
		for item in kit:
			var title:String=game.forest.FIELD_ITEMS.get(item,item)
			text_at(origin+Vector2(10,46+row*46),"%s ×%d"%[title,kit[item]],MINT,15)
			text_at(origin+Vector2(10,64+row*46),effects.get(item,""),Color("c0cecb"),13)
			row+=1

var supplies:Label
var bag: Label
var hint: Label
var reel_meter:=ProgressBar.new()
var time_label: Label
const GOLD := Color("ffcc7b")
const MINT := Color("a3f4cf")

func label(parent: Node, value: String, size: int, tint := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = value
	l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_color",tint)
	l.add_theme_color_override("font_outline_color",Color("102527"))
	l.add_theme_constant_override("outline_size",4)
	parent.add_child(l)
	return l

func panel(node: Control, color: Color, pad: int):
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(12)
	style.set_content_margin_all(pad)
	node.add_theme_stylebox_override("panel",style)

func _ready():
	menu.name = "MainMenu"
	hud.name = "HUD"
	add_child(menu)
	menu.position = Vector2(65,46)
	panel(menu,Color("102728ef"),32)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation",14)
	menu.add_child(v)
	label(v,"G Ü N   B A T I M I   /   06      •      1–4 OYUNCU",14,MINT)
	label(v,"KÖZ",68,GOLD)
	label(v,"Gece çökmeden ateşini yak.",21)
	ip.text = "127.0.0.1"
	ip.placeholder_text = "Sunucunun IP adresi"
	ip.custom_minimum_size = Vector2(325,44)
	v.add_child(ip)
	room_mode.add_item("Hayatta kalma")
	room_mode.add_item("Test kampı · Sınırsız")
	room_mode.select(0)
	room_mode.custom_minimum_size.y=40
	room_mode.item_selected.connect(select_room)
	v.add_child(room_mode)
	add_child(replace_campaign)
	replace_campaign.title="Yeni kamp"
	replace_campaign.ok_button_text="Yeni kamp kur"
	replace_campaign.cancel_button_text="Geri"
	replace_campaign.confirmed.connect(new_camp)
	resume.custom_minimum_size.y=40
	v.add_child(resume)
	resume.pressed.connect(func():
		var game=get_node("../NetworkManager")
		game.save_path=selected_path()
		game.load_camp(room_mode.selected==1))
	join.text = "Kampa katıl"
	for b in [host,join]:
		b.custom_minimum_size.y = 42
		v.add_child(b)
		for state in ["normal","hover","pressed"]:
			var style := StyleBoxFlat.new()
			style.bg_color=Color("efb66c") if b==host else Color("2c514b")
			if state=="hover": style.bg_color=style.bg_color.lightened(0.15)
			if state=="pressed": style.bg_color=style.bg_color.darkened(0.15)
			style.set_corner_radius_all(7)
			b.add_theme_stylebox_override(state,style)
		if b==host:
			for c in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
				b.add_theme_color_override(c,Color("192f2e"))
	host.pressed.connect(confirm_camp)
	join.pressed.connect(func(): get_node("../NetworkManager").start(false,ip.text))
	status = label(v,"",15,GOLD)
	select_room(0)
	if ProjectSettings.has_meta("last_message"):
		status.text=ProjectSettings.get_meta("last_message")
		ProjectSettings.remove_meta("last_message")
	label(v,"Godot Engine  •  godotengine.org/license",12,MINT)
	cancel.text = "Bağlantıyı iptal et"
	cancel.hide()
	v.add_child(cancel)
	cancel.pressed.connect(func(): get_node("../NetworkManager").reset.call_deferred("Bağlantı iptal edildi."))
	ip.text_submitted.connect(func(value): get_node("../NetworkManager").start(false,value))
	add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.hide()
	hud.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var fx := ShaderMaterial.new()
	fx.shader=preload("res://shaders/edge.gdshader")
	shade.material=fx
	setup_hud()
	crafting.name="CraftingMenu"
	crafting.external=true
	crafting.hide()
	add_child(crafting)
	crafting.closed.connect(leave_workbench)
	var career_button:=button(crafting.get_node("Canvas/Header"),"KARAKTER",341,27,163,48)
	career_button.name="Career"
	crafting.button(career_button,18)
	career_button.pressed.connect(func():
		crafting.close_menu()
		open_build()
		if build_menu.visible:
			build_menu.select_page(4)
			build_menu.show_skills())
	crafting.order_requested.connect(func(item,n): get_node("../NetworkManager").new_order(item,n))
	setup_settings()
	add_child(build_menu)
	build_menu.setup(self)

const SETTINGS_PATH := "user://settings.cfg"
var options := ConfigFile.new()
var echo_option:=CheckBox.new()
var settings := ColorRect.new()
var shadows := OptionButton.new()
var ssao := CheckBox.new()
var sensitivity := HSlider.new()
var volume := HSlider.new()
var save_button := Button.new()

const TIERS:=["Düşük","Orta","Yüksek","Ultra"]
var preset:=OptionButton.new()
var detail:={}
var ssil:=CheckBox.new()
var adaptive:=CheckBox.new()
var calm:=CheckBox.new()
var dim:=CheckBox.new()
var brightness:=HSlider.new()
var exposure_label:Label
var custom:={}
var reduce_flash:=false

func _values()->Dictionary:
	var data:={"ssao":ssao.button_pressed,"ssil":ssil.button_pressed,"exposure":brightness.value}
	for key in detail: data[key]=detail[key].selected
	return data

func _customize():
	preset.select(4)
	custom=_values()

func _select_profile(index:int):
	var level:=mini(index,3)
	var saved:Dictionary=custom if index==4 else {}
	for key in detail:
		var pick:OptionButton=detail[key]
		pick.select(clampi(int(saved.get(key,level)),0,pick.item_count-1))
	ssao.set_pressed_no_signal(not ssao.disabled and saved.get("ssao",level>=2))
	ssil.set_pressed_no_signal(not ssil.disabled and saved.get("ssil",level>=3))
	brightness.set_value_no_signal(saved.get("exposure",100.))
	exposure_label.text="Pozlama   %d%%"%brightness.value

func _graphics(rows:VBoxContainer):
	var method:=RenderingServer.get_current_rendering_method()
	var advanced:=method=="forward_plus"
	label(rows,"Grafik  ·  "+("Forward+" if advanced else method.capitalize()),21,GOLD)
	for title in TIERS+["Özel"]: preset.add_item(title)
	rows.add_child(preset)
	var grid:=GridContainer.new()
	grid.columns=2
	grid.add_theme_constant_override("h_separation",20)
	rows.add_child(grid)
	var titles:={"lod":"Görüş detayı","shadows":"Gölgeler","particles":"Parçacıklar","fog":"Sis","reflection":"Yansıma","aa":"Kenar yumuşatma"}
	for key in titles:
		label(grid,titles[key],15)
		var pick:=shadows if key=="shadows" else OptionButton.new()
		var levels:=TIERS.duplicate()
		if key=="shadows": levels=["Kapalı","48 m","76 m","104 m"]
		if key=="aa": levels=["Kapalı","FXAA","MSAA 2×","TAA"] if advanced else ["Kapalı","MSAA 2×","MSAA 4×","MSAA 8×"]
		if key=="reflection": levels=["Kapalı","Gökyüzü","SSR","SSR yüksek"] if advanced else ["Kapalı","Gökyüzü"]
		for title in levels: pick.add_item(title)
		pick.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		grid.add_child(pick)
		detail[key]=pick
		pick.item_selected.connect(func(_idx): _customize())
	exposure_label=label(grid,"Pozlama",15)
	brightness.min_value=70
	brightness.max_value=130
	brightness.step=1
	brightness.value_changed.connect(func(v):
		exposure_label.text="Pozlama   %d%%"%v
		_customize())
	grid.add_child(brightness)
	ssao.text="SSAO"
	ssil.text="SSIL"
	for box in [ssao,ssil]:
		box.disabled=not advanced
		if not advanced: box.tooltip_text="Forward+ gerekli"
		grid.add_child(box)
		box.toggled.connect(func(_on): _customize())
	for key in detail:
		custom[key]=options.get_value("graphics",key,2)
	custom.ssao=options.get_value("graphics","ssao",true)
	custom.ssil=options.get_value("graphics","ssil",false)
	custom.exposure=options.get_value("graphics","exposure",100.)
	var legacy:=clampi(int(options.get_value("game","shadows",2)),0,2)
	var index:=clampi(int(options.get_value("graphics","preset",legacy)),0,4)
	preset.select(index)
	_select_profile(index)
	if advanced and not options.has_section_key("graphics","preset") and options.has_section_key("game","ssao"):
		ssao.set_pressed_no_signal(options.get_value("game","ssao"))
		if ssao.button_pressed!=(legacy>=2): _customize()
	preset.item_selected.connect(_select_profile)
	adaptive.text="Dinamik kalite"
	calm.text="Vuruş sarsıntısını azalt"
	dim.text="Parlamayı ve flaşları azalt"
	adaptive.button_pressed=options.get_value("graphics","dynamic",true)
	calm.button_pressed=options.get_value("graphics","calm",false)
	dim.button_pressed=options.get_value("graphics","dim",false)
	for item in [adaptive,calm,dim]: rows.add_child(item)
	label(rows,"Dinamik kalite seçtiğin sınırları aşmaz.",14,MINT)

var prefs:=preload("res://ui/preferences.gd").new()
var help_keys:=[]
var controls_button:Button
var build_button:Button
var slot_keys:=[]

func refresh_shortcuts():
	var k=prefs.binds
	var titles:=[k.key("build_shelter")+" / F4",k.key("cancel_build"),k.key("attack"),k.key("interact"),k.key("workshop"),
		k.key("move_forward")+k.key("move_left")+k.key("move_backward")+k.key("move_right")+" / "+k.key("sprint"),
		k.key("jump")+" / "+k.key("crouch"),k.key("quick_slot_1")+" · "+k.key("quick_slot_2")+" · "+k.key("quick_slot_3"),
		k.key("quick_slot_4")+" / "+k.key("shoot"),k.key("map")+" / "+k.key("journal"),k.key("ping")]
	for i in titles.size():
		help_keys[i].text=titles[i]
		help_keys[i].text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		help_keys[i].tooltip_text=titles[i]
	controls_button.text=k.prompt("[H]  Kontroller")
	build_button.text=k.prompt("[B]  İnşa")
	actions_button.text=k.key("cancel_build")+"   İşlemler"
	for i in slot_keys.size():
		slot_keys[i].text=k.prompt("[%d]"%(i+1))
		slot_keys[i].size.x=45
		slot_keys[i].clip_text=true

func setup_settings():
	if FileAccess.file_exists(SETTINGS_PATH): options.load(SETTINGS_PATH)
	var settings_button:=Button.new()
	settings_button.text="Ayarlar  [F2]"
	add_child(settings_button)
	settings_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	settings_button.position+=Vector2(-164,20)
	settings_button.size=Vector2(144,36)
	settings_button.pressed.connect(toggle_settings)
	menu.visibility_changed.connect(func(): settings_button.visible=menu.visible)
	button(hud,"[F2] Ayarlar",-144,94,124,30,Control.PRESET_TOP_RIGHT).pressed.connect(toggle_settings)
	settings.name="Settings"
	settings.color=Color("060c10bb")
	add_child(settings)
	settings.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	settings.hide()
	prefs.setup(self)
	var rows:VBoxContainer=prefs.pages[4]
	label(rows,"Kamp ve kısayollar",20,GOLD)
	save_button.text="Kampı kaydet  [F5]"
	save_button.pressed.connect(func():
		$"../NetworkManager".save_camp()
		toggle_settings())
	rows.add_child(save_button)
	prefs.button(rows,"Mikrofon ve Taklitçi ayarları",prefs.select.bind(prefs.MIC))
	label(rows,"F6 · Yakın sohbet      F9 · Taklit örneği      F1 · Taklitçiyle konuş",14,MINT)
	label(rows,"İnşa ve savunma tuşları için H ile kontrolleri aç.",14,MINT)
	label(rows,"F2 · Ayarlar      F5 · Kampı kaydet      F11 · Tam ekran",14)
	for b in find_children("*","BaseButton",true,false):
		if b is Button and not b is OptionButton: b.pressed.connect(prefs.mix.tick)
	refresh_shortcuts()
	$"../NetworkManager".session.player_joined.connect(set_mouse_speed)
	apply_settings()

func set_mouse_speed(id: int):
	if id==multiplayer.get_unique_id():
		var actor=$"../NetworkManager".session.get_player(id)
		actor.mouse_sensitivity=.002*sensitivity.value/100.0
		actor.mouse_axes=Vector2(-1. if prefs.invert_x.button_pressed else 1.,prefs.sensitivity_y.value*.01*(-1. if prefs.invert_y.button_pressed else 1.))
		actor.hit_shake_strength=.18 if calm.button_pressed else 1.

func apply_settings():
	var forest=$"../World/Forest"
	var sky=forest.get_node("Sky")
	var data:=_values()
	reduce_flash=dim.button_pressed
	data.dim=reduce_flash
	data.dynamic=adaptive.button_pressed
	var limit:=0
	for key in detail: limit=maxi(limit,data[key])
	if data.ssao: limit=maxi(limit,1)
	if data.ssil: limit=3
	sky.profile(limit,data.ssao,not ssao.disabled,data)
	prefs.mix.level("Master",volume.value)
	if $"../NetworkManager".running: set_mouse_speed(multiplayer.get_unique_id())

func toggle_settings():
	var game=$"../NetworkManager"
	if crafting.visible or build_menu.visible or game.deadline>0: return
	settings.visible=not settings.visible
	if settings.visible: game.voice.cancel()
	prefs.microphone.update_consent()
	save_button.visible=game.running and multiplayer.is_server()
	if game.running: game.session.get_local_player().set_movement_enabled(not settings.visible)
	if settings.visible:
		prefs.muted.set_pressed_no_signal(prefs.mix.silent)
		prefs.select(prefs.page)
		return
	prefs.save()
	apply_settings()
	options.set_value("game","shadows",mini(2,shadows.selected))
	options.set_value("graphics","preset",preset.selected)
	options.set_value("graphics","dynamic",adaptive.button_pressed)
	options.set_value("graphics","calm",calm.button_pressed)
	options.set_value("graphics","dim",dim.button_pressed)
	for key in custom: options.set_value("graphics",key,custom[key])
	if not ssao.disabled: options.set_value("game","ssao",ssao.button_pressed)
	options.set_value("game","mouse",sensitivity.value)
	options.set_value("game","volume",volume.value)
	if options.save(SETTINGS_PATH)!=OK: push_warning("Ayarlar kaydedilemedi.")

func workshop():
	var game=get_node("../NetworkManager")
	if not game.running or game.session.get_local_player().is_downed: return
	game.session.get_local_player().set_movement_enabled(false)
	help_panel.hide()
	hud.hide()
	var wearer=game.session.get_local_player()
	game.submit(wearer.position,wearer.rotation.y,"view/bag",false)
	crafting.open_menu()
	crafting.pending=true
	crafting.detail()
	game.query_stock()

func leave_workbench():
	var game=get_node("../NetworkManager")
	if game.running:
		hud.show()
		var wearer=game.session.get_local_player()
		game.submit(wearer.position,wearer.rotation.y,"view/close",false)
		wearer.hands.clear_props()
		wearer.set_movement_enabled(true)

var build_menu=preload("res://ui/build_menu.gd").new()

func open_build(actions:=false):
	var game=$"../NetworkManager"
	if not game.running or not hud.visible or crafting.visible or settings.visible or hud.get_node("TrailMap").visible: return
	var p=game.session.get_local_player()
	if is_instance_valid(p): build_menu.open(p,actions)

func _input(event):
	if $"../NetworkManager".dialog.opened: return
	if settings.visible:
		if prefs.capture(event):
			get_viewport().set_input_as_handled()
		elif event is InputEventKey and event.pressed and not event.echo and prefs.binds.from_event(event) in [KEY_ESCAPE,KEY_F2]:
			toggle_settings()
			get_viewport().set_input_as_handled()
		return
	var press:bool=(event is InputEventKey or event is InputEventMouseButton) and event.is_pressed() and not event.is_echo()
	var mapped:int=prefs.binds.code(event) if press else 0
	if build_menu.visible:
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT: return
		if event.is_action_pressed("cancel_build"):
			build_menu.close()
			get_viewport().set_input_as_handled()
		elif press:
			var key:int=mapped
			if key in [KEY_ESCAPE,KEY_B,KEY_F4,KEY_TAB,KEY_Z,KEY_I]:
				build_menu.close()
				if key in [KEY_TAB,KEY_I,KEY_Z]: workshop()
				get_viewport().set_input_as_handled()
			elif event is InputEventKey and prefs.binds.from_event(event) not in [KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT,KEY_ENTER,KEY_SPACE,KEY_KP_ENTER]:
				get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE and not crafting.visible: return
	if press and hud.visible and not crafting.visible and mapped in [KEY_B,KEY_F4]:
		open_build()
		get_viewport().set_input_as_handled()
		return
	if press and not crafting.visible:
		if journal_key(event):
			get_viewport().set_input_as_handled()
			return
		var code:int=mapped
		if code==KEY_F2:
			toggle_settings()
			get_viewport().set_input_as_handled()
			return
		if code==KEY_F5 and multiplayer.is_server() and $"../NetworkManager".running:
			$"../NetworkManager".save_camp()
			get_viewport().set_input_as_handled()
			return
	if settings.visible: return
	if event is InputEventKey and event.pressed and not event.echo and KEY_F3 in [event.physical_keycode,event.keycode]:
		var game=$"../NetworkManager"
		if game.running and game.test_room:
			game.new_order("explore",1)
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode==KEY_F8 or event.keycode==KEY_F8):
		var game=get_node("../NetworkManager")
		if game.running and game.test_room:
			game.new_order("practice",1)
			get_viewport().set_input_as_handled()
		return
	if crafting.visible:
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT: return
		if press and mapped==KEY_TAB and not get_viewport().gui_get_focus_owner() is LineEdit:
			crafting.close_menu()
			get_viewport().set_input_as_handled()
			return
		if press and mapped==KEY_G:
			if get_viewport().gui_get_focus_owner() is LineEdit or crafting.pending: return
			var hovered:=get_viewport().gui_get_hovered_control()
			if not hovered: return
			for i in crafting.slots.size():
				var slot: Control=crafting.slots[i][0]
				if crafting.slot_keys[i]!="" and (hovered==slot or slot.is_ancestor_of(hovered)):
					var game=get_node("../NetworkManager")
					var p=game.session.get_local_player()
					game.submit(p.position,p.rotation.y,"drop/"+crafting.slot_keys[i],false)
					get_viewport().set_input_as_handled()
					break
		return
	if event.is_action_pressed("controls_help") and hud.visible:
		help_panel.visible=not help_panel.visible
		get_viewport().set_input_as_handled()
		return
	if press and mapped in [KEY_TAB,KEY_I,KEY_Z] and hud.visible:
		workshop()
		get_viewport().set_input_as_handled()
		return
	if mapped==KEY_M and hud.visible:
		var sound=get_node("../AudioManager")
		sound.muted=not sound.muted
		prefs.muted.set_pressed_no_signal(sound.muted)
		options.set_value("audio","muted",sound.muted)
		options.save(SETTINGS_PATH)
		get_viewport().set_input_as_handled()
		get_node("../NetworkManager").feedback("Ses kapalı" if sound.muted else "Ses açık")
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_F11:
		var win := get_window()
		win.mode = Window.MODE_WINDOWED if win.mode==Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
		get_viewport().set_input_as_handled()

func busy(value: bool):
	room_mode.disabled=value
	resume.disabled=value
	cancel.visible = value
	host.disabled = value
	join.disabled = value
	ip.editable = not value

var pins: Array[Label]=[]
var pings := {}
var ore_target: Node3D
var scan_after := 0
var meters: Array[ColorRect]=[]
var consumed := [0,0,0]
var food_serial := -1
var cooldown_peak := 0.0

func hide_nametag_for_clone(actor: Node) -> bool:
	return actor!=null and actor.get_meta("hide_nametag_for_clone",false)

func mark_ping(id: int, pos: Vector3):
	var game=$"../NetworkManager"
	if not game.players.has_node(str(id)): return
	if pings.has(id): pings[id].label.queue_free()
	var marker:=Label3D.new()
	marker.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	marker.fixed_size=true
	marker.pixel_size=.0008
	marker.no_depth_test=true
	marker.modulate=GOLD
	marker.outline_size=7
	$"../World".add_child(marker)
	marker.global_position=pos+Vector3.UP*.45
	pings[id]={"label":marker,"point":pos,"until":Time.get_ticks_msec()+8000}

var compass_yaw := INF
var heading_deg:=-1
var omen_label:Label
var omen_tween:Tween
var edge_mix:={}
var directions:={}

func omen(text:String):
	if omen_tween: omen_tween.kill()
	omen_label.text=prefs.binds.prompt(text)
	omen_label.modulate.a=0.
	omen_label.show()
	omen_tween=omen_label.create_tween()
	omen_tween.tween_property(omen_label,"modulate:a",1.,.24)
	omen_tween.tween_interval(2.4)
	omen_tween.tween_property(omen_label,"modulate:a",0.,.56)
	omen_tween.tween_callback(omen_label.hide)

func blend_edge(key:String,value:float):
	var prev:float=edge_mix.get(key,0.)
	var speed:=9. if key=="chill" else 17.
	var next:=lerpf(prev,value,1.-exp(-speed*get_physics_process_delta_time()))
	if key=="damage": next=maxf(next,value)
	if absf(next-value)<.002: next=value
	if next!=prev:
		edge_mix[key]=next
		shade.material.set_shader_parameter(key,next)

func _process(dt:float):
	if not hud.visible: return
	var game=$"../NetworkManager"
	if not game.running: return
	fps_wait-=dt
	if fps_wait<=0.0:
		fps_wait=.5
		fps_label.text="%d FPS" % Engine.get_frames_per_second()
	update_journal(game,dt)
	for peer in game.players.get_children():
		var tag:Label3D=peer.name_tag
		if not tag: continue
		if hide_nametag_for_clone(peer):
			tag.hide()
			continue
		var target:=1. if peer.is_downed else 1.-smoothstep(74.,85.,float(peer.tag_distance))
		if not tag.visible: target=0.
		var alpha:=lerpf(float(tag.get_meta("opacity",0.)),target,1.-exp(-12.*dt))
		tag.set_meta("opacity",alpha)
		tag.modulate.a=alpha
		tag.outline_modulate.a=alpha


func compass_offset(p: Node3D, point: Vector3) -> Vector3:
	var heading := p.rotation.y if is_inf(compass_yaw) else compass_yaw
	return (point-p.global_position).rotated(Vector3.UP,-heading)

func direction(p: Node3D, point: Vector3, slot:="focus") -> String:
	var v:=compass_offset(p,point)
	var angle:=atan2(v.x,-v.z)
	var old:Vector2i=directions.get(slot,Vector2i(-1,-1))
	if old.x<0 or absf(angle_difference(old.x*PI/4,angle))>deg_to_rad(25.):
		old.x=posmod(roundi(angle/(PI/4)),8)
	if absf(v.length()-old.y)>.67: old.y=roundi(v.length())
	directions[slot]=old
	return "%s %d m" % [["↑","↗","→","↘","↓","↙","←","↖"][old.x],old.y]

func update_pins(game,p,d: Dictionary,camp: Vector3,has_camp: bool):
	var now:=Time.get_ticks_msec()
	if now>=scan_after or not is_instance_valid(ore_target):
		scan_after=now+750
		ore_target=null
		var best:=INF
		for node in game.forest.nodes.values():
			if not node.has_meta("ore_type"): continue
			var dist: float=p.global_position.distance_squared_to(node.global_position)
			if dist<best:
				best=dist
				ore_target=node
	pins[0].text=("Kamp " if has_camp else "Doğuş ")+direction(p,camp if has_camp else d.checkpoint,"camp")
	pins[1].text="Ölüm "+direction(p,d.death_point,"death") if d.has("death_point") else ""
	pins[2].text=""
	if is_instance_valid(ore_target) and ore_target.is_inside_tree():
		var ore: String={"iron":"Demir","stone":"Taş","coal":"Kömür","sulfur":"Kükürt"}[ore_target.get_meta("ore_type")]
		pins[2].text=ore+" "+direction(p,ore_target.global_position,"ore")
	var latest:=-1
	pins[3].text=""
	for id in pings.keys():
		var ping: Dictionary=pings[id]
		if now>=ping.until or not game.players.has_node(str(id)):
			ping.label.queue_free()
			pings.erase(id)
			directions.erase("ping"+str(id))
			continue
		var text: String=game.Tools.teammate_name(id)+" · "+direction(p,ping.point,"ping"+str(id))
		if game.echo.visible and hide_nametag_for_clone(game.echo) and game.echo.global_position.distance_to(ping.point)<2.5:
			text="İşaret · ? m"
		var fade:=smoothstep(0.,.48,(ping.until-now)*.001)
		ping.label.modulate.a=fade
		ping.label.outline_modulate.a=fade
		ping.label.text="◆ "+text
		if ping.until>latest:
			latest=ping.until
			pins[3].text="◆ "+text

func update_meters(d: Dictionary):
	var now:=Time.get_ticks_msec()
	var serial: int=d.get("food_serial",0)
	if food_serial>=0 and serial!=food_serial:
		var index:=SLOT_KEYS.find(d.get("last_food",""))
		if index in [0,1,2]: consumed[index]=now+600
	food_serial=serial
	for i in 3:
		var fraction:=clampf((consumed[i]-now)/600.0,0,1)
		var count:int=d[SLOT_KEYS[i]]+(d.get("grilled",0) if i==1 else 0)
		meters[i].size.x=(slot_buttons[i].size.x-8)*fraction
		slot_buttons[i].modulate=Color("acb5b8") if count==0 and fraction==0 else Color.WHITE
	cooldown_peak=maxf(cooldown_peak,d.hit_wait) if d.hit_wait>0 else 0.0
	meters[3].size.x=(slot_buttons[3].size.x-8)*d.hit_wait/maxf(.001,cooldown_peak)
	meters[4].size.x=(slot_buttons[4].size.x-8)*minf(1.0,minf(d.wood/3.0,d.stone/2.0))

func refresh(d: Dictionary, phase: float, message: String, count: int):
	var hour := int(phase*1440+360)%1440
	var game = get_node("../NetworkManager")
	var blood: bool = game.Survival.blood_moon(game.day,phase)
	game.forest.get_node("Sky").sky_mat.set_shader_parameter("blood_moon",1.0 if blood else 0.0)
	var p = game.session.get_local_player()
	refresh_build(p,d)
	if is_inf(compass_yaw): compass_yaw=p.rotation.y
	compass_yaw=lerp_angle(compass_yaw,p.rotation.y,1.-exp(-25.*get_physics_process_delta_time()))
	if heading_deg<0 or absf(angle_difference(deg_to_rad(-heading_deg),compass_yaw))>deg_to_rad(.68):
		heading_deg=posmod(roundi(-rad_to_deg(compass_yaw)),360)
	var deg:=heading_deg
	var cardinal: String=["K","KD","D","GD","G","GB","B","KB"][roundi(deg/45.0)%8]
	var destination: Vector3=Vector3.ZERO
	var distance := INF
	var tag := "Başlangıç"
	for group in [game.tents,game.fires]:
		for point in group.get_children():
			var dist: float=p.position.distance_to(point.position)
			if dist<distance:
				distance=dist
				destination=point.position
				tag="Çadır" if group==game.tents else "Ateş"
	update_pins(game,p,d,destination,distance<INF)
	update_meters(d)
	var valley=game.forest.valley
	var key:String=valley.zone_at(p.position,128.)
	region_label.visible=key!=""
	if region_label.visible:
		var danger:bool=valley.dangerous(key)
		var region:String=valley.title(key)
		var location:Vector3=valley.zones[key]
		var suffix:="Yüksek tehlike" if danger else "Yol ayrımı"
		if p.position.distance_to(location)>24.:
			if not d.get("atlas",[]).has(region) and not d.get("explore",false) and not d.get("field_kit",{}).has("documents"): region="?"
			suffix=direction(p,location,"zone")
		if key in game.forest.P5 or key in game.forest.OUTPOSTS:
			var grade:String=(game.forest.P5[key] if key in game.forest.P5 else game.forest.OUTPOSTS[key])[1]+" tehlike"
			suffix=grade+"  ·  "+direction(p,location,"zone")
		if key in game.forest.EXPEDITION:
			suffix=game.forest.EXPEDITION[key][1]+"  ·  "+direction(p,location,"zone")
			if valley.below(p.position)>.1:
				region=valley.title(key)
				var vault:="R865" if key=="geode" else "R868"
				suffix=game.lock_hint(vault)
				if suffix=="": suffix="Merkez açıldı" if vault not in game.gone else "Bölge temizlendi"
		region_label.text=region+"  ·  "+suffix
		region_label.modulate=Color("ffac88") if danger else MINT
	for peer in game.players.get_children():
		if peer!=p and peer.is_downed:
			destination=peer.position
			tag="Yardım %d sn"%ceili(peer.down_left)
			break
	var reading := "%s  %03d°     •     %s   %s"%[cardinal,deg,tag,direction(p,destination)]
	if bearing.text!=reading: bearing.text=reading
	time_label.text="GÜN %d  •  %02d.%02d  •  %d kişi"%[game.day,int(hour/60.0),hour%60,count]
	practice_label.get_parent().visible=game.test_room
	mimic_button.visible=game.test_room and multiplayer.is_server()
	practice_label.text=prefs.binds.prompt("[F3] Keşif · [L] Harita") if d.get("explore",false) else ("[F8] Koruma açık · F3 Test" if d.practice else "[F8] Normal · F3 Test")
	if d.get("unlimited",false):
		practice_label.text="∞ Test   •   F3 Keşif" if not d.get("explore",false) else "∞ Keşif   •   L Harita"
		if not d.practice: practice_label.text="∞ Test   •   F8 Koruma"
	practice_label.add_theme_color_override("font_color",MINT if d.practice else GOLD)
	if d.down>0: help_panel.hide()
	var heat:int=d.get("camp_heat",-1)
	var warning:String=d.get("siege","")
	camp_label.visible=heat>=0 or warning!=""
	camp_label.text=warning if warning!="" else "Üs tehdidi  %d / 100"%heat
	camp_label.add_theme_color_override("font_color",Color("ff977b") if heat>=65 or warning!="" else MINT)
	var rank:int=d.get("rank",1)
	var base:=Growth.threshold(rank)
	var top:=Growth.threshold(rank+1)
	var xp:int=d.get("career_xp",0)-base
	career_bar.max_value=top-base
	career_bar.value=xp if rank<50 else top-base
	var progress:="MAX" if rank==50 else "%d/%d XP"%[xp,top-base]
	career_label.text="%s  ·  Sv.%d   %s"%[Growth.NAMES[d.get("hero",0)],rank,progress]
	if seen_rank>0 and rank>seen_rank: omen("Seviye %d   ·   %d can   ·   %d güç"%[rank,d.max_hp,d.max_stamina])
	seen_rank=rank
	for k in bars:
		bars[k].max_value=d.get("max_"+k,100)
		bars[k].value=d[k]
		levels[k].text=str(ceili(d[k]))+(" / %d"%bars[k].max_value if k in ["hp","stamina"] else "")
	if d.hp<previous_hp-2: flash=1
	previous_hp=d.hp
	flash=maxf(0,flash-get_physics_process_delta_time()*1.75)
	blend_edge("low_health",1.0-smoothstep(0.0,45.0,float(d.hp)))
	blend_edge("damage",maxf(flash*(.32 if reduce_flash else 1.),0.55 if d.down>0 else 0))
	blend_edge("bleeding",clampf(float(d.get("bleeding",0.0)),0.0,1.0))
	var frost:float=game.forest.get_node("Sky").snow_mix
	if d.get("field_kit",{}).has("parka") or d.warm or d.sheltered: frost*=.25
	blend_edge("chill",maxf(.46*frost,clampf((36-d.heat)/36.0,0,1)))
	bag.text="Odun %d · Taş %d · Lif %d"%[d.wood,d.stone,d.fiber_count]
	if d.get("unlimited",false): bag.text="∞  Sınırsız malzeme"
	var context=p.ray.get_collider()
	var camp:bool=help_panel.visible or (is_instance_valid(context) and context.has_meta("action"))
	var extra:=PackedStringArray()
	if camp:
		extra.append("Yaş %d · Reçine %d · Kül %d"%[d.wet,d.resin,d.ash])
		extra.append("Taş %d · Çiğ %d · Yanık %d"%[d.flat,d.raw,d.burnt])
	elif d.get("shield",false) or d.get("sword",false):
		var weapon:="Dağ palası" if d.get("sabre",false) else "Kılıç" if d.sword else "Balta"
		extra.append(weapon+(" · Kalkan" if d.get("shield",false) else ""))
		if d.get("counter",0.)>0.: extra.append("Karşı vuruş · %.1f sn"%d.counter)
		elif d.get("guard_wait",0.)>0.: extra.append("Savunma · %.1f sn"%d.guard_wait)
		else: extra.append(prefs.binds.key("cancel_build")+" · Savun")
	if d.hot>0 or d.boost>0:
		extra.append(("Sıcak %d sn  "%ceili(d.hot) if d.hot>0 else "")+("Güç %d sn"%ceili(d.boost) if d.boost>0 else ""))
	supplies.text="\n".join(extra)
	var inset:=16*(3-extra.size())
	var card:=supplies.get_parent() as Control
	card.size.y=258-inset
	card.offset_top=-274+inset
	card.offset_bottom=-16
	career_label.position.y=220-inset
	career_bar.position.y=244-inset
	supplies.size.y=51-inset
	camp_label.offset_top=-307+inset
	camp_label.offset_bottom=-277+inset
	if blood: time_label.text="KANLI AY · %02d.%02d  •  %d kişi"%[int(hour/60.0),hour%60,count]
	if d.get("bleeding",0)>0:
		message="Kanama · %d sn · [Tab] Sargı kullan"%ceili(d.bleeding)+("\n"+message if message!="" else "")
	var info:=PackedStringArray()
	if d.get("roofed",false): info.append("Kapalı ev · Korunaklı" if d.sheltered else "Çatı altında")
	if not crafting.job.is_empty():
		info.append("%s ×%d · %.1f sn"%[crafting.NAMES[crafting.job.item],crafting.job.n,crafting.job.left])
	if d.arrows>=0: info.append("[X] %s · %d ok"%["Uzun yay" if d.get("longbow",false) else "Yay",d.arrows])
	work_panel.visible=not info.is_empty() and not help_panel.visible
	work_panel.size.y=maxi(42,8+info.size()*17)
	work_label.size.y=work_panel.size.y
	work_label.text=prefs.binds.prompt("\n".join(info))
	var active:int=p.active_slot()
	for i in 5:
		if i<3:
			if i==1 and d.get("grilled",0)>0 and d.cooked==0:
				slot_text[i].text="Balık ×"+str(d.grilled)
			else: slot_text[i].text=SLOT_NAMES[i]+" ×"+str(d[SLOT_KEYS[i]])
		if active!=last_slot:
			slot_buttons[i].add_theme_stylebox_override("normal",hot if active==i+1 else idle)
			slot_text[i].add_theme_color_override("font_color",GOLD if active==i+1 else Color("edf4f1"))
	last_slot=active
	reel_meter.visible=d.has("cast") and d.cast.wait<=0.
	if reel_meter.visible: reel_meter.value=clampf(1.+d.cast.wait/game.REEL_TIME,0.,1.)
	hint.text = prefs.binds.prompt(message)
	hint.visible = message!="" and not build_menu.visible and not game.mimic_lab.voice_scene()
	if hint.visible and not hint.has_theme_stylebox_override("normal"):
		var h := StyleBoxFlat.new()
		h.bg_color=Color("102629ca")
		h.set_corner_radius_all(6)
		h.set_content_margin_all(6)
		hint.add_theme_stylebox_override("normal",h)
	if crafting.visible and d.down>0: crafting.close_menu()

const Icon=preload("res://ui/hud_icon.gd")
const Art=preload("res://ui/crafting_menu.gd").Art
const SLOT_NAMES:=["Meyve","Pişmiş et","Su","Balta","Ateş"]
const SLOT_KEYS:=["berry","cooked","bottle","axe","heat"]
const GLASS:=Color("101f22df")
const EDGE:=Color("d0e7df38")
var help_panel:Panel
var slot_text:Array[Label]=[]
var slot_buttons:Array[Button]=[]
var last_slot:=-1
var hot:StyleBoxFlat
var idle:StyleBoxFlat

func skin(fill:Color,edge:=EDGE,radius:=7) -> StyleBoxFlat:
	var box:=StyleBoxFlat.new()
	box.bg_color=fill
	box.set_corner_radius_all(radius)
	box.set_border_width_all(1)
	box.border_color=edge
	return box

func place(node:Control,parent:Control,x:float,y:float,w:float,h:float,anchor:=Control.PRESET_TOP_LEFT):
	parent.add_child(node)
	node.set_anchors_preset(anchor)
	node.offset_left=x
	node.offset_top=y
	node.offset_right=x+w
	node.offset_bottom=y+h
	node.mouse_filter=Control.MOUSE_FILTER_IGNORE

func plate(key:String,x:int,y:int,w:int,h:int,anchor:int) -> Panel:
	var b:=Panel.new()
	b.name=key
	var st:=skin(GLASS)
	st.shadow_color=Color("050f1240")
	st.shadow_size=4
	b.add_theme_stylebox_override("panel",st)
	place(b,hud,x,y,w,h,anchor)
	return b

func caption(parent:Control,t:String,pt:int,x:int,y:int,w:int,h:int,align:=HORIZONTAL_ALIGNMENT_LEFT,col:=Color("f0f6f2")) -> Label:
	var l:=Label.new()
	l.text=t
	l.add_theme_font_size_override("font_size",pt)
	l.add_theme_color_override("font_color",col)
	l.horizontal_alignment=align
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	place(l,parent,x,y,w,h)
	return l

func button(parent:Control,t:String,x:int,y:int,w:int,h:int,anchor:=Control.PRESET_TOP_LEFT) -> Button:
	var b:=Button.new()
	place(b,parent,x,y,w,h,anchor)
	b.text=t
	b.focus_mode=Control.FOCUS_NONE
	b.mouse_filter=Control.MOUSE_FILTER_STOP
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size",13)
	b.add_theme_color_override("font_color",Color("faf5e8"))
	b.add_theme_stylebox_override("normal",skin(Color("162121b8")))
	b.add_theme_stylebox_override("hover",skin(Color("405451e0"),GOLD))
	b.add_theme_stylebox_override("pressed",skin(Color("805a32ee"),GOLD))
	return b

const Plans=preload("res://scripts/build_system.gd")
var catalog:Panel
var actions_button:Button
var plan_title:Label
var plan_keys:Label

func setup_build():
	catalog=plate("CampPlans",20,-71,298,142,Control.PRESET_CENTER_LEFT)
	catalog.hide()
	caption(catalog,"ÇEKİÇ    /    YERLEŞTİRME",14,16,10,265,24,HORIZONTAL_ALIGNMENT_LEFT,GOLD)
	plan_title=caption(catalog,"",20,16,37,265,28)
	plan_keys=caption(catalog,"",14,16,69,268,62,HORIZONTAL_ALIGNMENT_LEFT,MINT)

func refresh_build(p,_d:Dictionary):
	var mode:String=p.builder.mode
	var focus=p.ray.get_collider()
	actions_button.visible=mode=="" and not help_panel.visible and (not p.captured or (is_instance_valid(focus) and (focus.has_meta("structure") or focus.has_meta("action"))))
	catalog.visible=mode!="" and not help_panel.visible and not hud.get_node("TrailMap").visible
	if not catalog.visible: return
	plan_title.text=Plans.PARTS.get(mode,[Plans.LABELS.get(mode,"Çadır" if mode=="tent" else "Kamp ateşi")])[0]
	plan_keys.text="%s   Parça değiştir     •     %s   İptal"%[prefs.binds.key("build_shelter"),prefs.binds.key("cancel_build")]
	if mode in Plans.PARTS:
		plan_keys.text+="\nTekerlek   Parça"+("     %s   Çevir"%prefs.binds.key("inspect") if mode not in Plans.EDGES else "     Otomatik hizalama")

func setup_hud():
	setup_build()
	process_priority=20
	omen_label=Label.new()
	omen_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	omen_label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	omen_label.add_theme_stylebox_override("normal",skin(Color("130f16db")))
	omen_label.add_theme_color_override("font_color",Color("f4c6a5"))
	place(omen_label,hud,-174,143,348,31,Control.PRESET_CENTER_TOP)
	omen_label.hide()
	fps_label=label(hud,"",13,Color("e1f7ed"))
	fps_label.name="FPS"
	fps_label.position=Vector2(20,0)
	fps_label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	fps_label.add_theme_constant_override("outline_size",3)
	var clock:=plate("Clock",20,20,208,34,Control.PRESET_TOP_LEFT)
	place(Icon.new("dot",Color("5ce89b")),clock,8,8,18,18)
	time_label=caption(clock,"",14,27,0,172,34,HORIZONTAL_ALIGNMENT_CENTER)
	work_panel=plate("CraftStatus",20,60,208,42,Control.PRESET_TOP_LEFT)
	work_label=caption(work_panel,"",12,2,0,204,42,HORIZONTAL_ALIGNMENT_CENTER,GOLD)
	work_panel.hide()
	var compass:=plate("Compass",-129,20,258,35,Control.PRESET_CENTER_TOP)
	place(Icon.new("scale",Color("f0f6ee6b")),compass,12,1,234,30)
	bearing=caption(compass,"",14,1,2,256,33,HORIZONTAL_ALIGNMENT_CENTER)
	region_label=caption(compass,"",14,-65,84,388,24,HORIZONTAL_ALIGNMENT_CENTER)
	region_label.add_theme_stylebox_override("normal",skin(Color("101f22df")))
	var strip:=plate("Waypoints",-180,58,360,24,Control.PRESET_CENTER_TOP)
	for i in 3:
		pins.append(caption(strip,"",12,i*120,0,120,24,HORIZONTAL_ALIGNMENT_CENTER,[MINT,Color("ff806c"),Color("98cbff")][i]))
	pins.append(caption(compass,"",13,0,64,258,24,HORIZONTAL_ALIGNMENT_CENTER,GOLD))
	var leave:=button(hud,"↪  Kamptan çık",-144,20,124,32,Control.PRESET_TOP_RIGHT)
	leave.pressed.connect(func(): get_node("../NetworkManager").leave_camp.call_deferred())
	mimic_button=button(hud,"[F10] Taklitçi",-144,129,124,30,Control.PRESET_TOP_RIGHT)
	mimic_button.hide()
	mimic_button.pressed.connect(func():
		var lab=$"../NetworkManager".mimic_lab
		if lab.running: lab.close()
		else: lab.start())
	var status_bar:=plate("Practice",-188,59,168,30,Control.PRESET_TOP_RIGHT)
	practice_label=caption(status_bar,"",12,0,0,168,30,HORIZONTAL_ALIGNMENT_CENTER,MINT)
	camp_label=caption(hud,"",12,0,0,214,30,HORIZONTAL_ALIGNMENT_RIGHT,GOLD)
	camp_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	camp_label.position=Vector2(hud.size.x-234,hud.size.y-307)
	camp_label.hide()
	var card:=plate("Vitals",-209,-274,191,258,Control.PRESET_BOTTOM_RIGHT)
	career_label=caption(card,"",11,5,220,181,22,HORIZONTAL_ALIGNMENT_CENTER,GOLD)
	career_bar=ProgressBar.new()
	career_bar.show_percentage=false
	career_bar.add_theme_stylebox_override("background",skin(EDGE))
	career_bar.add_theme_stylebox_override("fill",skin(GOLD))
	place(career_bar,card,12,244,167,5)
	var colors:=[Color("ff675f"),Color("ffbb60"),Color("64bdf5"),Color("72e39f"),Color("ff974d")]
	for i in 5:
		var key:String=["hp","food","water","stamina","heat"][i]
		var y:=7+i*28
		place(Icon.new(key,colors[i]),card,10,y+3,16,16)
		caption(card,["Can","Tokluk","Su","Güç","Isı"][i],12,33,y,79,16)
		levels[key]=caption(card,"",11,107,y,71,16,HORIZONTAL_ALIGNMENT_RIGHT,Color("c4d3ce"))
		var bar:=ProgressBar.new()
		bar.show_percentage=false
		bar.add_theme_stylebox_override("background",skin(Color("e3ffff28"),Color.TRANSPARENT,2))
		var fill:=skin(colors[i],Color.TRANSPARENT,2)
		fill.set_border_width_all(0)
		bar.add_theme_stylebox_override("fill",fill)
		place(bar,card,33,y+17,145,4)
		bars[key]=bar
	var rule:=ColorRect.new()
	rule.color=EDGE
	place(rule,card,11,146,169,1)
	bag=caption(card,"",11,2,148,187,24,HORIZONTAL_ALIGNMENT_CENTER,Color("efcf96"))
	supplies=caption(card,"",11,2,170,187,51,HORIZONTAL_ALIGNMENT_CENTER,MINT)
	var dock:=plate("Hotbar",-265,-68,530,52,Control.PRESET_CENTER_BOTTOM)
	var widths:=[110,126,91,90,81]
	hot=skin(Color("9a6b324f"),GOLD,5)
	hot.set_border_width_all(2)
	idle=skin(Color("cfede50e"),Color("d2f8f22b"),5)
	var left:=6
	for i in 5:
		var w:int=widths[i]
		var slot:=button(dock,"",left,6,w,40)
		slot.name="Slot"+str(i+1)
		slot.pressed.connect(activate_slot.bind(i+1))
		slot_keys.append(caption(slot,"["+str(i+1)+"]",9,4,0,21,14,HORIZONTAL_ALIGNMENT_LEFT,Color("bdcdc8")))
		var icon:Control=Art.new(SLOT_KEYS[i]) if i!=4 else Icon.new("heat",Color("ff8c45"))
		place(icon,slot,12 if i!=4 else 16,9 if i!=4 else 12,27 if i!=4 else 19,27 if i!=4 else 19)
		slot_text.append(caption(slot,SLOT_NAMES[i],13,40,1,w-42,39))
		var meter:=ColorRect.new()
		meter.color=GOLD if i==3 else MINT
		place(meter,slot,4,35,0,3)
		meters.append(meter)
		slot_buttons.append(slot)
		left+=w+5
	place(Icon.new("cross",Color.WHITE),hud,-10,-10,20,20,Control.PRESET_CENTER)
	hint=Label.new()
	hint.add_theme_font_size_override("font_size",15)
	hint.add_theme_color_override("font_color",GOLD)
	hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	hint.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	place(hint,hud,-232,26,464,58,Control.PRESET_CENTER)
	reel_meter.max_value=1.
	reel_meter.step=.001
	reel_meter.show_percentage=false
	reel_meter.add_theme_stylebox_override("background",skin(Color("101d22e8")))
	reel_meter.add_theme_stylebox_override("fill",skin(MINT))
	place(reel_meter,hud,-122,76,244,5,Control.PRESET_CENTER)
	reel_meter.hide()
	help_panel=plate("Controls",18,-414,277,345,Control.PRESET_BOTTOM_LEFT)
	caption(help_panel,"TEMEL KONTROLLER",14,16,9,230,22,HORIZONTAL_ALIGNMENT_LEFT,GOLD)
	var actions:=[
		["B / F4","İnşa menüsü"],["Sağ tık","Savun / İşlemler"],["Sol tık","Vur / Yerleştir"],
		["E","Kullan · Tut → Menü"],["Tab","Zanaat"],["WASD / Shift","Yürü / Koş"],
		["Boşluk / Ctrl","Zıpla / Eğil"],["1 · 2 · 3","Yiyecek / Su"],["4 / X","Alet / Yay"],
		["L / P","Harita / Günlük"],["Orta tuş","Takıma işaret koy"],["F2","Ayarlar"],["Esc","İptal / Fareyi bırak"]]
	for i in actions.size():
		help_keys.append(caption(help_panel,actions[i][0],12,16,35+i*22,105,20,HORIZONTAL_ALIGNMENT_LEFT,MINT))
		caption(help_panel,actions[i][1],12,120,35+i*22,152,20)
	help_panel.hide()
	setup_journal()
	var help:=button(hud,"[H]  Kontroller",18,-49,118,33,Control.PRESET_BOTTOM_LEFT)
	controls_button=help
	help.pressed.connect(func(): help_panel.visible=not help_panel.visible)
	build_button=button(hud,"[B]  İnşa",144,-49,98,33,Control.PRESET_BOTTOM_LEFT)
	build_button.pressed.connect(open_build)
	actions_button=button(hud,"Sağ tık   İşlemler",18,-89,224,33,Control.PRESET_BOTTOM_LEFT)
	actions_button.pressed.connect(open_build.bind(true))


func activate_slot(index:int):
	var p=get_node("../NetworkManager").session.get_local_player()
	if is_instance_valid(p) and not crafting.visible:
		p.use_slot(index)

var journal:Panel
var log_rows:=[]
var log_title:Label
var log_text:Label
var log_nav:Label
var log_count:Label
var log_hint:Label
var log_tag:Label
var log_index:=0
var choice:=1
var confirm:=0.
var log_tick:=0.
var outcome_pending:=false

func setup_journal():
	log_tag=caption(hud,"[P]  Saha günlüğü",13,19,108,207,28,HORIZONTAL_ALIGNMENT_CENTER,GOLD)
	log_tag.add_theme_stylebox_override("normal",skin(GLASS))
	journal=plate("FieldJournal",-345,-199,690,398,Control.PRESET_CENTER)
	journal.z_index=6
	journal.add_theme_stylebox_override("panel",skin(Color("101e21fa"),Color("57716c"),12))
	caption(journal,"KÖZ    /    SAHA GÜNLÜĞÜ",13,24,13,310,23,HORIZONTAL_ALIGNMENT_LEFT,MINT)
	caption(journal,"Beşinci Ses",29,23,34,390,46)
	log_count=caption(journal,"",14,390,27,274,34,HORIZONTAL_ALIGNMENT_RIGHT,GOLD)
	for j in 6:
		log_rows.append(caption(journal,"",14,22,90+j*42,257,37))
	var page:=Panel.new()
	page.add_theme_stylebox_override("panel",skin(Color("1d3033"),Color("36504c")))
	place(page,journal,294,89,372,249)
	log_title=caption(page,"",20,18,12,336,34,HORIZONTAL_ALIGNMENT_LEFT,GOLD)
	log_text=caption(page,"",15,18,51,336,146)
	log_text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	log_text.vertical_alignment=VERTICAL_ALIGNMENT_TOP
	log_nav=caption(page,"",14,18,194,336,48,HORIZONTAL_ALIGNMENT_LEFT,MINT)
	log_nav.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	log_hint=caption(journal,"",14,24,347,645,33,HORIZONTAL_ALIGNMENT_CENTER,MINT)
	journal.hide()

var finale_left:=0.

func show_outcome(result:int):
	journal.hide()
	help_panel.hide()
	omen("Verici kapatıldı." if result==2 else "Kuzeye bak. Helikopter yaklaşıyor.")
	finale_left=4.5 if result==2 else 13.
	outcome_pending=true
	confirm=0.
	log_tick=0.

func journal_key(event:InputEvent)->bool:
	var game=$"../NetworkManager"
	if not game.running or not hud.visible or settings.visible or hud.get_node("TrailMap").visible: return false
	var code:int=prefs.binds.code(event)
	var raw:int=prefs.binds.from_event(event)
	var actor=game.session.get_local_player()
	if code==KEY_P:
		outcome_pending=false
		if not journal.visible:
			help_panel.hide()
			actor.builder.choose("")
			var target:String=game.objective()
			log_index=5 if target=="" else game.RECORDS.keys().find(target)
			if log_index<0: log_index=2
			choice=game.ballots.get(multiplayer.get_unique_id(),1)
		journal.visible=not journal.visible
		confirm=0.
		log_tick=0.
		return true
	if not journal.visible: return false
	log_tick=0.
	if code in [KEY_ESCAPE,KEY_H,KEY_TAB,KEY_I,KEY_Z,KEY_F2,KEY_F4,KEY_L]:
		journal.hide()
		return code==KEY_ESCAPE
	if raw in [KEY_UP,KEY_DOWN]:
		log_index=posmod(log_index+(1 if raw==KEY_DOWN else -1),6)
		confirm=0.
		return true
	if log_index!=5 or game.ending!=0 or game.objective()!="": return false
	if raw in [KEY_LEFT,KEY_RIGHT]:
		choice=1+posmod(choice-1+(1 if raw==KEY_RIGHT else -1),3)
		confirm=0.
		return true
	if code in [KEY_ENTER,KEY_KP_ENTER]:
		if choice==3 and "R865" not in game.gone: return true
		if game.assembly!=game.players.get_child_count(): return true
		if confirm<=0.: confirm=3.
		else:
			confirm=0.
			game.submit(actor.position,actor.rotation.y,"final/"+str(choice),false)
		return true
	return false

func update_journal(game,dt:float):
	confirm=maxf(0.,confirm-dt)
	var hidden_ui:bool=crafting.visible or settings.visible or hud.get_node("TrailMap").visible or catalog.visible or help_panel.visible
	if hidden_ui:
		journal.hide()
		log_tag.hide()
		return
	if outcome_pending:
		finale_left-=dt
	if outcome_pending and finale_left<=0.:
		outcome_pending=false
		log_index=5
		journal.show()
	log_tag.visible=not journal.visible
	log_tick-=dt
	if log_tick>0.: return
	log_tick=.16
	var target:String=game.objective()
	var actor=game.session.get_local_player()
	var location:Vector3=game.destination(target)
	var guide:=direction(actor,location,"mission")
	log_tag.text="["+prefs.binds.key("journal")+"]  "+("Sonsöz" if game.ending else ("Pist  " if target=="" else "Görev  ")+guide)
	if not journal.visible: return
	var count:=0
	for j in 6:
		var row:Label=log_rows[j]
		var key:String=game.RECORDS.keys()[j] if j<5 else ""
		var done:bool=key in game.gone if j<5 else game.ending>0
		if done and j<5: count+=1
		var title:String=game.RECORDS[key][0] if j<5 else "Son karar"
		if j==4: title+="  •  Ek"
		row.text="   "+("✓   " if done else "0%d   "%[j+1])+title
		row.add_theme_color_override("font_color",GOLD if j==log_index else (MINT if done else Color("c7d2d2")))
		row.add_theme_stylebox_override("normal",skin(Color("43392b"),GOLD) if j==log_index else skin(Color("19292b"),Color.TRANSPARENT))
	log_count.text="%d / 5   KAYIT     •     ORTAK"%count
	log_hint.text="↑ ↓   Kayıt seç          %s   Harita          %s   Kapat"%[prefs.binds.key("map"),prefs.binds.key("journal")]
	if log_index<5:
		var key:String=game.RECORDS.keys()[log_index]
		var entry:Array=game.RECORDS[key]
		var known:bool=key in game.gone
		var zone:String=game.forest.ZONE_CACHES[int(key.substr(1))][0]
		var aim:=key
		for lock in game.forest.LOCKS.get(key,[]):
			if lock not in game.gone:
				aim=lock
				break
		log_title.text=entry[1] if known else game.forest.valley.title(zone)
		log_text.text=entry[2] if known else ["Telsiz sustu. Radyo Kulesi’ndeki sandıktan son çağrıyı al.","Yeraltı Tesisi’ne gir. Araştırmacıların bıraktığı belgeleri bul.","Sığınak 11’de kuzey ve güney sandıklarını aç. Ardından merkezden ana kaydı al.","Helikopter Alanı’nda yakıt sandığını bul. Pistte karar vermek için dört ana kayıt gerekiyor.","İsteğe bağlı görev. Kristal Geçidi’nde iki yan sandığı ve merkez sandığını açarak üçüncü finali çöz."][log_index]
		log_nav.text="Arşivlendi   •   "+game.forest.valley.title(zone) if known else (prefs.binds.prompt("[E]  Sandık   ")+direction(actor,game.destination(aim),"journal")+"   "+game.lock_hint(key))
		return
	if game.ending>0:
		var ending:Array=game.FINALS[game.ending-1]
		log_title.text=ending[1]
		log_text.text=game.story.ENDINGS[game.ending-1] if game.story.hp==0 else ending[2]
		log_nav.text=["Kamp açık. Keşfe devam edebilirsin.","Kule sustu. Artık telsiz taklidi yok.","Filtre aktif. Taklitçi kampı sabote edemez."][game.ending-1]
		return
	if target!="":
		log_title.text="Eksik kayıtlar"
		log_text.text="Kule, tesis, sığınak ve pist kayıtlarını toplayın.\nKÖK • "+game.story.chapter(game)
		log_nav.text="Sıradaki sandık   "+guide
		return
	var total:int=game.players.get_child_count()
	var votes:Array=game.ballots.values()
	log_title.text="Pistte karar   •   %d/%d kişi"%[game.assembly,total]
	log_text.text=""
	for j in 3:
		var title:String=game.FINALS[j][0] if j!=2 or "R865" in game.gone else "Kilitli  /  Kristal Geçidi"
		log_text.text+=("▶   " if j+1==choice else "      ")+title+"    (%d)\n\n"%votes.count(j+1)
	log_nav.text="Pist merkezine 10 m yaklaşın. Herkes ayakta olmalı. Keşif modunu kapatın.  "+guide
	if game.assembly==total:
		log_nav.text="Herkes oy verince salt çoğunluk kazanır. Eşitlikte oyunu değiştirebilirsin."
		if game.ballots.has(multiplayer.get_unique_id()):
			log_nav.text="Verdiğin oy  •  "+game.FINALS[game.ballots[multiplayer.get_unique_id()]-1][0]+"\n"+("Çoğunluk yok. Oyunu değiştirebilirsin." if votes.size()==total else "Diğer oyuncular bekleniyor.")
		if choice==3 and "R865" not in game.gone:
			log_nav.text="Ters faz kaydı gerekli. Kristal Geçidi’ndeki merkez sandığını aç."
		elif confirm>0.: log_nav.text="Bu karar kalıcı. Onaylamak için tekrar Enter."
	log_hint.text="↑ ↓   Kayıt       ← →   Karar       Enter   Oy ver       %s   Kapat"%prefs.binds.key("journal")
