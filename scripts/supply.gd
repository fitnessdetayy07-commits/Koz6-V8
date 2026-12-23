extends RefCounted
const K6Assets = preload("res://scripts/koz6_assets.gd")
const Visuals = preload("res://scripts/world_visuals.gd")
const SURFACES = {
	"Oak": ["wood", preload("res://art/supply_Oak_grain.png"), preload("res://art/supply_Oak_relief.png")],
	"Iron": ["hardware", preload("res://art/supply_Iron_grain.png"), preload("res://art/supply_Iron_relief.png")],
	"Hemp": ["fiber", preload("res://art/supply_Hemp_grain.png"), preload("res://art/supply_Hemp_relief.png")],
	"Soil": ["soil", preload("res://art/supply_Soil_grain.png"), preload("res://art/supply_Soil_relief.png")]
}
static var materials := {}
const MODEL = preload("res://art/supply.glb")
const Art = preload("res://scripts/models.gd")
const HINGE = Vector3(0,.574,-.384)

static func apply_surfaces(part: MeshInstance3D) -> void:
	for i in part.mesh.get_surface_count():
		var source := part.mesh.surface_get_material(i) as StandardMaterial3D
		if not source or not SURFACES.has(source.resource_name): continue
		if not materials.has(source):
			var maps: Array = SURFACES[source.resource_name]
			var mat := source.duplicate() as StandardMaterial3D
			mat.albedo_texture = maps[1]
			mat.normal_texture = maps[2]
			Visuals.apply_pbr_defaults(mat, maps[0])
			if maps[0]=="wood":
				mat.roughness=.88
			elif maps[0]=="hardware":
				mat.metallic=.90
				mat.roughness=.25
			materials[source] = mat
		part.set_surface_override_material(i, materials[source])
	Visuals.register_relief(part)

static func place(body:StaticBody3D):
	K6Assets.mount(body,"crate_supply",true,Vector3.ONE,"SupplyChest")

static func open(body:Node3D,terrain:Node3D):
	var model = body.get_node("SupplyChest")
	model.reparent(terrain)
	var contents := Node3D.new()
	model.add_child(contents)
	contents.position.y = .41
	Art.part(contents,"Stone",Vector3(-.19,0,0)).scale = Vector3.ONE*.49
	Art.part(contents,"Strap",Vector3(.19,.055,-.06))
	Art.part(contents,"Strap",Vector3(.19,.138,-.06)).rotation.y = .7
	var tween = model.create_tween()
	tween.tween_property(model.get_node("Hinge"),"rotation:x",-1.83,.43).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(contents,"position:y",.96,.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(contents,"scale",Vector3.ONE*.01,.23).set_delay(.19)
	tween.tween_property(model,"position:y",model.position.y-1.6,.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(model.queue_free)

# Ekipman, deneyim ve görev verileri oyuncuda kalır.
static func stack_all(bag: Dictionary, items: Dictionary) -> int:
	var moved := 0
	for key in items:
		var count: int = bag.get(key,0)
		if items[key] <= 0 or count <= 0: continue
		items[key] += count
		bag[key] = 0
		moved += count
	return moved

static func transfer(action: String, bag: Dictionary, items: Dictionary) -> String:
	var craft = preload("res://ui/crafting_menu.gd")
	var count := 0
	if action == "stack":
		count = stack_all(bag,items)
		if count == 0: return "Eşleşme yok · [F] Her türden birer tane koy"
	elif action == "deposit":
		for key in craft.MASS:
			if key in craft.GEAR or bag.get(key,0) <= 0: continue
			items[key] = items.get(key,0)+1
			bag[key] -= 1
			count += 1
	elif action == "withdraw":
		var free_mass: int = craft.capacity(bag) - craft.mass(bag)
		for key in items.keys():
			var n:int=items[key] if bag.get("unlimited",false) else mini(items[key],floori(float(free_mass)/craft.MASS[key]))
			if n <= 0: continue
			bag[key] = bag.get(key,0)+n
			free_mass -= n*craft.MASS[key]
			count += n
			items[key] -= n
			if items[key] == 0: items.erase(key)
		if not items.is_empty(): return "%d alındı · Çantada yer kalmadı" % count
	return "%d eşya aktarıldı" % count
