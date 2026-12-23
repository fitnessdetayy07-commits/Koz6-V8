extends "res://tests/rpc_test.gd"
const G=preload("res://scripts/growth.gd")
func run():
	var g=branch(1)
	await create_timer(.22).timeout
	var p=g.session.get_local_player()
	var d=g.stats[1]
	var menu=g.ui.build_menu
	g.ui.crafting.get_node("Canvas/Header/Career").pressed.emit()
	assert(menu.visible and menu.detail=="skills" and menu.grid.get_child_count()==10)
	menu.roster.pressed.emit()
	assert(menu.detail=="tree")
	menu.show_branch(0)
	assert(menu.grid.get_child(0).disabled)
	menu.close()
	g.act(1,"learn/0/1",false)
	assert(G.tier(d,0)==0)
	G.award(d,G.threshold(15))
	g.act(1,"learn/0/3",false)
	assert(G.tier(d,0)==0)
	for step in [1,1,2,3]: g.act(1,"learn/0/%d"%step,false)
	assert(G.tier(d,0)==3 and G.available(d)==0 and d.max_hp==153)
	G.train(d,"power",140)
	G.train(d,"wood",2)
	assert(d.skills.power==100 and d.bonus_kg==45)
	var entry=g.player_snapshot(1)
	g.restore_player(1,entry)
	d=g.stats[1]
	assert(d.skills.wood==2 and G.tier(d,0)==3)
	print("PASS character menu, skill caps, prerequisites, duplicate spending, saved upgrades")
	g.test_room=false
	g.day=2
	g.phase=.65
	g.wave_wait=0.
	g.wild(.1)
	assert(g.enemies.get_child_count()==0)
	g.record(["structure","base",Vector3(0,.1,0),0.])
	var ctl=g.pressure
	ctl.scan(g,0.)
	ctl.noise(Vector3.ZERO,85.)
	g.day=8
	g.wild(.1)
	assert(not ctl.raid.is_empty() and ctl.delay>39. and ctl.total==2)
	assert(g.enemies.get_child_count()==0)
	d.down=5.
	g.wild(.5)
	assert(ctl.max_active==0)
	d.down=0.
	ctl.pause=0.
	ctl.delay=0.
	for i in 10:
		g.wild(.1)
		if ctl.count>0: break
	assert(ctl.count==1 and g.enemies.get_child_count()==1)
	g.wild(13.)
	assert(g.enemies.get_child_count()==1)
	var foe=g.enemies.get_child(0)
	g.enemies.remove_child(foe)
	foe.queue_free()
	g.wild(.1)
	assert(ctl.count==2)
	foe=g.enemies.get_child(0)
	g.enemies.remove_child(foe)
	foe.queue_free()
	g.wild(.1)
	assert(ctl.raid.is_empty() and ctl.last_day==8)
	var copy=g.Pressure.new()
	copy.restore(ctl.snapshot())
	copy.scan(g,0.)
	assert(copy.last_day==8 and copy.bases.size()==1)
	print("PASS safe start, 40s warning, downed teammate pause, bounded waves, saved heat")
	g.test_room=true
	g.free_test=true
	g.act(1,"test_raid",false)
	assert(ctl.delay==4. and not ctl.raid.is_empty())
	print("PASS unrestricted drill")
	peers.clear()
	quit()
