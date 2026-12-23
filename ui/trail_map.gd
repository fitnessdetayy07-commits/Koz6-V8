extends Control
var game
var chart:ImageTexture
var last_seed=null
var elapsed:=0.
var interactive:=false
const SPAN := preload("res://scripts/game_manager.gd").MAP_SIZE

func exploring() -> bool:
	return game.running and game.stats.get(multiplayer.get_unique_id(),{}).get("explore",false)

func destinations() -> Array:
	var valley=game.forest.valley
	var locations:=[[Vector3.ZERO,"Ana kamp"],[valley.wreck,"Kaza alanı"],[valley.lodge,"Ormancı kulübesi"]]
	for key in valley.ZONES: locations.append([valley.zones[key],valley.ZONES[key]])
	return locations

func close_chart():
	hide()
	if interactive and game.running and not game.ui.settings.visible and not game.ui.crafting.visible:
		game.session.get_local_player().set_movement_enabled(true)
	interactive=false

func jump_to(point:Vector2):
	close_chart()
	get_viewport().set_input_as_handled()
	game.travel(point)

func map_width() -> float:
	return maxf(1.0,minf(size.y-114.,size.x-60.))

func _ready():
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
func _input(event):
	if not game.running or game.ui.settings.visible or game.ui.crafting.visible or game.ui.build_menu.visible: return
	var mapped:int=game.ui.prefs.binds.code(event) if (event is InputEventKey or event is InputEventMouseButton) and event.is_pressed() and not event.is_echo() else 0
	if mapped==KEY_L:
		if visible:
			close_chart()
		else:
			interactive=exploring()
			if interactive: game.session.get_local_player().set_movement_enabled(false)
			show()
			queue_redraw()
		get_viewport().set_input_as_handled()
		return
	if visible and mapped==KEY_P:
		var player=game.session.get_local_player()
		var data:Dictionary=game.stats[multiplayer.get_unique_id()]
		if data.get("scan_left",0.)<=0. and data.get("field_kit",{}).get("electronics",0)>0:
			game.submit(player.position,player.rotation.y,"scan",false)
		get_viewport().set_input_as_handled()
		return
	if visible and interactive and exploring():
		if event is InputEventMouseButton:
			get_viewport().set_input_as_handled()
			if event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
				var delta:Vector2=event.position-size*.5
				if maxf(absf(delta.x),absf(delta.y))<=map_width()*.5:
					var point:=delta*(SPAN/map_width())
					for pair in destinations():
						if point.distance_to(xy(pair[0]))<10.*SPAN/map_width():
							point=xy(pair[0])+Vector2(0,9 if pair[0]!=Vector3.ZERO else 2)
							break
					jump_to(point)
			return
		if event is InputEventKey and event.pressed and not event.echo:
			var code:int=event.physical_keycode if event.physical_keycode else event.keycode
			if code>=KEY_1 and code<=KEY_7:
				jump_to(xy(destinations()[code-KEY_1][0])+Vector2(0,2 if code==KEY_1 else 9))
				return
			if code==KEY_ESCAPE:
				close_chart()
				get_viewport().set_input_as_handled()
				return
func _process(dt):
	if not visible: return
	if game.ui.settings.visible or game.ui.crafting.visible or interactive!=exploring():
		close_chart()
		return
	elapsed-=dt
	if elapsed<0:
		elapsed=.13
		queue_redraw()
func text_at(at:Vector2,s:String,color:Color,px:=15):
	draw_string(ThemeDB.fallback_font,at,s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)
func xy(p:Vector3)->Vector2: return Vector2(p.x,p.z)
func _draw():
	if not game.running: return
	var v=game.forest.valley
	var p=game.session.get_local_player()
	var local:Dictionary=game.stats[multiplayer.get_unique_id()]
	var known:Array=local.get("atlas",[])
	var surveyed:bool=local.get("field_kit",{}).has("documents")
	var gold:=Color("f7d798")
	var paper:=Color("eeeece")
	var center:=size*.5
	var w:=map_width()
	var start:=center-Vector2.ONE*w*.5
	var factor:=w/SPAN
	draw_rect(Rect2(start-Vector2(14,42),Vector2(w+28,w+86)),Color("0b191dfa"))
	text_at(start-Vector2(0,14),"KÖZ    /    ARAZİ DEFTERİ                  %d × %d km      ↑ K"%[SPAN/1000,SPAN/1000],gold,17)
	if last_seed!=v.seed_id:
		var img:=Image.create(132,132,false,Image.FORMAT_RGB8)
		for y in 132:
			for x in 132:
				var h:float=v.height(Vector3(x-66,0,y-66)*(SPAN/132.))
				var color:=Color("132d33").lerp(Color("899363"),clampf((h+11.)/52.,0.,1.))
				img.set_pixel(x,y,color.darkened(.14) if fposmod(h,6.)<.77 else color)
		chart=ImageTexture.create_from_image(img)
		last_seed=v.seed_id
	draw_texture_rect(chart,Rect2(start,Vector2.ONE*w),false)
	for i in 11:
		var t:=w*i*.1
		draw_line(start+Vector2(t,0),start+Vector2(t,w),Color("c6e5d52a"))
		draw_line(start+Vector2(0,t),start+Vector2(w,t),Color("c6e5d52a"))
	var path:=PackedVector2Array()
	for z in range(-int(SPAN*.5),int(SPAN*.5)+1,10): path.append(center+Vector2(v.route(z),z)*factor)
	draw_polyline(path,Color("e8cb9288"),1.6,true)
	for link:Vector4 in v.links:
		draw_dashed_line(center+Vector2(link.x,link.y)*factor,center+Vector2(link.z,link.w)*factor,Color("c1d6ad99"),1.5,5.)
	var points:=destinations()
	for i in points.size():
		var pair:Array=points[i]
		var pt:Vector2=center+xy(pair[0])*factor
		var title:String=pair[1] if pair[1]=="Ana kamp" or surveyed or known.has(pair[1]) else "?"
		if interactive: title="[%d] %s"%[i+1,pair[1]] if i<7 else pair[1]
		draw_circle(pt,4,gold)
		var line:=title+"   %d m"%roundi(p.position.distance_to(pair[0]))
		var bounds:=ThemeDB.fallback_font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,14)
		var x:=pt.x+10. if pt.x+bounds.x+10.<start.x+w else pt.x-bounds.x-10.
		text_at(Vector2(x,pt.y+5),line,paper,14)
	var pt:Vector2=center+xy(p.position)*factor
	var dir:=xy(-p.basis.z)
	draw_circle(pt,5,Color("79ffde"))
	draw_line(pt,pt+dir*14.,Color("79ffde"),3)
	if interactive:
		text_at(start+Vector2(0,w+27),"Tıkla veya 1–7 ile ışınlan   •   Shift hızlı koşu   •   L kapat",gold,14)
		return
	text_at(start+Vector2(0,w+27),"[L] Kapat   •   Kuzey patikası   •   Keşif %d/%d   •   Kare %d m"%[known.size(),points.size()-1,SPAN/10],gold,14)
