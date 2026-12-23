extends "res://tests/rpc_test.gd"
func run():
	var g=branch(1)
	var client=branch(2)
	await create_timer(.55).timeout
	var e=g.encounters
	var m=g.echo.mind
	var p=g.session.get_player(1)
	var d=g.stats[1]
	assert(m.trust(1)==50)
	g.act(1,"probe/village",false)
	assert(m.trust(1)==50)
	p.position=e.point(g,"village",false)+Vector3.BACK*1.5
	g.test_room=false
	g.act(1,"probe/village",false)
	assert(m.trust(1)==50)
	g.test_room=true
	m.profile(1).alone=.6
	assert(m.appeal(1)==0)
	g.observe_players(.26)
	e.refresh(g,p,d)
	assert(e.guide(g,p,d).contains("Tek gel"))
	for i in 2: g.act(1,"probe/village",false)
	assert(m.trust(1)==25 and m.lure_distance(1)==8. and m.appeal(1)==3)
	assert(g.notice.contains("Kör Avcı"))
	for i in 2: g.act(1,"talk/village",false)
	assert(m.trust(1)==40 and d.task_appeal==3)
	e.health.mine=0
	for i in 2: g.act(1,"talk/village",false)
	assert(m.trust(1)==50 and m.profile(1).bias3==1)
	var copy=g.player_snapshot(1).mimic_memory
	m.profiles.erase(1)
	assert(m.recall(1,copy) and m.profile(1).checked!=0 and m.profile(1).bias3==1)
	assert(m.recall(1,{"format":1,"routes":[]}) and m.trust(1)==50 and m.profile(1).checked==0)
	p.position=e.point(g,"mine",false)+Vector3.BACK*1.5
	g.act(1,"talk/mine",false)
	e.health[d.task_to]=0
	g.act(1,"talk/mine",false)
	assert(m.trust(1)==75 and m.lure_distance(1)==12. and m.trust(2)==50)
	print("PASS trust, habits, clues, idempotence, legacy memory, lure distance, peer isolation")
	peers.clear()
	quit()
