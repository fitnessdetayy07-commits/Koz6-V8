extends ColorRect

const Plans=preload("res://scripts/build_system.gd")
const GROUPS=[
	["base","panel","door","window","stairs","loft","rail","roof"],
	["fire","tent","chest","bench","wall","spikes","atv","snare"],
	["rainbarrel","rack","generator","lamp","monitor","cctv","fuse","battery","sensor","shock"]
]
const NOTES={
	"fire":"Yemek pişir ve ısın",
	"tent":"Önce ateş kur. Kalas varsa 2 odun yeter.",
	"chest":"Malzemelerini sakla",
	"bench":"Kampa en fazla 7 m uzaklıkta kur",
	"wall":"Temelsiz savunma duvarı",
	"spikes":"Kamp çevresine kur"
}
var ui
var actor
var focus_object
var card:Panel
var grid:Control
var tabs:Array[Button]=[]
var page:=0
var stock:Label
var guide:Label
var footer:Label
var roster:Button
var progress_button:Button
var detail:=""
const Growth=preload("res://scripts/growth.gd")
var previous:=""
var last_stock:=[]
var last_page:=0

func setup(owner_ui):
	ui=owner_ui
	name="BuildMenu"
	color=Color("050e12b5")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card=Panel.new()
	ui.place(card,self,-409,-291,818,582,Control.PRESET_CENTER)
	card.add_theme_stylebox_override("panel",ui.skin(Color("0e1e20fc"),Color("557068"),14))
	ui.caption(card,"ÜS İNŞASI",26,26,17,228,40,HORIZONTAL_ALIGNMENT_LEFT,ui.GOLD)
	stock=ui.caption(card,"",16,240,18,417,38,HORIZONTAL_ALIGNMENT_RIGHT,ui.MINT)
	ui.button(card,"Kapat   Esc",682,19,110,35).pressed.connect(close)
	for title in ["Yapı","Kamp","Donanım","İşlemler","Karakter"]:
		var i:=tabs.size()
		var b:Button=ui.button(card,title,26+154*i,72,149,42)
		b.add_theme_font_size_override("font_size",16)
		b.pressed.connect(select_page.bind(i))
		tabs.append(b)
	guide=ui.caption(card,"",16,26,121,765,38,HORIZONTAL_ALIGNMENT_LEFT,ui.MINT)
	grid=Control.new()
	ui.place(grid,card,26,167,766,356)
	progress_button=ui.button(card,"Gelişim",479,526,128,35)
	progress_button.pressed.connect(show_skills)
	roster=ui.button(card,"Karakter seç",615,526,175,35)
	roster.pressed.connect(func():
		if detail=="skills": show_tree()
		else: show_roster())
	footer=ui.caption(card,"",15,26,526,760,37,HORIZONTAL_ALIGNMENT_LEFT,ui.GOLD)
	hide()

func open(p,actions:bool):
	if visible or p.is_downed or not p.movement_enabled: return
	actor=p
	actor.ray.force_raycast_update()
	focus_object=actor.ray.get_collider()
	previous=actor.builder.mode
	actor.attack=false
	actor.set_movement_enabled(false)
	ui.help_panel.hide()
	ui.catalog.hide()
	ui.journal.hide()
	show()
	card.pivot_offset=card.size*.5
	card.scale=Vector2.ONE*minf(1.,minf((size.x-20.)/818.,(size.y-20.)/582.))
	var index:=last_page
	for i in GROUPS.size():
		if previous in GROUPS[i]: index=i
	select_page(3 if actions else index)

func close():
	if not visible: return
	hide()
	if is_instance_valid(focus_object) and focus_object.tree_exiting.is_connected(close):
		focus_object.tree_exiting.disconnect(close)
	if is_instance_valid(actor) and actor.game.running and ui.hud.visible:
		actor.set_movement_enabled(true)
	actor=null
	focus_object=null

func _process(_dt):
	if not visible: return
	if not is_instance_valid(actor) or not actor.game.running or not ui.hud.visible or actor.is_downed:
		close()
		return
	if page==3 and focus_object!=null and (not is_instance_valid(focus_object) or not focus_object.is_inside_tree()):
		close()
		return
	var d:Dictionary=actor.game.stats.get(actor.multiplayer.get_unique_id(),{})
	if detail!="": return
	if not d.is_empty() and [d.wood,d.stone,d.plank]!=last_stock:
		select_page(page)

func select_page(index:int):
	detail=""
	roster.text="Karakter seç"
	page=index
	progress_button.visible=page==4
	roster.visible=page==4
	if page<3: last_page=page
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	for i in tabs.size():
		var active:=i==page
		tabs[i].add_theme_stylebox_override("normal",ui.skin(Color("75532a") if active else Color("192f30"),ui.GOLD if active else ui.EDGE))
	var d:Dictionary=actor.game.stats[actor.multiplayer.get_unique_id()]
	last_stock=[d.wood,d.stone,d.plank]
	stock.text="%d odun     %d taş     %d kalas"%last_stock
	guide.text=["Önce temel kur. Duvarı kenara, üst katı temel üzerine yerleştir.","Kamp için önce ateş, ardından çadır kur.","Donanımı düz zemine veya döşeme üzerine yerleştir.","Nişangâhındaki nesneye göre işlem seç.","Aletler, av ve kişisel bakım"][page]
	var keys=ui.prefs.binds
	footer.text="Parça seçip önizle.   %s   Kur      %s   İptal      %s   Menü"%[keys.key("attack"),keys.key("cancel_build"),keys.key("build_shelter")] if page<3 else "Bir işlem seç.   %s veya Esc ile kapat."%keys.key("cancel_build")
	if d.get("unlimited",false) and page<3:
		stock.text="∞   Sınırsız malzeme"
		if page==1: guide.text="Test kampında çadır ve tezgâh için önce ateş kurman gerekmez."
	if page==4:
		var hero:int=d.get("hero",0)
		guide.text="%s  ·  Sv.%d  |  %s"%[Growth.NAMES[hero],d.get("rank",1),Growth.TRAITS[hero]]
		footer.text="Can %d    Güç %d    Taşıma %d kg"%[d.get("max_hp",100),d.get("max_stamina",100),350+d.get("bonus_kg",0)]
	if page<3:
		for kind in GROUPS[page]: plan(kind,d)
	elif page==3: actions(d)
	else:
		for entry in [["Balta tamir et","repair_axe"],["Kazma tamir et","repair_pick"],["Baltayı yükselt","upgrade_axe"],["Düdük çal","whistle"],["Yarayı temizle","wash"],["Olta kullan","angle"],["Yanmış eti ye","eat/burnt"],["Aleti incele","inspect"]]:
			action(entry[0],entry[1],"",false)

func tile(title:String,info:String,meta:String,warning:=false)->Button:
	var i:=grid.get_child_count()
	var b:Button=ui.button(grid,"",389*(i%2),(71 if page==2 or detail=="skills" else 90)*floori(i*.5),377,67 if page==2 or detail=="skills" else 82)
	b.focus_mode=Control.FOCUS_ALL
	b.add_theme_stylebox_override("normal",ui.skin(Color("1b3131"),Color("3b5652")))
	ui.caption(b,title,17,52 if page<3 else 16,6,205,32)
	ui.caption(b,meta,13,184,7,178,31,HORIZONTAL_ALIGNMENT_RIGHT,Color("ffac93") if warning else ui.GOLD)
	ui.caption(b,info,14,16,33 if page==2 or detail=="skills" else 40,353,30,HORIZONTAL_ALIGNMENT_LEFT,Color("ffac93") if warning else ui.MINT)
	return b

func plan(kind:String,d:Dictionary):
	var spec:Array=Plans.PARTS.get(kind,[])
	if spec.is_empty():
		var wood:int=Plans.COST.get(kind,3 if kind=="fire" else (2 if d.plank>0 else 5))
		spec=[Plans.LABELS.get(kind,"Çadır" if kind=="tent" else "Kamp ateşi"),wood,2 if kind=="fire" else 0,NOTES[kind]]
	var cost:="%d odun"%spec[1]
	if spec[2]>0: cost+=" + %d taş"%spec[2]
	if kind=="tent" and d.plank>0: cost+=" + 1 kalas"
	var missing:=PackedStringArray()
	if d.wood<spec[1]: missing.append("%d odun"%(spec[1]-d.wood))
	if d.stone<spec[2]: missing.append("%d taş"%(spec[2]-d.stone))
	var info:String=spec[3] if missing.is_empty() else "Eksik   "+" + ".join(missing)
	if d.get("unlimited",false):
		cost="Ücretsiz"
		if kind=="tent": info="Dinlenme ve doğuş noktası"
		if kind=="bench": info="İleri seviye tezgâh"
	var b:=tile(spec[0],info,cost,not missing.is_empty())
	b.name=kind
	b.draw.connect(draw_plan.bind(b,kind))
	if previous==kind: b.add_theme_stylebox_override("normal",ui.skin(Color("354434"),ui.GOLD))
	b.pressed.connect(choose.bind(kind))

# Small plan glyphs are drawn directly into each button.
const GLYPHS:={
	"atv":[[2,20,2,13,8,13,12,8,20,8,24,14,27,14,27,20,2,20],[5,20,5,24,10,24,10,20],[18,20,18,24,23,24,23,20]],
	"snare":[[3,8,7,14,11,8,15,14,19,8,23,14,27,8,24,22,6,22,3,8]],
	"shock":[[4,4,4,24],[24,4,24,24],[4,11,24,11],[4,18,24,18],[16,4,11,13,17,13,12,24]],
	"sensor":[[14,13,14,25],[6,4,22,4,22,13,6,13,6,4],[8,25,20,25]],

	"base":[[1,12,14,5,27,12,14,19,1,12,1,17,14,24,27,17,27,12],[14,19,14,24]],
	"panel":[[2,5,26,5,26,24,2,24,2,5],[2,11,26,11],[2,17,26,17]],
	"door":[[4,25,4,3,24,3,24,25],[8,25,8,7,20,7,20,25],[16,16,18,16]],
	"window":[[3,4,25,4,25,24,3,24,3,4],[3,14,25,14],[14,4,14,24]],
	"stairs":[[1,25,1,19,9,19,9,12,17,12,17,5,26,5,26,25,1,25]],
	"loft":[[1,5,27,5,27,9,1,9,1,5],[5,9,5,25],[23,9,23,25],[5,18,13,9]],
	"rail":[[4,25,4,4],[14,25,14,4],[24,25,24,4],[1,8,27,8],[1,19,27,19]],
	"roof":[[1,16,14,4,27,16],[6,12,6,23,22,23,22,12]],
	"fire":[[4,26,24,20],[4,20,24,26],[10,18,7,12,11,4,14,11,20,6,21,13,17,18]],
	"tent":[[1,24,14,4,27,24,1,24],[9,24,14,14,19,24]],
	"chest":[[2,6,26,6,26,24,2,24,2,6],[2,12,26,12],[12,12,12,17,16,17,16,12]],
	"bench":[[2,10,26,10,26,14,2,14,2,10],[6,14,6,25],[22,14,22,25],[6,20,22,20]],
	"wall":[[2,24,2,4,26,4,26,24],[8,4,8,24],[14,4,14,24],[20,4,20,24]],
	"spikes":[[2,24,6,5,10,24,14,5,18,24,22,5,26,24],[1,18,27,18]],
	"rainbarrel":[[4,5,24,5,22,25,6,25,4,5],[5,10,23,10],[6,20,22,20]],
	"rack":[[3,25,3,4,25,4,25,25],[10,4,10,16],[18,4,18,19]],
	"generator":[[1,6,27,6,27,23,1,23,1,6],[16,9,11,15,17,15,13,20]],
	"cctv":[[2,6,19,6,19,19,2,19,2,6],[19,11,26,7,26,18,19,14],[10,19,10,25,17,25]],
	"monitor":[[2,4,26,4,26,21,2,21,2,4],[14,21,14,26],[8,26,20,26]],
	"battery":[[3,7,24,7,24,22,3,22,3,7],[10,11,10,18],[7,14,13,14],[16,14,21,14]],
	"fuse":[[4,3,23,3,23,25,4,25,4,3],[16,6,10,15,17,15,11,22]],
	"lamp":[[6,26,6,4,21,4,21,9],[15,17,19,9,23,9,27,17,15,17],[21,21,21,24]]
}

func draw_plan(b:Button,kind:String):
	for stroke in GLYPHS[kind]:
		var points:=PackedVector2Array()
		for j in range(0,stroke.size(),2):
			points.append(Vector2(13+stroke[j],8+stroke[j+1]))
		b.draw_polyline(points,ui.GOLD,1.8,true)

func choose(kind:String):
	if not visible or actor.is_downed: return
	var p=actor
	close()
	p.builder.choose(kind)

func action(title:String,command:String,info:="",targeted:=true):
	var b:=tile(title,info,"Seç" if command!="salvage" else "İki kez onayla")
	b.pressed.connect(execute.bind(command,targeted))

func actions(d:Dictionary):
	var obj=focus_object
	if is_instance_valid(obj) and obj.get_meta("action","")=="cook":
		var fire=obj.get_parent()
		guide.text="Kamp ateşi   •   "+("%d sn kaldı"%ceili(fire.state.left) if fire.state.left>0 else "Söndü")
		var choice:bool=d.get("unlimited",false) and fire.stage()==0 and fire.heat()>0
		if choice: action("Et koy","test_meat","Izgarada çiğ et pişir")
		action(["Alabalık koy" if choice else "Yemek koy","Çiğ al","Pişmiş al","Yanmış al"][fire.stage()],"cook","Pişirme durumuna göre al veya bırak")
		action("Kuru dal","wood","Hızlı yanar   ·   %d adet"%d.wood)
		action("Yaş odun","wet","Yoğun duman   ·   %d adet"%d.wet)
		action("Reçineli odun","resin","Güçlü ısı   ·   %d adet"%d.resin)
		action("Taş ısıt","stone","Düz taş gerekir")
		if not choice: action("Kül topla","ash","Ateş söndükten sonra")
		action("Yakıt ekle","fuel","Saha çantasından   ·   +90 sn")
		if not fire.state.get("covered",false): action("Sundurma kur","canopy","3 odun")
	elif is_instance_valid(obj) and obj.has_meta("structure"):
		var kind:String=obj.structure_type
		guide.text="%s   •   %d / %d can"%[Plans.PARTS.get(kind,[Plans.LABELS.get(kind,"Çadır")])[0],obj.state.hp,obj.state.max_hp]
		if kind=="tent":
			action("Dinlen","rest")
			action("Yatak taşı","bed","Taşı bırak veya geri al")
			action("Bahçe","garden","Gübrele veya hasat et")
		if kind=="atv": action("Yakıt doldur","refill","1 yakıt veya 1 reçineli odun")
		if kind=="bench" and obj.state.hp>0:
			tile("Üretim masası","6 m içindeki bağlı sandıkları kullan","Aç").pressed.connect(open_workshop)
		if kind=="chest" and obj.state.hp>0:
			action("Üretime kapat" if obj.state.get("shared",false) else "Üretime bağla","share","6 m içindeki tezgâhlar · Ekip erişimi")
		if kind in ["chest","atv"]:
			action("Aynılarını aktar","stack")
			action("Birer tane koy","deposit")
			action("Hepsini al","withdraw")
		if kind in ["door","rainbarrel","rack","generator"]:
			action({"door":"Kapıyı kapat" if obj.state.get("open",false) else "Kapıyı aç","rainbarrel":"Su al","rack":"Et as veya al","generator":"Yakıt ekle"}[kind],"operate")
		if obj.state.hp<obj.state.max_hp: action("Tamir et","repair","1 odun")
		if kind in Plans.EDGES or kind in ["wall","tent"]:
			var index:int=obj.TIERS.find(obj.state.tier)
			if index>=0 and index<obj.COSTS.size():
				var price:Array=obj.COSTS[index]
				action("Güçlendir","upgrade","%d %s"%[price[1],price[2]])
		if kind in Plans.PARTS: action("Parçayı sök","salvage","Maliyetin yarısı iade edilir")
		if grid.get_child_count()==0: guide.text+="   •   Bakım gerekmiyor"
	else:
		guide.text="Ateşe, çadıra, sandığa veya bir yapıya bakıp sağ tıkla."
		action("Aleti incele","inspect","Eldeki aleti göster",false)
		action("Düdük çal","whistle","Takımına seslen",false)
		action("Olta kullan","angle","Su kenarında kullan",false)
		action("Yarayı temizle","wash","1 kül ve 1 su",false)

func open_workshop():
	if not is_instance_valid(actor): return
	close()
	ui.workshop()

func execute(command:String,targeted:bool):
	if not visible or not is_instance_valid(actor) or actor.is_downed: return
	var p=actor
	var obj=focus_object
	if targeted:
		p.ray.force_raycast_update()
		if not is_instance_valid(obj) or obj!=p.ray.get_collider():
			close()
			return
		if obj.get_meta("action","")=="cook": command+="/"+str(obj.get_parent().get_index())
		elif command in ["rest","bed","garden"]: command+="/"+str(obj.get_index())
		else: command=p.structure_key(obj,command)
	if command.begins_with("salvage/"):
		var reason:=Plans.can_remove(p.game,obj)
		if reason!="":
			footer.text=reason
			return
		if not obj.tree_exiting.is_connected(close): obj.tree_exiting.connect(close,CONNECT_ONE_SHOT)
		p.game.submit(p.position,p.rotation.y,command,false)
		footer.text="Sökmeyi onaylamak için 2 saniye içinde aynı düğmeye tekrar bas."
		return
	close()
	if command=="inspect": p.hands.inspect()
	else: p.game.submit(p.position,p.rotation.y,command,false)

func show_roster():
	detail="roster"
	for tile_node in grid.get_children():
		grid.remove_child(tile_node)
		tile_node.queue_free()
	roster.hide()
	guide.text="Takımdaki her karakteri bir kişi seçebilir."
	footer.text="İlk deneyimden sonra seçim sabitlenir. Sınırsız testte değiştirilebilir."
	for i in 4: action(Growth.NAMES[i],"hero/"+str(i),Growth.TRAITS[i],false)
	var profile:Dictionary=actor.game.stats[actor.multiplayer.get_unique_id()]
	if profile.get("unlimited",false):
		action("Test · Bir seviye yüksel","test_rank","Yalnızca sınırsız test kampında",false)

func clear_detail(section:String):
	detail=section
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	roster.hide()
	progress_button.hide()

func show_skills():
	clear_detail("skills")
	var d:Dictionary=actor.game.stats[actor.multiplayer.get_unique_id()]
	guide.text="Meslekler ve beden    •    Değerler 100. ustalıktaki toplam etkiyi gösterir."
	for key in Growth.SKILLS:
		var row:Array=Growth.SKILLS[key]
		var value:int=d.get("skills",{}).get(key,0)
		var b:=tile(row[0],row[1],"%d / 100"%value)
		b.mouse_filter=Control.MOUSE_FILTER_IGNORE
		var line:=ColorRect.new()
		line.color=ui.MINT
		ui.place(line,b,12,62,3.5*value,2)
	footer.text="Her 5 seviyede 1 puan   •   Kalan %d"%Growth.available(d)
	roster.show()
	roster.text="Yetenek ağacı"

func show_tree():
	clear_detail("tree")
	var d:Dictionary=actor.game.stats[actor.multiplayer.get_unique_id()]
	guide.text="Yetenek ağacı    •    %d puan   •   Her dal sırayla açılır. Seçim kalıcıdır."%Growth.available(d)
	for i in 4:
		var depth:=Growth.tier(d,i)
		var branch:Array=Growth.TREE[i]
		var b:=tile(Growth.PATHS[i],"%s  →  %s  →  %s"%[branch[0][0],branch[1][0],branch[2][0]],"%d / 3"%depth)
		b.pressed.connect(show_branch.bind(i))
	footer.text="Etkileri incelemek ve puan harcamak için bir dal seç."
	var back:=tile("Mesleklere dön","Kişisel ilerlemeni görüntüle","Geri")
	back.pressed.connect(show_skills)
	if d.get("unlimited",false):
		action("Kuşatma testi","test_raid","Geceye geç · 4 sn hazırlık · Üs gerekli",false)

	var active:String=d.get("strain","none")
	var story=actor.game.story
	tile("Mutasyonlar · KÖK",story.chapter(actor.game),story.TRAITS[active][0] if active in story.TRAITS else "İncele").pressed.connect(show_mutations)

func show_mutations():
	clear_detail("mutation")
	var game=actor.game
	var story=game.story
	var d:Dictionary=game.stats[actor.multiplayer.get_unique_id()]
	var active:String=d.get("strain","none")
	var wait:=0 if d.get("unlimited",false) else ceili(d.get("strain_wait",0.))
	guide.text=story.chapter(game)
	for key in story.TRAITS:
		var row:Array=story.TRAITS[key]
		var b:=tile(row[0],row[1],("Etkin · " if active==key else "")+"%d%%"%d.get("adapt_"+key,0.))
		b.disabled=active==key or not story.unlocked(game) or wait>0
		b.pressed.connect(execute.bind("strain/"+key,false))
	var off:=tile("Baskıla","Kazanılan uyum korunur.","Kapat")
	off.disabled=active=="none" or wait>0
	off.pressed.connect(execute.bind("strain/none",false))
	tile("Yetenek ağacı","Mesleklere dön","Geri").pressed.connect(show_tree)
	if d.get("unlimited",false): action("KÖK testi","root_test","Tesis içine git · F3 keşfini kapat",false)
	footer.text="Soğukta, koşarken veya ısırıldığında etkin özellik gelişir. Tek seçim · 30 sn bekleme."
	if wait>0: footer.text="%d sn sonra yeniden açarak seçim yapabilirsin."%wait

func show_branch(i:int):
	clear_detail("branch")
	var d:Dictionary=actor.game.stats[actor.multiplayer.get_unique_id()]
	var depth:=Growth.tier(d,i)
	guide.text="%s   •   %d puan   •   Açılabilir yeteneğe basarak 1 puan harca."%[Growth.PATHS[i],Growth.available(d)]
	for j in 3:
		var node:Array=Growth.TREE[i][j]
		var enabled:=j==depth and Growth.available(d)>0
		var b:=tile("%d. %s"%[j+1,node[0]],node[1],"Öğrenildi" if j<depth else "1 puan · Öğren" if enabled else "Kilitli")
		b.disabled=not enabled
		if enabled: b.pressed.connect(execute.bind("learn/%d/%d"%[i,j+1],false))
	tile("Ağaca dön","Diğer dalları incele","Geri").pressed.connect(show_tree)
	footer.text="Seçim karakter kaydına işlenir."
