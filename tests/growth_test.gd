extends "res://tests/rpc_test.gd"

const G=preload("res://scripts/growth.gd")

func run():
	var host=branch(1)
	host.act(1,"hero/3",false)
	assert(host.stats[1].hero==3)
	var client=branch(2)
	await create_timer(.4).timeout
	var third=branch(3)
	await create_timer(.4).timeout
	var fourth=branch(4)
	await create_timer(.5).timeout
	assert(client.running and third.running and fourth.running)
	var team:=[]
	for id in host.stats:
		var d=host.stats[id]
		assert(d.hero not in team)
		team.append(d.hero)
	assert(team.size()==4)
	var me=host.stats[2]
	var untouched=host.stats[1].career_xp
	host.act(1,"test_rank",false)
	assert(host.stats[1].career_xp==untouched)
	host.ui.build_menu.open(host.session.get_player(1),false)
	host.ui.build_menu.select_page(4)
	host.ui.build_menu.show_roster()
	assert(host.ui.build_menu.grid.get_child_count()==4)
	host.ui.build_menu.close()
	var initial=me.career_xp
	G.built(me,Vector3(55,0,55))
	G.built(me,Vector3(55,0,55))
	assert(me.career_xp==initial+18)
	host.act(2,"hero/3",false)
	assert(me.hero!=3)
	print("PASS four roles, separate XP, duplicate build protection")
	G.award(me,G.threshold(10)-me.career_xp)
	assert(me.rank==10 and me.max_hp==125 and me.max_stamina==120)
	assert(host.stats[1].career_xp==untouched)
	me.hp=115.
	host.stores[2].bandage=1
	host.start_order(2,"use/bandage",1)
	assert(me.hp==125.)
	await create_timer(.35).timeout
	assert(client.stats[2].rank==10 and client.ui.bars.hp.max_value==125)
	assert(client.ui.bars.stamina.max_value==120)
	assert(host.session.get_player(2).hero_tag.contains("10"))
	print("PASS healing and replicated health, stamina and level")
	var snapshot=host.player_snapshot(2)
	G.award(me,999999)
	assert(me.rank==50 and me.max_hp==225 and me.max_stamina==200)
	assert(host.Craft.capacity(host.combined(2))==4000)
	host.restore_player(2,snapshot)
	assert(host.stats[2].rank==10 and host.stats[2].hero==me.hero)
	var old=host.Survival.fresh()
	G.assign(old,{})
	assert(old.rank==1 and old.max_hp==100)
	print("PASS snapshot restore, legacy defaults and cap")
	host.free_test=true
	host.act(1,"test_rank",false)
	assert(host.stats[1].rank==2)
	print("PASS role menu and sandbox-only level control")
	peers.clear()
	quit()
