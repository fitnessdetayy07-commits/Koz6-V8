extends SceneTree
const Build=preload("res://scripts/build_system.gd")
class Treads extends StaticBody3D:
	var structure_type="stairs"

func _initialize(): run.call_deferred()

func run():
	var main=load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene=main
	var g=main.get_node("NetworkManager")
	g.prepare(81780)
	g.add_player(1)
	g.begin()
	g.set_physics_process(false)
	var p=g.session.get_local_player()
	p.set_physics_process(false)
	p.hands.set_process(false)
	p.set_process(false)
	var d:Dictionary=g.stats[1]
	var h=p.hands
	var a:Transform3D=p.ray.global_transform
	var capsule=p.get_node("CollisionShape3D")
	assert(p.rig.bib.visible and p.get_node("Visuals/Face").cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	var stairs=Treads.new()
	stairs.position=Vector3(0,Build.HEIGHT,0)
	g.structures.add_child(stairs)
	Build.module(stairs,"stairs",0)
	await physics_frame
	await physics_frame
	var saved:Vector3=p.position
	p.position=Vector3(1.09,1.34,.05)
	var contact=p.rig.trace(p.position)
	assert(contact.get("stair",false) and is_equal_approx(contact.normal.y,1.))
	var unit:float=Build.HEIGHT/14.
	assert(absf(fposmod(contact.position.y,unit)-unit*.5)<.002)
	p.position=saved
	stairs.queue_free()
	await physics_frame
	p.set_crouching(true)
	for j in 24: p._process(.016)
	assert(is_equal_approx(capsule.shape.height,1.15))
	p.set_crouching(false)
	d.hp=16.
	d.stamina=4.
	d.heat=9.
	for j in 42: p._process(.016)
	assert(p.rig.chill>.9 and p.rig.pant>.9 and p.rig.injury>.9)
	assert(p.rig.feet.size()==2 and p.rig.locked[1])
	assert(p.get_node("Visuals/Leg1/Knee/Boot").global_transform.is_finite())
	h.consume(d)
	d.water=5.
	var bottles:int=d.bottle
	g.act(1,"eat/bottle",false)
	for j in 40:
		h.consume(d)
		p._process(.016)
		h._process(.016)
	assert(h.ration.visible and d.bottle==bottles-1)
	for j in 55:
		p._process(.016)
		h._process(.016)
	assert(not h.ration.visible and d.bottle==bottles-1)
	p.rig.radio_time=.65
	p._process(.04)
	h._process(.04)
	assert(h.receiver.visible)
	h.swing=.32
	p._process(.04)
	h._process(.04)
	assert(not h.receiver.visible)
	h.swing=0.
	g.ui.crafting.show()
	p._process(.04)
	h._process(.04)
	assert(h.satchel.visible)
	g.ui.crafting.close_menu()
	assert(not h.satchel.visible and not h.ration.visible)
	assert(p.ray.global_transform==a and is_equal_approx(capsule.shape.height,1.85))
	print("PASS stairs, crouch, aim, conditions, flask, interrupt, bag close")
	g.stats[2]=g.Survival.fresh()
	g.stores[2]={}
	g.spawn_player(2,saved+Vector3.BACK*1.42)
	var helper=g.session.get_player(2)
	helper.set_physics_process(false)
	helper.set_process(false)
	var origin:Vector3=helper.position
	d.practice=false
	d.hp=0.
	d.down=23.
	p.is_downed=true
	for j in 8:
		g.act(2,"help/1",false)
		g.survive(p,d,.1)
		p.rescue=d.rescue
		helper.rig.network_state(g.stats[2])
		helper._process(.1)
	assert(helper.rig.assist>.99 and d.rescue>.7)
	g.act(2,"help_stop",false)
	g.survive(p,d,.1)
	helper.rig.network_state(g.stats[2])
	for j in 5: helper._process(.1)
	assert(d.rescue==0. and d.down>0 and helper.rig.assist==0.)
	for j in 20:
		assert(d.down>0 and d.hp==0.)
		g.act(2,"help/1",false)
		g.survive(p,d,.1)
	assert(d.hp==45. and d.down==0. and helper.position==origin and p.position==saved)
	print("PASS cancel, restart, two-second server rescue, no displacement")
	main.queue_free()
	await process_frame
	await process_frame
	quit()
