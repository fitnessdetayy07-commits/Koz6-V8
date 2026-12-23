extends "res://scenes/buildings/structure.gd"
func _ready():
	state.merge({"hot":0.0,"flat":0,"crop":-1.0})
	super()
	preload("res://scripts/build_system.gd").tent(self)
	preload("res://scripts/shapes.gd").collider(self,Vector3.UP*0.63,Vector3(2,1.26,2.48))
	set_meta("action","rest")
	garden()

const Art=preload("res://scripts/models.gd")
var plants:=Node3D.new()
var warmer:MeshInstance3D

func _is_fixture(part:MeshInstance3D)->bool:
	return part==warmer or plants.is_ancestor_of(part)

func garden():
	warmer=Art.part(self,"HotStone",Vector3(.44,.36,.65))
	add_child(plants)
	plants.position=Vector3(0,.14,1.57)
	for i in 5:
		var bush:=Art.part(plants,"Berries",Vector3((i-2)*.29,0,.026))
		bush.scale=Vector3(.54,.78,.52)
		bush.rotation.y=i*2.39

func _process(_dt):
	warmer.visible=state.hot>0
	plants.visible=state.crop>=0
	plants.scale.y=clampf(1-state.crop/45.0,0.08,1)

func advance(dt:float):
	if state.hot>0:
		state.hot=maxf(0,state.hot-dt)
		if state.hot==0: state.flat+=1
	if state.crop>0: state.crop=maxf(0,state.crop-dt)

func prompt() -> String:
	if state.hp<=0: return structure_hint()
	var bed:="Taş bırak"
	if state.hot>0: bed="Sıcak taşı al · %d sn"%ceili(state.hot)
	elif state.flat>0: bed="Soğuk taşı al"
	var crop:="Külle gübrele" if state.crop<0 else ("Hasat et" if state.crop==0 else "Bahçe · %d sn"%ceili(state.crop))
	return "[E] Dinlen   [Y] "+bed+"\n[G] "+crop+"\n"+structure_hint()

func interact(key:String,d:Dictionary) -> String:
	if key=="garden":
		if state.crop==0:
			d.berry+=3
			state.crop=-1.0
			return "3 meyve topladın."
		if state.crop>0: return "Meyveler büyüyor."
		if d.ash<1: return "Sönmüş ateşten kül topla."
		d.ash-=1
		state.crop=45.0
		return "Bahçe gübrelendi · 45 sn"
	if key=="bed":
		if state.hot>0:
			if d.hot>0: return "Çantanda zaten sıcak taş var."
			d.hot=state.hot
			state.hot=0.0
			return "Sıcak taşı aldın."
		if state.flat>0:
			d.flat+=1
			state.flat-=1
			return "Soğuyan taşı aldın."
		if d.hot<=0: return "Ateşte düz taş ısıt."
		state.hot=d.hot
		d.hot=0.0
		return "Yatak ısınıyor."
	return ""
