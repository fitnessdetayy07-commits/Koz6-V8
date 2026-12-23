extends "res://tests/rpc_test.gd"
func run():
	var g=branch(1)
	var remote=branch(2)
	await create_timer(.5).timeout
	var p=g.session.get_local_player()
	var d=g.stats[1]
	var s=g.story
	g.act(1,"strain/lung",false)
	g.act(1,"root_test",false)
	assert(not d.has("strain") and g.jumps.is_empty())
	g.encounters.health.village=0
	g.act(1,"strain/lung",false)
	g.act(1,"strain/shell",false)
	assert(d.strain=="lung")
	p.is_sprinting=true
	g.Survival.advance(g,p,d,1.)
	assert(d.adapt_lung==2.)
	p.is_sprinting=false
	d.strain_wait=0.
	g.act(1,"strain/shell",false)
	s.train(d,"shell",140.)
	assert(g.armor(1)==4 and d.adapt_shell==100.)
	var menu=g.ui.build_menu
	g.ui.crafting.get_node("Canvas/Header/Career").pressed.emit()
	menu.roster.pressed.emit()
	menu.grid.get_child(-1).pressed.emit()
	assert(menu.detail=="mutation" and menu.grid.get_child(2).disabled)
	menu.close()
	assert(g.player_snapshot(1).stats.strain=="shell")
	print("PASS mutations, cooldown, progression, persistence and menu")
	g.encounters.health.mine=0
	g.encounters.health.radio=0
	assert(not s.ready(g))
	g.gone.append("R842")
	assert(s.ready(g))
	g.act(1,"core/0",false)
	assert(s.hp==36)
	g.free_test=true
	g.act(1,"root_test",false)
	await create_timer(.45).timeout
	assert(p.position.distance_to(s.at(g))<7. and is_instance_valid(s.body))
	g.free_test=false
	d.practice=false
	for phase in 3:
		var target=s.at(g)
		d.stamina=100.
		p.position=target+Vector3.BACK*1.65
		p.rotation.y=0
		s.refresh(g,p)
		await physics_frame
		var ray:=PhysicsRayQueryParameters3D.create(p.position+Vector3.UP*1.4,target+Vector3.UP,255,[p.get_rid()])
		var hit=p.get_world_3d().direct_space_state.intersect_ray(ray)
		assert(not hit.is_empty() and hit.collider==s.body)
		var previous_xp=d.career_xp
		var cmd="core/"+str(phase)
		for i in 2:
			d.hit_wait=0.
			g.act(1,cmd,false)
		assert(s.hp==30-12*phase and s.pulse>0.)
		d.hit_wait=0.
		g.act(1,cmd,false)
		assert(s.hp==30-12*phase)
		var before=d.hp
		if phase==1: p.position+=Vector3.BACK*3.
		s.step(g,4.)
		assert(d.hp==before-(0 if phase==1 else 12+3*phase))
		p.position=target+Vector3.BACK*1.65
		for i in 2:
			d.hit_wait=0.
			g.act(1,cmd,false)
		assert(s.hp==24-12*phase)
		assert(d.career_xp-previous_xp==(120 if phase==2 else 0))
	var xp=d.career_xp
	g.act(1,"core/2",false)
	assert(d.career_xp==xp)
	await create_timer(.4).timeout
	assert(remote.story.hp==0 and not is_instance_valid(s.body))
	g.save_path="user://root24_test.save"
	assert(g.save_camp())
	var save=g.Session.read_world(g.save_path)
	assert(save.root_hp==0 and save.players.host.stats.strain=="shell")
	var restored=g.RootStory.new()
	restored.restore(save)
	assert(restored.hp==0 and restored.pulse==0.)
	save.erase("root_hp")
	restored.restore(save)
	assert(restored.hp==36)
	print("PASS root persistence and pre-V24 fallback")
	print("PASS facility raycasts, 3 phases, evade, reward once and sync")
	peers.clear()
	quit()
