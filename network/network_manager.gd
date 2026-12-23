extends Node
const Pressure=preload("res://scripts/camp_pressure.gd")
var pressure=Pressure.new()
const RootStory=preload("res://scripts/root_story.gd")
var story=RootStory.new()
const FrontierEvents=preload("res://scripts/frontier_encounters.gd")
var encounters=FrontierEvents.new()
var encounter_delay:=0.
const Growth=preload("res://scripts/growth.gd")
const Harvest = preload("res://scripts/harvest.gd")
const Tools = preload("res://scripts/player.gd")
const Outcrop = preload("res://scripts/outcrop.gd")
const Craft = preload("res://ui/crafting_menu.gd")
const SUPPLIES={"ore":4,"coal":3,"hide":2,"strap":1}
const BACKPACK := ["fish","grilled","stone","wood","raw","cooked","bottle","berry","flat","ash","wet","resin","burnt","plank"]
var stores := {}
var orders := {}
const WOLF = preload("res://scenes/enemies/enemy.tscn")
const TENT = preload("res://scenes/buildings/shelter.tscn")
const Survival = preload("res://scripts/survival_stats.gd")
const Structure = preload("res://scenes/buildings/structure.gd")
const Supply = preload("res://scripts/supply.gd")
var structures := Node3D.new()
const Build = preload("res://scripts/build_system.gd")
@onready var tents = $"../World/Tents"
@onready var enemies = $"../World/Enemies"
var history := []
var damage := {}
var save_path := "user://save.json"
const SAVE_INTERVAL:=120.
var save_timer:=SAVE_INTERVAL
var test_room:=false
# Only the host selects the test rules. Never trust a saved player flag.
var free_test:=false
const TEST_STOCK:=99

func supply_test(id:int):
	if not free_test or not test_room or not multiplayer.is_server(): return
	var d:Dictionary=stats[id]
	var pack:Dictionary=stores[id]
	d.unlimited=true
	for key in Craft.MASS:
		var inventory:Dictionary=d if key in BACKPACK else pack
		var count:=1 if key in Craft.GEAR else TEST_STOCK
		inventory[key]=maxi(inventory.get(key,0),count)
	if not d.has("field_kit"): d.field_kit={}
	for key in forest.FIELD_ITEMS:
		d.field_kit[key]=maxi(d.field_kit.get(key,0),TEST_STOCK if key in ["fuel","electronics"] else 1)
	d.fiber_count=pack.fiber
	d.arrows=pack.arrow
	d.pick=true
	d.sword=true
	d.torch=true
	for kind in ["pine","rock"]:
		var tool:=Tools.tool_state(d,pack,kind)
		if tool.durability<=0: tool.durability=tool.max_durability

var profiles := {1:"host"}
var offline_players := {}
@onready var sound = $"../AudioManager"
var next_item := 1000
var day := 1
var helpers := {}
var sleepers := {}
var last_pos := {}
var wave_wait := 2.0
var wolf_count := 0
const PLAYER = preload("res://scenes/player/player.tscn")
const FIRE = preload("res://scenes/buildings/campfire.tscn")
const Session = preload("res://scripts/game_manager.gd")
const PORT := Session.DEFAULT_PORT
const PERIOD := Session.DAY_DURATION
const limit := Session.MAP_SIZE*0.5-2.0
@onready var ui = $"../UI"
@onready var players = $"../Players"
@onready var forest = $"../World/Forest"
@onready var fires = $"../World/Fires"
@onready var preview = $"../Preview"
var session
var closing := false
var deadline := 0
var last_sequence := {}
var sequence := 0
var stats := {}
var gone := []
const Visuals=preload("res://scripts/world_visuals.gd")
var phase := Visuals.START
var running := false
var tick := 0.0
var notice := ""
var remaining := 0.0

const MimicScenes=preload("res://scripts/mimic_scenes.gd")
const Den=preload("res://scripts/mimic_den.gd")
var den:=Den.new()
var dialog=preload("res://scripts/mimic_dialog.gd").new()
var mimic_lab=preload("res://scripts/mimic_lab.gd").new()
var detector=preload("res://scripts/mimic_detector.gd").new()
var echo=preload("res://scripts/mimic.gd").new()
var wildlife=preload("res://scripts/stream.gd").Wildlife.new()
var quiet:=preload("res://scripts/quiet_hunt.gd").new()
var voice=preload("res://audio/echo_voice.gd").new()
var whistle_stamp:={}

func _ready():
	wildlife.name="Wildlife"
	wildlife.game=self
	add_child(wildlife)
	voice.name="EchoVoice"
	add_child(voice)
	echo.name="Echo"
	add_child(echo)
	add_child(mimic_lab)
	add_child(detector)
	add_child(dialog)
	structures.name = "Structures"
	$"../World".add_child(structures)
	session = get_node_or_null("/root/GameManager")
	if session == null or get_viewport()!=get_tree().root:
		session = Session.new()
		add_child(session)
	var display := Node3D.new()
	display.name = "Showcase"
	preview.add_child(display)
	display.position = Vector3(0.83,-1.0,-2.42)
	display.basis = Basis(Vector3.RIGHT,0.244)*Basis(Vector3.UP,2.62)
	preload("res://scripts/models.gd").camper(display,0)
	multiplayer.peer_disconnected.connect(left)
	multiplayer.connected_to_server.connect(func(): enter.rpc_id(1,Session.profile_id()))
	multiplayer.connection_failed.connect(func(): reset.call_deferred("Bağlantı kurulamadı."))
	multiplayer.server_disconnected.connect(func(): reset.call_deferred("Sunucu kapandı."))

# Önceki doğrudan başlatma çağrıları test kampı açar. Menü oda türünü açıkça seçer.
func start(host: bool, ip: String, sandbox:=true, world_seed:=-1, unlimited:=false, clearings:=true):
	if running or deadline>0 or closing:
		return
	if not host and not ip.strip_edges().is_valid_ip_address():
		ui.status.text = "Geçerli bir IP adresi gir."
		return
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(PORT,Session.MAX_PLAYERS-1) if host else peer.create_client(ip.strip_edges(),PORT)
	if err != OK:
		ui.status.text = error_string(err)
		return
	session.current_state = Session.GameState.CONNECTING
	ui.busy(true)
	multiplayer.multiplayer_peer = peer
	if host:
		if save_path in [Session.SAVE,Session.TEST_SAVE]:
			save_path=Session.TEST_SAVE if sandbox else Session.SAVE
		prepare(randi() if world_seed<0 else world_seed,sandbox,clearings)
		free_test=sandbox and unlimited
		add_player(1)
		begin()
	else:
		deadline = Time.get_ticks_msec()+12000
		ui.status.text = "Bağlanıyor…"

func reset(message: String):
	if closing:
		return
	closing = true
	dialog.close()
	voice.clear_room()
	quiet.reset()
	running = false
	deadline = 0
	session.reset_game()
	multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	ProjectSettings.set_meta("last_message", message)
	get_tree().reload_current_scene()

@rpc("authority","call_remote","reliable")
func prepare(value: int,sandbox:=true,clearings:=true):
	wildlife.reset()
	ending=0
	ballots.clear()
	assembly=0
	test_room=sandbox
	if not sandbox: free_test=false
	session.world_seed = value
	pressure=Pressure.new()
	story.clear()
	story=RootStory.new()
	for body in encounters.bodies.values():
		if is_instance_valid(body): body.queue_free()
	encounters=FrontierEvents.new()
	director_slot=-1
	planned_slot=-1
	stillness=0.
	last_fright=""
	recent.clear()
	tracks.clear()
	dialog.close()
	echo.mind.reset()
	quiet.reset()
	den=Den.new()
	mimic_lab.close()
	detector.select(0)
	detector.logbook.clear()
	hearing.clear()
	hunt_pack=Hunt.new()
	samples.clear()
	wave_day=-1
	sabotage_day=-1
	quiet_left=0.
	zone_cooldown.clear()
	forest.generate(value,clearings)

func begin():
	var chart=ui.FrontierMap.new()
	chart.name="TrailMap"
	chart.game=self
	ui.hud.add_child(chart)
	notice="Sınırsız test   •   [B] İnşa     [Tab] Anında üret     F3 Keşif" if stats[multiplayer.get_unique_id()].get("unlimited",false) else "Beşinci Ses   •   [P] Günlük     [L] Harita"
	remaining=6.
	deadline = 0
	session.start_game(session.world_seed)
	running = true
	preview.get_node("Showcase").queue_free()
	ui.menu.hide()
	ui.hud.show()

func add_player(id: int):
	stats[id] = Survival.fresh()
	Growth.assign(stats[id],stats)
	stats[id].practice=test_room
	stores[id]={"xp":0}
	supply_test(id)
	var spawn := Vector3(0,0.05,2)
	while occupied(spawn):
		spawn.x += 1.5
	spawn_player(id,spawn)
	for peer_id in stats:
		if peer_id!=1:
			spawn_player.rpc_id(peer_id,id,spawn)

func occupied(p: Vector3) -> bool:
	for player in players.get_children():
		if player.position.distance_to(p) < 1.0:
			return true
	return false

@rpc("any_peer","call_remote","reliable")
func enter(profile: String=""):
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	if stats.has(id) or stats.size()>=Session.MAX_PLAYERS:
		return
	var key_id := "peer_"+str(id)
	if profile.length()==32 and profile.is_valid_hex_number() and not profiles.values().has(profile):
		key_id=profile
	profiles[id]=key_id
	prepare.rpc_id(id,session.world_seed,test_room,forest.valley.clearings)
	for p in players.get_children():
		spawn_player.rpc_id(id,int(str(p.name)),p.position)
	for event in history:
		apply_event.rpc_id(id,event)
	for key in gone:
		erase_item.rpc_id(id,key)
	add_player(id)
	if ending==0 and objective()=="": clear_ballots()
	if offline_players.has(key_id):
		restore_player(id,offline_players[key_id])
		offline_players.erase(key_id)
		session.get_player(id).goal=session.get_player(id).position
		respawn.rpc_id(id,session.get_player(id).position)
	sync_camp.rpc_id(id,camp_state())
	welcome.rpc_id(id,phase,stats[id])

@rpc("authority","call_remote","reliable")
func welcome(clock: float, data: Dictionary):
	phase = clock
	stats[multiplayer.get_unique_id()] = data
	begin()

@rpc("authority","call_local","reliable")
func spawn_player(id: int, pos: Vector3):
	if players.has_node(str(id)):
		return
	var p := PLAYER.instantiate()
	p.name = str(id)
	p.position = pos
	p.set_multiplayer_authority(id)
	players.add_child(p)
	session.register_player(id,p)

func left(id: int):
	voice.forget(id)
	voice.drop_stream(id)
	voice_limits.erase(id)
	quiet.forget(id)
	echo.calls.erase(id)
	tracks.erase(id)
	hearing.erase(id)
	samples.erase(id)
	jumps.erase(id)
	arriving.erase(id)
	jump_time.erase(id)
	whistle_stamp.erase(id)
	removal.erase(id)
	if running and multiplayer.is_server() and stats.has(id):
		offline_players[profiles[id]]=player_snapshot(id)
		profiles.erase(id)
		echo.mind.profiles.erase(id)
		stats.erase(id)
		if not ballots.is_empty(): clear_ballots()
		stores.erase(id)
		orders.erase(id)
		last_sequence.erase(id)
		sleepers.erase(id)
		helpers.erase(id)
		last_pos.erase(id)
		despawn(id)
		for peer_id in stats:
			if peer_id!=1:
				despawn.rpc_id(peer_id,id)

@rpc("authority","call_local","reliable")
func despawn(id: int):
	voice.drop_stream(id)
	voice.stop_cue(id)
	session.unregister_player(id)
	var p = players.get_node_or_null(str(id))
	if p:
		if is_instance_valid(p.ride): Expedition.attach(p,null)
		p.queue_free()

const Expedition=preload("res://scripts/expedition.gd")

@rpc("any_peer","call_remote","unreliable_ordered")
func steering(axes:Vector2):
	if not multiplayer.is_server() or not axes.is_finite(): return
	var id:=multiplayer.get_remote_sender_id()
	if not stats.has(id): return
	var actor=session.get_player(id)
	if actor and is_instance_valid(actor.ride):
		actor.throttle=axes.limit_length()
		actor.input_age=0.

@rpc("any_peer","call_remote","reliable")
func dismount():
	if not multiplayer.is_server(): return
	var id:=multiplayer.get_remote_sender_id()
	if stats.has(id): Expedition.leave(self,session.get_player(id))

func submit(pos: Vector3, yaw: float, key: String, build: bool):
	if multiplayer.is_server():
		if build or key!="":
			act(1,key,build)
		return
	var p = session.get_player(multiplayer.get_unique_id())
	sequence += 1
	var look := Vector2(yaw,p.get_node("Head").rotation.x)
	if build or not key.is_empty():
		request.rpc_id(1,sequence,pos,look,p.is_crouching,key,build)
	else:
		motion.rpc_id(1,sequence,pos,look,p.is_crouching)

func accept_pose(id: int, seq: int, pos: Vector3, look: Vector2, crouch: bool) -> bool:
	if arriving.has(id) or not stats.has(id) or stats[id].down>0 or not pos.is_finite() or not look.is_finite():
		return false
	if is_instance_valid(session.get_player(id).ride): return false
	var elevation:float=pos.y-forest.valley.height(pos)
	if absf(pos.x)>limit+0.1 or absf(pos.z)>limit+0.1 or elevation < -.2 or (elevation>2. and not Build.supported_height(self,pos)):
		return false
	if seq <= last_sequence.get(id,0):
		return false
	last_sequence[id] = seq
	var p = session.get_player(id)
	p.position = pos
	p.rotation.y = look.x
	p.pitch = clampf(look.y,-deg_to_rad(85),deg_to_rad(85))
	p.set_crouching(crouch)
	return true

@rpc("any_peer","call_remote","unreliable_ordered")
func motion(seq: int, pos: Vector3, look: Vector2, crouch: bool):
	if multiplayer.is_server():
		accept_pose(multiplayer.get_remote_sender_id(),seq,pos,look,crouch)

@rpc("any_peer","call_remote","reliable")
func request(seq: int, pos: Vector3, look: Vector2, crouch: bool, key: String, build: bool):
	var id := multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or not stats.has(id):
		return
	# Geç gelen güvenilir işlem, oyuncuyu eski konumuna geri taşımasın.
	if seq <= last_sequence.get(id,0) or accept_pose(id,seq,pos,look,crouch):
		act(id,key,build)

func ping_team(p, id: int):
	var now := Time.get_ticks_msec()
	if now < p.get_meta("next_ping",0): return
	p.set_meta("next_ping",now+700)
	var origin: Vector3 = p.global_position + Vector3.UP*(1.0 if p.is_crouching else 1.65)
	var pitch: float = p.get_node("Head").rotation.x if id==1 else p.pitch
	var aim: Vector3 = -p.global_basis.rotated(p.global_basis.x,pitch).z
	var end := origin + aim*70.0
	var query := PhysicsRayQueryParameters3D.create(origin,end,255,[p.get_rid()])
	var hit: Dictionary = p.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.has("position"): end=hit.position
	end=end.clamp(Vector3(-limit,-90,-limit),Vector3(limit,120,limit))
	end.y=maxf(end.y,forest.valley.height(end))
	record(["ping",id,end],false)

func drop_one(id: int, p, item: String):
	var bag := combined(id)
	if item=="":
		for k in ["wood","stone","berry","cooked","raw","bottle"]:
			if bag.get(k,0)>0:
				item=k
				break
	if not Craft.MASS.has(item) or bag.get(item,0)<1:
		stock_to(id,"[Tab] Çantada eşyanın üzerine gel ve G'ye bas.")
		return
	var origin: Vector3 = p.global_position+Vector3.UP*.45
	var end: Vector3 = origin-p.global_basis.z*1.45
	var query := PhysicsRayQueryParameters3D.create(origin,end,8|16|128|512,[p.get_rid()])
	var hit: Dictionary = p.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.has("position"): end=hit.position+p.global_basis.z*.45
	end=forest.valley.seat(end.clamp(Vector3(-limit,0,-limit),Vector3(limit,0,limit)))
	if end.distance_to(p.position)<.55:
		stock_to(id,"Önünde yer yok.")
		return
	var tool: Dictionary = stats[id].get("tools",{}).get(item,{}).duplicate()
	if not tool.is_empty(): stats[id].tools.erase(item)
	bag[item]-=1
	commit_bag(id,bag)
	next_item+=1
	record(["parcel",next_item,item,end,tool])
	stock_to(id,Craft.NAMES[item]+" bırakıldı.")

func take_parcel(id: int, obj) -> bool:
	var item: String = obj.get_meta("parcel")
	var bag := combined(id)
	if Craft.mass(bag)+Craft.MASS[item]>Craft.capacity(combined(id)):
		tell(id,"Çantada yer yok.")
		return false
	if item in Craft.GEAR:
		if bag.get(item,0)>0:
			tell(id,"Bu ekipman sende var.")
			return false
		var active: Dictionary = orders.get(id,{})
		for job in [active]+active.get("waiting",[]):
			if job.get("item","")==item:
				tell(id,"Bu ekipman üretim sırasında.")
				return false
	bag[item]=bag.get(item,0)+1
	commit_bag(id,bag)
	var tool: Dictionary = obj.get_meta("tool_state")
	if not tool.is_empty():
		if not stats[id].has("tools"): stats[id].tools={}
		stats[id].tools[item]=tool.duplicate()
	tell(id,Craft.NAMES[item]+" alındı.")
	return true

func act(id: int, key: String, build: bool):
	if not stats.has(id): return
	supply_test(id)
	_perform_action(id,key,build)
	if stats.has(id): supply_test(id)

func _perform_action(id: int, key: String, build: bool):
	var p = session.get_player(id)
	var d: Dictionary = stats[id]
	if is_instance_valid(p.ride): return
	if d.down>0 or d.hp<=0: return
	if key=="guard":
		if d.hit_wait>0 or d.get("guard_wait",0.)>0 or d.stamina<8 or d.has("cast"): return
		if stores[id].get("shield",0)<1 and stores[id].get("sword",0)<1 and stores[id].get("sabre",0)<1: return
		d.stamina-=8
		d.block_time=.65
		d.guard_wait=1.15 if preferred(id,"sabre") else .9
		d.hit_wait=.65
		return
	if key.begins_with("strain/"):
		story.select_trait(self,id,key.trim_prefix("strain/"))
		return
	if key=="root_test":
		if test_room and free_test and not arriving.has(id) and not jumps.has(id):
			jumps[id]=forest.valley.zones.facility+Vector3(0,0,6)
		return
	if key.begins_with("core/"):
		story.strike(self,id,key)
		return
	if key.begins_with("talk/") or key.begins_with("probe/") or key.begins_with("nest/"):
		encounters.interact(self,id,key)
		return
	if key.begins_with("learn/"):
		var fields:=key.split("/")
		if fields.size()!=3 or fields[1] not in ["0","1","2","3"] or fields[2] not in ["1","2","3"]: return
		var path:=int(fields[1])
		var step:=int(fields[2])
		if Growth.learn(d,path,step): tell(id,"Öğrenildi · "+Growth.TREE[path][step-1][0])
		else: tell(id,"Önceki yetenek veya yetenek puanı eksik.")
		return
	if key=="test_raid":
		if test_room and free_test: pressure.drill(self,id)
		return
	if key=="test_rank":
		if test_room and free_test and d.rank<50:
			Growth.award(d,Growth.threshold(d.rank+1)-d.career_xp)
		return
	if key.begins_with("hero/"):
		var selection:=key.get_slice("/",1)
		if selection not in ["0","1","2","3"]: return
		if d.career_xp>0 and not free_test:
			tell(id,"İlk deneyimden sonra karakter sabitlenir.")
			return
		for peer in stats:
			if peer!=id and stats[peer].hero==int(selection):
				tell(id,"Bu karakter takımda seçili.")
				return
		d.hero=int(selection)
		tell(id,Growth.NAMES[d.hero]+" · "+Growth.TRAITS[d.hero])
		return
	if key in ["view/tool/","view/tool/axe","view/tool/pick","view/tool/sword"]:
		p.rig.view_tool=key.get_slice("/",2)
		return
	if key in ["view/bag","view/close"]:
		p.rig.bag=key=="view/bag"
		return
	if key in ["final/1","final/2","final/3"]:
		cast_vote(id,int(key.right(1)))
		return
	if key.begins_with("site/"):
		use_site(id,key.trim_prefix("site/"))
		return
	if key=="help_stop":
		p.rig.target_id=0
		helpers.erase(id)
		return
	if key=="angle":
		angle_line(id,p,d)
		return
	if d.has("cast") and (build or not key.is_empty()): d.erase("cast")
	if key=="scan":
		var kit:Dictionary=d.get("field_kit",{})
		if d.get("scan_left",0.)>0. or kit.get("electronics",0)<1: return
		kit.electronics-=1
		if kit.electronics==0: kit.erase("electronics")
		d.scan_left=60.
		tell(id,"[L] 250 m içinde kurtlar ve ikmal sandıkları · 60 sn")
		return
	if key=="ping":
		ping_team(p,id)
		return
	if key.begins_with("drop/"):
		drop_one(id,p,key.trim_prefix("drop/"))
		return
	if key in ["upgrade_axe", "repair_axe", "repair_pick"]:
		if key == "repair_pick" and stores[id].get("pick",0) <= 0:
			tell(id, "Kazma bulunamadı.")
			return
		var state := Tools.tool_state(d, stores[id], "rock" if key == "repair_pick" else "pine")
		tell(id, Tools.upgrade_tool(state, stores[id]) if key == "upgrade_axe" else Tools.repair_tool(state, d))
		stock_to(id)
		return
	if key.begins_with("hit/"):
		strike(id,key.trim_prefix("hit/"))
		return
	if key.begins_with("help/"):
		var who := key.get_slice("/",1).to_int()
		if stats.has(who) and who!=id and stats[who].down>0 and p.position.distance_to(session.get_player(who).position)<3.2:
			helpers[id]=[who,Time.get_ticks_msec()]
		return
	if key=="shoot":
		shoot(id,p,d)
		return
	if key=="whistle":
		if d.whistle<=0:
			d.whistle=4.0
			wildlife.startle(p.position,22.)
			Hunt.hear(self,p.position,29.,5.)
			echo.mind.sound(id,p.position,29.,"Düdük")
			if id==1: mimic_lab.whistle()
			if echo.visible and echo.position.distance_to(p.position)<12. and echo.clear_line(p):
				record(["mimic_tell"],false)
			var now:=Time.get_ticks_msec()
			echo.calls[id]=clampf((now-whistle_stamp.get(id,now-6000))*.001,4.,9.)
			whistle_stamp[id]=now
			whistle.rpc(p.global_position+Vector3.UP*1.5)
		return
	if key=="wash":
		if d.ash<1 or d.bottle<1 or d.hp>=d.get("max_hp",100):
			tell(id,"Yara için 1 kül ve 1 su gerekiyor.")
			return
		d.ash-=1
		d.bottle-=1
		d.hp=minf(d.get("max_hp",100),d.hp+Growth.heal(d,25))
		Growth.train(d,"med")
		tell(id,"Kül sabunuyla yara temizlendi · +25 can")
		return
	var action:=key.get_slice("/",0)
	if action=="house":
		var part:=key.get_slice("/",1)
		var turn:=key.get_slice("/",2)
		if not Build.PARTS.has(part) or turn not in ["0","1","2","3"]: return
		var plan:=Build.layout(self,p,part,turn.to_int(),d)
		if plan.error!="":
			tell(id,plan.error)
			return
		var cost:Array=Build.PARTS[part]
		d.wood-=cost[1]
		d.stone-=cost[2]
		record(["structure",part,plan.pos,plan.yaw])
		Growth.built(d,plan.pos)
		pressure.noise(plan.pos,4.)
		tell(id,cost[0]+" kuruldu")
		return
	if action in ["share","refill","upgrade","repair","stack","deposit","withdraw","operate","salvage"]:
		var group: Node
		match key.get_slice("/",1):
			"tent": group = tents
			"base": group = structures
			_: return
		var slot := key.get_slice("/",2)
		if not slot.is_valid_int() or slot.to_int()<0 or slot.to_int()>=group.get_child_count(): return
		var obj = group.get_child(slot.to_int())
		if obj.structure_type in Build.PARTS:
			if obj.position.distance_to(p.position)>4.65 or key.get_slice("/",3)!=Build.stamp(obj): return
			if obj.structure_type=="atv":
				if obj.get_meta("occupied",false):
					tell(id,"ATV kullanımda")
					return
				if action=="salvage" and not obj.state.items.is_empty():
					tell(id,"Önce bagajı boşalt")
					return
				if action=="operate":
					if obj.state.hp<=0 or d.has("cast"): return
					if obj.state.tank<=0:
						tell(id,"Sağ tık · Yakıt doldur")
						return
					Expedition.attach(p,obj)
					return
				if action=="refill":
					var kit:Dictionary=d.get("field_kit",{})
					if obj.state.tank>=1200.: return
					if d.get("unlimited",false): obj.state.tank=1200.
					elif kit.get("fuel",0)>0:
						kit.fuel-=1
						obj.state.tank=minf(1200.,obj.state.tank+600.)
					elif d.resin>0:
						d.resin-=1
						obj.state.tank=minf(1200.,obj.state.tank+120.)
					else:
						tell(id,"Yakıt veya reçineli odun gerekiyor")
						return
					tell(id,"ATV menzili · %d m"%obj.state.tank)
					return
			if action=="refill": return
			if action=="salvage":
				salvage(id,obj,d)
				return
			if action=="operate":
				var occupied_door:=threshold_busy(obj)
				tell(id,obj.operate(d,occupied_door))
				obj.refresh_module()
				camp_tick=0.
				return
			if action=="repair" and obj.state.hp<=0 and obj.structure_type in Build.EDGES and threshold_busy(obj): return
		elif obj.position.distance_to(p.position)>3.5: return
		if action=="share":
			if obj.structure_type!="chest" or obj.state.hp<=0: return
			obj.state.shared=not obj.state.get("shared",false)
			camp_tick=0.
			tell(id,"Üretime bağlandı · Tezgâh menzili 6 m" if obj.state.shared else "Üretime kapatıldı")
			return
		if action=="repair":
			var before:int=obj.state.hp
			tell(id,obj.repair_structure(d))
			if obj.state.hp>before:
				obj.state.hp=mini(obj.state.max_hp,obj.state.hp+roundi(30.*Growth.skill(d,"build"))+(20 if Growth.tier(d,1)>=3 else 0))
				obj.refresh_structure()
		elif action=="upgrade":
			var bag := combined(id)
			tell(id,obj.upgrade_structure(bag))
			commit_bag(id,bag)
		elif obj.structure_type in ["chest","atv"] and (obj.state.hp>0 or obj.structure_type=="atv"):
			var bag := combined(id)
			tell(id,Supply.transfer(action,bag,obj.state.items))
			commit_bag(id,bag)
		return
	var tent_action:=action in ["bed","garden","rest"]
	var grill_meat:=free_test and test_room and action=="test_meat"
	if grill_meat: action="cook"
	if tent_action or action in ["wood","wet","resin","stone","ash","cook","canopy","fuel"]:
		var group:Node=tents if tent_action else fires
		var index:=key.get_slice("/",1).to_int() if key.contains("/") else 0
		if index<0 or index>=group.get_child_count(): return
		var target=group.get_child(index)
		if target.position.distance_to(p.position)>3.5: return
		if tent_action and target.state.hp<=0: return
		if action!="rest":
			if grill_meat:
				if target.stage()!=0: return
				var meat_bag:Dictionary=d.duplicate()
				meat_bag.fish=0
				tell(id,target.interact(action,meat_bag))
				return
			tell(id,target.interact(action,d))
			return
		d.checkpoint=target.position+Vector3.UP*0.06
		d.stamina=float(d.get("max_stamina",100))
		if phase>=Visuals.DUSK:
			sleepers[id]=true
			var all_ready := true
			for peer in stats:
				if stats[peer].down>0 or not sleepers.has(peer) or not Survival.near(tents,session.get_player(peer).position,3.5):
					all_ready=false
			if all_ready:
				phase=0.025
				day+=1
				sleepers.clear()
				for peer in stats:
					var peer_data:Dictionary=stats[peer]
					var warm_sleep:bool=peer_data.hot>0
					for bed in tents.get_children():
						if bed.state.hp>0 and bed.position.distance_to(peer_data.checkpoint)<1 and bed.state.hot>0: warm_sleep=true
					peer_data.heat=100.0 if warm_sleep else 90.0
					peer_data.boost=0.0
					if peer_data.food>40 and peer_data.water>40: Growth.train(peer_data,"health",4)
					if peer_data.hot>0:
						peer_data.hot=maxf(0,peer_data.hot-60)
						if peer_data.hot==0: peer_data.flat+=1
					stats[peer].hp=minf(stats[peer].get("max_hp",100),stats[peer].hp+25)
					tell(peer,"Sabah oldu. Gün %d"%day)
				advance_camp(60.0)
			else:
				tell(id,"Uyumak için herkes çadırda E'ye bassın.")
		else: tell(id,"Doğuş noktası ayarlandı.")
		if id==1: save_camp()
		return
	if key.begins_with("eat/"):
		consume(id,key.get_slice("/",1))
		return
	if build or key=="tent" or Build.COST.has(key):
		var kind := "fire" if build else key
		var msg := Build.reason(self,p,kind,d)
		if msg!="":
			tell(id,msg)
			return
		var pos := Build.spot(p,kind)
		if Build.COST.has(kind):
			d.wood -= Build.COST[kind]
			record(["structure",kind,pos,p.rotation.y])
			tell(id,Build.LABELS[kind]+" kuruldu.")
		elif kind=="tent":
			if d.plank>0:
				d.plank-=1
				d.wood-=2
			else: d.wood-=5
			record(["tent",pos,p.rotation.y])
			tell(id,"Çadır hazır. Dinlenmek için E.")
		else:
			d.wood-=3
			d.stone-=2
			record(["fire",pos])
			tell(id,"Kamp ateşi yandı.")
		Growth.built(d,pos)
		pressure.noise(pos,3.)
		return
	if key.is_valid_identifier() and not gone.has(key):
		var obj = forest.get_node("Items").get_node_or_null(key)
		if obj and p.position.distance_to(obj.position)<=3.9:
			var loot: String=obj.get_meta("loot")
			if loot=="water": loot="bottle"
			if obj.has_meta("parcel"):
				if not take_parcel(id,obj): return
			elif obj.has_meta("contents"):
				var lock:=lock_hint(key)
				if lock!="":
					tell(id,lock)
					return
				var eye:Vector3=p.position+Vector3.UP*(1.1 if p.is_crouching else 1.6)
				var ray:=PhysicsRayQueryParameters3D.create(eye,obj.position+Vector3.UP*.4,1|8|16|32|256,[p.get_rid()])
				if not p.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(): return
				var bag:=combined(id)
				var summary:=PackedStringArray()
				var contents:Dictionary=obj.get_meta("contents")
				for item in contents:
					var amount:int=contents[item]
					if item in Craft.GEAR and bag.get(item,0)>0: continue
					bag[item]=bag.get(item,0)+amount
					summary.append("%s ×%d"%[Craft.NAMES[item],amount])
				var extras:Dictionary=obj.get_meta("field_items",{})
				for item in extras:
					summary.append("%s ×%d"%[forest.FIELD_ITEMS[item],extras[item]])
				if summary.is_empty() or Craft.mass(bag)>Craft.capacity(combined(id)):
					tell(id,"Ekipman zaten sende." if summary.is_empty() else "Çantada yer aç.")
					return
				commit_bag(id,bag)
				if not extras.is_empty():
					if not d.has("field_kit"): d.field_kit={}
					for item in extras:
						d.field_kit[item]=d.field_kit.get(item,0)+extras[item]
				stock_to(id," · ".join(summary))
			elif loot=="supplies":
				for mat in SUPPLIES: grant(id,mat,SUPPLIES[mat])
				tell(id,"+4 cevher · +3 kömür · +2 deri · +1 şerit")
			elif loot=="plants":
				grant(id,"herb",3)
				grant(id,"fiber",3)
				tell(id,"+3 şifalı ot · +3 lif")
			else:
				d[loot]+=1
				if loot=="berry":
					grant(id,"herb",1)
					tell(id,"+1 meyve · +1 şifalı ot")
			erase_item(key,true)
			for peer_id in stats:
				if peer_id!=1: erase_item.rpc_id(peer_id,key,true)

func lock_hint(key:String)->String:
	if test_room and (free_test or stats.get(multiplayer.get_unique_id(),{}).get("unlimited",false)): return ""
	if not forest.LOCKS.has(key): return ""
	var pair:Array=forest.LOCKS[key]
	var north:bool=pair[0] in gone
	var south:bool=pair[1] in gone
	if north and south: return ""
	if not north and not south: return "Kuzey + güney sandıkları 0/2"
	return "Güney sandığı kaldı 1/2" if north else "Kuzey sandığı kaldı 1/2"

func record(event: Array, persistent := true):
	if persistent: history.append(event)
	apply_event(event)
	for id in stats:
		if id!=1: apply_event.rpc_id(id,event)

@rpc("authority","call_remote","reliable")
func apply_event(event: Array):
	match event[0]:
		"assembly":
			assembly=event[1]
			ballots=event[2].duplicate()
		"ending":
			ending=event[1]
			ballots.clear()
			if running and event.size()>2 and event[2]:
				ui.show_outcome(ending)
				forest.finale(ending,sound)
		"mimic_tell":
			if echo.visible: echo.reveal=1.65
		"fright":
			if running and session.get_local_player().position.distance_to(event[2])<=48.:
				play_fright(event[1],event[2],event[3],event[4])
		"zone_cue":
			var local=session.get_local_player()
			if not local or local.position.distance_to(forest.valley.zones[event[1]])>42.: return
			if event[1]=="radio":
				radio_signal()
				if running and players.has_node(str(event[3])): players.get_node(str(event[3])).rig.radio_time=1.65
				if event[3]==multiplayer.get_unique_id():
					ui.omen("Telsizden kendi sesin geliyor…" if event[2] else "Parazit arasında kesik bir sinyal…")
			elif event[1] in ["snow","helipad"]:
				if not echo.visible:
					forest.fog_figure(event[1],event[2],event[3])
					if event[1]=="snow":
						var sites=forest.stream.sites
						var zone=sites.active_zones.get("snow")
						if zone:
							var path:Vector3=local.global_position.direction_to(event[2])
							for j in 5:
								var trace:=Node3D.new()
								zone.add_child(trace)
								trace.set_meta("persistent",false)
								var at:Vector3=forest.valley.seat(event[2]-path*(.68*j))
								trace.global_position=at
								trace.global_basis=forest.valley.slope(at)*Basis(Vector3.UP,atan2(-path.x,-path.z))
								trace.translate_object_local(Vector3(.105 if j%2 else -.105,0,0))
								echo.snow_print(trace)
								var fade:=trace.create_tween()
								fade.tween_interval(5.+j*.23)
								fade.tween_property(trace,"scale",Vector3.ONE*.01,.58)
								fade.tween_callback(trace.queue_free)
			elif event[1]=="facility":
				forest.stream.sites.blackout()
			elif event[1]=="village":
				forest.stream.sites.window_event()
			elif event[1]=="cave":
				if not event[2]: sound.whistle(forest.valley.zones.cave+Vector3(0,1.5,-4))
				ui.omen("Mağaradan bir yardım çağrısı geliyor…")
		"site": forest.stream.sites.toggle(event[1],event[2],running)
		"ping": ui.mark_ping(event[1],event[2])
		"parcel":
			var key: String = event[2]
			var model: String = "water" if key=="bottle" else key
			if model not in ["stone","wood","water","berry","raw","cooked"]: model="stone"
			forest.item(event[1],model,event[3])
			var parcel=forest.get_node("Items/R%d"%event[1])
			parcel.set_meta("parcel",key)
			parcel.set_meta("tool_state",event[4])
			if model=="stone" and key!="stone":
				parcel.remove_from_group("stone")
				parcel.get_node("Stone").hide()
				preload("res://scripts/models.gd").part(parcel,"Crate").scale=Vector3.ONE*.55
		"impact":
			if forest.nodes.has(event[1]):
				var target=forest.nodes[event[1]]
				var striker=session.get_player(event[3])
				if striker and not striker.is_multiplayer_authority():
					striker.harvest_pose(event[4],target.get_meta("kind")=="rock")
				Harvest.impact(target,event[2],event[4]*.4)
			if multiplayer.get_unique_id() == event[3]:
				session.get_local_player().impact_feedback(event[4])
		"cut": forest.fell(event[1],running)
		"drop":
			forest.item(event[1],event[2],event[3])
			# İki et düşüşünden birine deri ve kemik ekle. Kayıt kimlikleri değişmez.
			if event[2]=="raw" and event[1]%2==0:
				var bundle=forest.get_node("Items/R%d"%event[1])
				bundle.set_meta("loot","carcass")
				var shapes=preload("res://scripts/shapes.gd")
				shapes.box(bundle,Vector3(0,.035,0),Vector3(.65,.06,.44),Color("763e24"))
				shapes.cone(bundle,Vector3(0,.14,.18),.035,.035,.39,Color("efdfbb")).rotation.z=PI/2
				for side in [-1,1]:
					shapes.rock(bundle,Vector3(side*.19,.14,.18),Vector3(.12,.14,.1),Color("efdfbb"))
		"fire": ignite(event[1])
		"remove_module":
			var old=structures.get_child(event[1])
			structures.remove_child(old)
			old.queue_free()
		"structure":
			var obj := Structure.new()
			obj.structure_type = event[1]
			obj.position = event[2] if obj.structure_type in Build.PARTS else forest.valley.seat(event[2])
			obj.rotation.y = event[3]
			structures.add_child(obj)
		"tent":
			var tent := TENT.instantiate()
			tent.position=forest.valley.seat(event[1])
			tent.rotation.y=event[2]
			tents.add_child(tent)

func drops(pos: Vector3,kind: String,count: int):
	for i in count:
		next_item+=1
		var v := pos+Vector3.RIGHT.rotated(Vector3.UP,TAU*i/count)*1.07
		v.y=forest.valley.height(v)
		record(["drop",next_item,kind,v])

func grant(id:int,item:String,n:int):
	stores[id][item]=stores[id].get(item,0)+n

func preferred(id:int,weapon:String)->bool:
	var alt:="sword" if weapon=="sabre" else "bow"
	var slot:="melee" if weapon=="sabre" else "ranged"
	return stores[id].get(weapon,0)>0 and (stats[id].get(slot,weapon)==weapon or stores[id].get(alt,0)==0)

func bite(id:int,origin:Vector3,damage:int)->int:
	var d:Dictionary=stats[id]
	var p=session.get_player(id)
	var dir:Vector3=origin-p.position
	dir.y=0.
	var front:bool=(-p.basis.z).dot(dir.normalized())>=.5
	var raised:bool=front and d.get("block_time",0.)>0.
	var parry:bool=raised and d.block_time>=.41
	d.bite_guard=.65
	if raised:
		d.block_time=0.
		if parry:
			d.counter=1.4
			d.hit_wait=0.
			tell(id,"Zamanında savunma · Karşı vuruş!")
			return 0
	if stores[id].get("bracer",0)>0: d.counter=1.4
	var loss:=maxi(1,damage-armor(id,front))
	if raised: loss=maxi(1,ceili(loss*(.3 if stores[id].get("shield",0)>0 else .6)))
	d.hp=maxf(0.,d.hp-loss)
	RootStory.train(d,"shell",10.)
	if not raised: Survival.wound(d,stores[id].get("bandage",0))
	return loss

func armor(id:int,front:=true) -> int:
	var pack:Dictionary=stores[id]
	var reduction:=4 if front and pack.get("shield",0)>0 else 0
	reduction+=8 if pack.get("mail",0)>0 else 5 if pack.get("vest",0)>0 else 0
	reduction+=3 if pack.get("bracer",0)>0 else 2 if pack.get("wrap",0)>0 else 0
	if stats[id].get("field_kit",{}).get("military",0)>0: reduction+=2
	var shell:=0
	if stats[id].get("strain","")=="shell": shell=2+floori(stats[id].get("adapt_shell",0.)/50.)
	return mini(15,reduction)+shell+(3 if Growth.tier(stats[id],2)>=3 else 0)

func shoot(id:int,p,d:Dictionary):
	var longbow:bool=preferred(id,"longbow")
	if (not longbow and stores[id].get("bow",0)<1) or stores[id].get("arrow",0)<1:
		tell(id,"Yay ve av oku gerekiyor.")
		return
	if d.hit_wait>0 or d.stamina<10: return
	var origin:Vector3=p.global_position+Vector3.UP*(1. if p.is_crouching else 1.65)
	var pitch:float=p.get_node("Head").rotation.x if id==1 else p.pitch
	var direction:Vector3=-p.global_basis.rotated(p.global_basis.x,pitch).z
	var query:=PhysicsRayQueryParameters3D.create(origin,origin+direction*(36 if longbow else 24),255|256|512,[p.get_rid()])
	var hit:Dictionary=p.get_world_3d().direct_space_state.intersect_ray(query)
	d.hit_wait=(1.25 if longbow else 1.)*(0.765 if d.get("hero",-1)==0 else 0.85)*(1.-.2*Growth.skill(d,"combat"))*(.85 if Growth.tier(d,2)>=2 else 1.)
	pressure.noise(p.position,3.)
	d.stamina-=10
	stores[id].arrow-=1
	wildlife.startle(origin,9.)
	Hunt.hear(self,p.position,14.,3.)
	echo.mind.sound(id,p.position,14.,"Yay")
	if not hit.is_empty() and hit.collider.get_parent()==wildlife:
		wildlife.hit(hit.collider,id,3 if longbow else 2)
	elif not hit.is_empty() and hit.collider==echo: echo.repel()
	elif not hit.is_empty() and hit.collider.get_parent()==enemies:
		hit_wolf(id,hit.collider,direction,3 if longbow else 2)
	else: tell(id,"Ok boşa gitti.")

func hit_wolf(id:int,target,dir:Vector3,power:int):
	if target.charge>0.:
		target.charge=0.
		target.ability=6.
	target.hp-=power
	target.kick=dir.normalized()*8
	if target.hp<=0:
		Growth.train(stats[id],"combat",3)
		Growth.award(stats[id],30)
		drops(target.position,"raw",2)
		if target.archetype=="alpha":
			for other in enemies.get_children():
				if other!=target and other.position.distance_to(target.position)<18.:
					other.retreat_left=4.
					other.noise=target.position
		grant(id,"strap",1)
		grant(id,"hide",2)
		enemies.remove_child(target)
		target.queue_free()
		tell(id,"+2 deri, +1 şerit · Çiğ et düştü.")
	else: tell(id,target.title())

func strike(id: int,key: String):
	var d: Dictionary=stats[id]
	if d.hit_wait>0 or d.stamina<10 or not key.is_valid_identifier(): return
	var p = session.get_player(id)
	var target = forest.nodes.get(key)
	if key=="Echo" and echo.visible: target=echo
	if not target: target=enemies.get_node_or_null(key)
	if not target: target=wildlife.animals.get(key)
	if not target or p.position.distance_to(target.position)>3.55: return
	var dir: Vector3=target.position-p.position
	dir.y=0
	if dir.length()>0.8 and dir.normalized().dot(-p.basis.z)<0.45: return
	var kind: String = target.get_meta("kind", "")
	if target==echo and echo.clear_line(p):
		d.hit_wait=.43
		d.stamina-=10
		echo.repel()
		return
	if kind=="animal":
		var eye:Vector3=p.position+Vector3.UP*(1. if p.is_crouching else 1.45)
		if not wildlife.clear_path(eye,target.position+Vector3.UP*target.TYPES[target.species][3]): return
		var cut:bool=preferred(id,"sabre") and d.stamina>=14
		d.hit_wait=.57 if cut else .5
		d.stamina-=14 if cut else 10
		wildlife.hit(target,id,3 if cut else 2 if stores[id].get("sword",0)>0 else 1)
		return
	if kind not in ["wolf", "rock", "pine", "log"]: return
	if kind == "wolf":
		if target.blocked_by_structure(p): return
		var heavy:bool=preferred(id,"sabre") and d.stamina>=14
		var riposte:bool=d.get("counter",0.)>0.
		d.hit_wait=(.57 if heavy else .43)*(1.-.2*Growth.skill(d,"combat"))
		d.stamina-=14 if heavy else 10
		var power:=3 if heavy else 2 if stores[id].get("sword",0)>0 else 1
		if riposte:
			d.counter=0.
			power+=2
		hit_wolf(id,target,dir,power)
		return
	var state := Tools.tool_state(d, stores[id], kind)
	if not state.is_empty() and state.durability <= 0:
		tell(id, "Alet kırık · [K] Tamir")
		return
	var hit_pos: Vector3 = p.hit_position(target)
	var sweet := Harvest.sweet(target, hit_pos)
	var boost := Harvest.SWEET_MULTIPLIER if sweet else 1.0
	var tier: String = state.get("tier", "")
	var efficiency: float = Tools.TOOLS[tier][1] if tier else 1.0
	if tier: state.durability -= 1
	d.hit_wait = Tools.harvest_duration(tier, sweet)
	if kind!="rock": d.hit_wait*=(1.-.25*Growth.skill(d,"wood"))*(.85 if Growth.tier(d,1)>0 else 1.)
	d.stamina -= 10.-(3.*Growth.skill(d,"ore") if kind=="rock" else 0.)
	pressure.noise(p.position,1.6)
	if not hit_pos.is_finite(): hit_pos = target.global_position + Vector3.UP * .6
	# Geçici efektleri kayıt ve geç katılım geçmişine ekleme.
	record(["impact", key, hit_pos, id, d.hit_wait], false)
	wildlife.startle(hit_pos,15.)
	echo.mind.sound(id,hit_pos,32. if kind=="rock" else 27.,"Kazma" if kind=="rock" else "Balta")
	Hunt.hear(self,hit_pos,32. if kind=="rock" else 27.,4.6)
	var cost: int = {"pine":4,"rock":3,"log":2}[kind]
	var improved := tier == "pick" if kind == "rock" else not tier.is_empty()
	damage[key] = damage.get(key, 0.0) + (2 if improved else 1) * boost
	if damage[key] < cost:
		var label := "Kazma" if tier == "pick" else "Balta"
		var status := " ★ +%50" if sweet else ""
		if state.get("durability",1)==0: status += " · Kırıldı [K]"
		tell(id, "%s   •   %.1f / %d%s"%[label,damage[key],cost,status])
		return
	var pos: Vector3 = target.position
	var loot: Dictionary = Outcrop.LOOT[target.get_meta("ore_type")] if kind == "rock" else {"fiber":3,"hard":1}
	damage.erase(key)
	record(["cut",key])
	Growth.train(d,"ore" if kind=="rock" else "wood",2)
	Growth.train(d,"power")
	Growth.award(d,20 if kind=="rock" else 15 if kind=="pine" else 8)
	var labels := {"fiber":"lif","hard":"sert odun","ore":"cevher","coal":"kömür","sulfur":"kükürt"}
	var lines: PackedStringArray = []
	for item in loot:
		var amount := roundi(loot[item] * efficiency)
		grant(id, item, amount)
		lines.append("+%d %s" % [amount, labels[item]])
	var bonus: String = {"pine":"resin","rock":"flat","log":"wet"}[kind]
	d[bonus] += 1
	lines.append("+1 " + str({"pine":"reçineli odun","rock":"düz taş","log":"yaş odun"}[kind]))
	drops(pos, "stone" if kind == "rock" else "wood", roundi(cost * efficiency))
	tell(id, " · ".join(lines) + "\n[E] Yerdeki malzemeleri topla")

const REEL_TIME:=1.65
const LIMIT_FISH:=6

func fishing_tick(id:int,p,d:Dictionary,dt:float):
	if not d.has("cast"): return
	var line:Dictionary=d.cast
	if d.hp<=0 or d.down>0 or p.position.distance_to(line.origin)>1.5 or forest.valley.shore(p.position)!=line.site:
		d.erase("cast")
		return
	line.wait-=dt
	if line.wait< -REEL_TIME:
		d.erase("cast")
		tell(id,"Balık kaçtı. Şamandıra batınca Q'ya bas.")

func angle_line(id:int,p,d:Dictionary):
	var site:int=forest.valley.shore(p.position)
	if site<0:
		d.erase("cast")
		return
	wildlife.new_day()
	var key:=str(site)
	var caught:int=wildlife.stock.get(key,0)
	if caught>=LIMIT_FISH:
		d.erase("cast")
		tell(id,"Sürü dağıldı. Yarın tekrar gel.")
		return
	if d.has("cast"):
		var line:Dictionary=d.cast
		d.erase("cast")
		if line.site!=site or p.position.distance_to(line.origin)>1.5: return
		if line.wait>0. or line.wait< -REEL_TIME:
			tell(id,"Erken çektin. Şamandırayı izle.")
			return
		if Craft.mass(combined(id))+Craft.MASS.fish>Craft.capacity(combined(id)):
			tell(id,"Çantada yer yok.")
			return
		wildlife.stock[key]=caught+1
		d.fish+=1
		Growth.train(d,"wild",2)
		Growth.award(d,12)
		d.fish_total=d.get("fish_total",0)+1
		stock_to(id,"+1 Alabalık · Ateşte [E] ile pişir")
		return
	if not d.get("rod",false):
		if d.wood<2 or stores[id].get("fiber",0)<3:
			tell(id,"Olta için 2 odun ve 3 lif gerekli.")
			return
		d.wood-=2
		stores[id].fiber-=3
		d.rod=true
		stock_to(id,"Olta hazır · Suya dön ve [Q] ile at")
		return
	var water:Vector3=forest.valley.pools[site]
	var aim:Vector3=water-p.position
	aim.y=0
	if (-p.basis.z).dot(aim.normalized())<.64:
		tell(id,"Oltayı atmak için suya dön.")
		return
	var bobber:=water-aim.normalized()*2.+Vector3.UP*.1
	if not wildlife.clear_path(p.position+Vector3.UP*1.3,bobber+Vector3.UP*.1):
		tell(id,"Önünde engel var.")
		return
	var dice:=RandomNumberGenerator.new()
	var turn:int=d.get("cast_count",0)+1
	d.cast_count=turn
	dice.seed=session.world_seed ^ (site*3109+day*7717+turn*541+id)
	d.cast={"wait":dice.randf_range(2.3,5.4),"site":site,"origin":p.position,"bobber":bobber}

func rain() -> bool:
	return (phase>0.395 and phase<0.473) or (phase>0.68 and phase<0.81)

func player_snapshot(id: int) -> Dictionary:
	var data: Dictionary=stats[id].duplicate(true)
	data.erase("cast")
	data.erase("counter")
	data.erase("block_time")
	data.erase("guard_wait")
	data.erase("face_pitch")
	data.erase("unlimited")
	if data.erase("explore"):
		data.practice=data.before_test
		data.erase("before_test")
	return {"valley":true,"mimic_memory":echo.mind.remember(id),"stats":data,"inventory":stores[id].duplicate(true),
		"order":orders.get(id,{}).duplicate(true),"position":session.get_player(id).position}

func restore_player(id: int, entry: Dictionary):
	echo.mind.recall(id,entry.get("mimic_memory",{}))
	var data: Dictionary=entry.stats
	data.face_trust=echo.mind.trust(id)
	data.merge(Survival.fresh())
	data.erase("explore")
	data.erase("cast")
	data.erase("before_test")
	data.erase("unlimited")
	if not test_room: data.practice=false
	stats[id]=data
	Growth.assign(data,stats)
	stores[id]=entry.inventory
	if stores[id].has("plank"):
		data.plank+=stores[id].plank
		stores[id].erase("plank")
	if not entry.order.is_empty(): orders[id]=entry.order
	if free_test:
		supply_test(id)
		if data.practice: Survival.refill_test(data)
	data.checkpoint=forest.valley.seat(data.checkpoint)+Vector3.UP*.06
	var restored:Vector3=entry.get("position",data.checkpoint)
	var base:float=forest.valley.height(restored)
	if not Build.supported_height(self,restored):
		restored.y=clampf(restored.y,base+.02,base+1.75) if entry.get("valley",false) else base+.06
	forest.stream.ensure(restored)
	session.get_player(id).position=restored

func _notification(what:int):
	if what==NOTIFICATION_WM_CLOSE_REQUEST and running and not closing and multiplayer.is_server():
		save_camp(true)

func leave_camp():
	if running and multiplayer.is_server() and not save_camp(true):
		ui.omen("Kayıt başarısız. Çıkış iptal edildi.")
		return
	reset("Kamptan ayrıldın.")

func autosave(delta:float):
	if not running or closing or not multiplayer.is_server(): return
	save_timer-=delta
	if save_timer<=0.: save_camp(true)

func save_camp(automatic:=false)->bool:
	if not multiplayer.is_server() or not running or not stats.has(1): return false
	save_timer=SAVE_INTERVAL
	var roster:=offline_players.duplicate(true)
	for id in stats:
		roster[profiles[id]]=player_snapshot(id)
	wildlife.new_day()
	var snapshot_data:={"root_hp":story.hp,"nest_hp":encounters.health,"nest_days":encounters.guards,"pressure":pressure.snapshot(),"mimic_den":den.snapshot(),"clearings":forest.valley.clearings,"taken":wildlife.taken,"fish_stock":wildlife.stock,"version":1,"test_room":test_room,"seed":session.world_seed,"phase":phase,"day":day,
		"history":history,"gone":gone,"next_item":next_item,"camp":camp_state(),"players":roster}
	if free_test and test_room: snapshot_data["free_test"]=true
	if Session.write_world(save_path,snapshot_data)!=OK:
		save_timer=30.
		tell(1,"Kamp kaydedilemedi. 30 sn sonra yeniden denenecek.")
		return false
	if not automatic: tell(1,"Kamp kaydedildi.")
	return true

func load_camp(unlimited:=false):
	if running or closing or deadline>0 or not multiplayer.is_server(): return
	var save:=Session.read_world(save_path)
	var recovered:=save.is_empty()
	if recovered: save=Session.read_world(save_path+".bak")
	if save.is_empty():
		ui.status.text="Kayıt eksik veya bozuk."
		return
	var sandbox:bool=save.get("test_room",save_path==Session.TEST_SAVE)
	if save_path in [Session.SAVE,Session.TEST_SAVE] and sandbox!=(save_path==Session.TEST_SAVE):
		ui.status.text="Kayıt ile oda türü uyuşmuyor."
		return
	start(true,"",sandbox,save.seed,sandbox and (unlimited or save.get("free_test",false)),save.get("clearings",false))
	if not running: return
	phase=save.phase
	day=save.day
	wildlife.today=day
	wildlife.taken=save.get("taken",{})
	wildlife.stock=save.get("fish_stock",{})
	history=save.history
	for event in history:
		if event[0]=="cut": forest.fell(event[1],false)
		else: apply_event(event)
	for key in save.gone: erase_item(key)
	next_item=save.next_item
	sync_camp(save.camp)
	story.restore(save)
	encounters.health=save.get("nest_hp",{})
	encounters.guards=save.get("nest_days",{})
	pressure.restore(save.get("pressure",{}))
	pressure.scan(self,0.)
	den.restore(self,save.get("mimic_den",{}))
	offline_players=save.players
	restore_player(1,offline_players.host)
	offline_players.erase("host")
	stock_to(1)
	tell(1,"Son sağlam yedek açıldı." if recovered else "Kampa döndün.")


@rpc("authority","call_local","reliable")
func erase_item(key: String,animate:=false):
	gone.append(key)
	var obj = forest.get_node("Items").get_node_or_null(key)
	if obj:
		if animate and key in RECORDS and running and ending==0:
			ui.omen("Yeni kayıt   •   "+RECORDS[key][0]+"   [P]")
		if animate and obj.has_node("SupplyChest"):
			preload("res://scripts/supply.gd").open(obj,forest.get_node("Terrain"))
		forest.get_node("Items").remove_child(obj)
		obj.queue_free()

# Mevcut ateşin yakıt, pişirme ve ışık döngüsü tek kaynaktan yürür.
class Hearth extends "res://scenes/buildings/campfire.gd":
	var airflow:=Vector3.ZERO

	func update_airflow():
		super.update_airflow()
		if not sky: return
		var level:int=sky.get_parent().lod_quality
		var cam:=get_viewport().get_camera_3d()
		var far:=cam and global_position.distance_squared_to(cam.global_position)>1024.
		var count:int=7 if far else [10,19,31][level]
		if smoke.amount!=count: smoke.amount=count
		wind_tick=.24 if far else .1
		airflow=airflow.lerp(drift,1.-exp(-wind_tick*6.))
		drift=airflow
		var flow:=Vector2(drift.x,drift.z)
		for mat in flame_materials:
			mat.set_shader_parameter("wind_vec",flow)
		for j in sparks.size(): sparks[j].visible=not far and j<4+level*4

@rpc("authority","call_local","reliable")
func ignite(pos: Vector3):
	var fire := FIRE.instantiate()
	# Sahne betiğinin henüz ağaca eklenmemiş sundurmasını serbest bırak.
	fire.canopy.free()
	fire.set_script(Hearth)
	fire.position = forest.valley.seat(pos)
	fires.add_child(fire)

func eat(kind: String="berry"):
	var p = session.get_local_player()
	submit(p.position,p.rotation.y,"eat/"+kind,false)

func consume(id: int,kind: String="berry"):
	var d: Dictionary=stats[id]
	if kind=="cooked" and d.cooked<1 and d.grilled>0: kind="grilled"
	if kind=="grilled" and d.grilled>0:
		d.grilled-=1
		d.food=minf(100.,d.food+50.)
		d.water=minf(100.,d.water+12.)
		d.boost=maxf(35.,d.boost)
		d.last_food="cooked"
		d.food_serial=d.get("food_serial",0)+1
		tell(id,"Izgara alabalık · +50 tokluk, +12 su")
		return
	if kind not in ["berry","bottle","cooked","burnt"] or d[kind]<1:
		tell(id,"Çantanda kalmadı.")
		return
	if kind=="burnt":
		d.last_food="burnt"
		d.food_serial=d.get("food_serial",0)+1
		d.burnt-=1
		d.food=minf(100,d.food+9)
		d.water=maxf(0,d.water-20)
		tell(id,"Yanmış et · +9 tokluk, −20 su")
		return
	if kind=="cooked":
		d.stamina=float(d.get("max_stamina",100))
		d.exhausted=false
		d.boost=45.0
	elif (kind=="bottle" or d.food>=99) and (kind=="cooked" or d.water>=99):
		tell(id,"Şu an ihtiyacın yok.")
		return
	d[kind]-=1
	d.last_food=kind
	d.food_serial=d.get("food_serial",0)+1
	d.food=minf(100,d.food+{"berry":32,"cooked":65,"bottle":0}[kind])
	d.water=minf(100,d.water+{"berry":40,"cooked":0,"bottle":70}[kind])
	tell(id,{"berry":"Meyve yedin.","cooked":"45 sn dayanıklılık bonusu!","bottle":"Su içtin."}[kind])

func tell(id: int, msg: String):
	if id == 1:
		feedback(msg)
	else:
		feedback.rpc_id(id,msg)

@rpc("authority","call_remote","reliable")
func feedback(msg: String):
	notice = msg
	remaining = 5. if msg.begins_with("◇") else 2.0

# Olaylar oyun saatindeki dilimlerden türetilir. Yalnız sunucu seçim yapar.
const HORROR_POOL:=["tent_steps","dying_fire","silence","door_knocks","window","double",
	"radio","carving","mist","parcel","cave","zipper"]
var director_slot:=-1
var planned_slot:=-1
var start_offset:=0.
var director_rng:=RandomNumberGenerator.new()
var last_fright:=""
var quiet_left:=0.
var stillness:=0.
var zone_cooldown:={}

func direct_horror(dt:float):
	quiet_left=maxf(0.,quiet_left-dt)
	# Echo kendi rastgele gecesini başlatmasın. F7 denemesi ve aktif takip korunur.
	if not echo.visible and not echo.demo:
		echo.night=day
		echo.wait=INF
	var slots:=2 if day==1 else 6
	var progress:float=(phase-Visuals.DUSK)/(1.-Visuals.DUSK)
	if progress<0.: return
	var index:=mini(slots-1,floori(progress*slots))
	var serial:=day*8+index
	if serial==director_slot: return
	var dice:=director_rng
	if planned_slot!=serial:
		planned_slot=serial
		dice.seed=session.world_seed ^ (serial*104729)
		start_offset=dice.randf_range(.22,.64)
	var start:=start_offset
	var offset:=progress*slots-index
	if offset<start: return
	director_slot=serial
	if offset>start+.06 or quiet_left>0. or echo.visible: return
	var choices:=HORROR_POOL.duplicate()
	if day>=3: choices.append_array(["embers","exchange","fifth","knock","veil","mine"])
	if day>=5: choices.append_array(["seat","sleeper","reverse"])
	if day>=8: choices.append("blackout")
	if day>=11 and dice.randf()<.25: choices.append_array(["grave","twins"])
	var ids:=stats.keys()
	ids.sort()
	if ids.is_empty(): return
	var first:=dice.randi_range(0,ids.size()-1)
	if day>=3 and dice.randf()<.68:
		for i in ids.size():
			if echo.mind.priority(ids[i])>echo.mind.priority(ids[first]): first=i
	while not choices.is_empty():
		var kind:String=choices.pop_at(dice.randi_range(0,choices.size()-1))
		if kind==last_fright or kind in recent: continue
		if day==1 and kind not in ["silence","dying_fire","tent_steps","carving"]: continue
		for j in ids.size():
			var id:int=ids[(first+j)%ids.size()]
			if stats[id].down>0 or stats[id].get("explore",false): continue
			if try_fright(kind,id,dice):
				last_fright=kind
				recent.append(kind)
				if recent.size()>2: recent.pop_front()
				quiet_left=18. if companion(id) else 44.
				return

func unguarded(at:Vector3)->bool:
	for peer in stats:
		if stats[peer].down<=0 and at.distance_squared_to(session.get_player(peer).position)<36.: return false
	return true

func disturb_camp(kind:String,id:int)->bool:
	var data:Dictionary=stats[id]
	if ending==3 or day==sabotage_day or data.practice or data.down>0 or data.get("explore",false): return false
	if day+phase-data.get("observed_since",day+phase)<2+id%2: return false
	var anchor:Node3D
	var here:Vector3=session.get_player(id).position
	if kind=="embers":
		for fire in fires.get_children():
			if fire.state.left<=0. or fire.state.left>28. or fire.state.get("covered",false) or fire.state.meat>=0.: continue
			if here.distance_to(fire.position)>26. or not unguarded(fire.position): continue
			fire.state.left=0.
			fire.state.ash+=2
			anchor=fire
			break
	else:
		for box in structures.get_children():
			if box.structure_type!="chest" or box.state.hp<=0 or box.state.items.is_empty(): continue
			if here.distance_to(box.position)>26. or not unguarded(box.position): continue
			if not anchor:
				anchor=box
				continue
			if anchor.state.items==box.state.items or box.position.distance_to(anchor.position)>12.: continue
			var stored:Dictionary=box.state.items
			box.state.items=anchor.state.items
			anchor.state.items=stored
			sabotage_day=day
			break
		if sabotage_day!=day: return false
	if not anchor: return false
	sabotage_day=day
	camp_tick=0.
	record(["fright",kind,anchor.position,0.,""],false)
	return true

func ambush_point(id:int,fallback:Vector3)->Vector3:
	var road:Array=tracks.get(id,[]).duplicate()
	for key in echo.mind.profile(id).cells:
		var point:=Vector3(key)*5.+Vector3.ONE*2.5
		if echo.mind.heat(id,point)<1.45 or maxf(absf(point.x),absf(point.z))>limit-2.: continue
		road.append(forest.valley.seat(point))
	var here:Vector3=session.get_player(id).position
	var best:=fallback
	var score:=-INF
	for j in road.size():
		var spot:Vector3=road[j]
		var distance:=here.distance_to(spot)
		if distance<9. or distance>17.: continue
		var rating:float=-absf(distance-12.)+echo.mind.heat(id,spot)*2.
		for k in j:
			if spot.distance_squared_to(road[k])<16.: rating+=5.
		for other in stats:
			if other!=id: rating+=.5*minf(18.,spot.distance_to(session.get_player(other).position))
		if rating<=score or not unguarded(spot) or not forest.clear_at(spot,.8): continue
		best=forest.valley.seat(spot)
		score=rating
	return best

func try_fright(kind:String,id:int,dice:RandomNumberGenerator)->bool:
	if not multiplayer.is_server() or not running or not stats.has(id): return false
	var p:Node3D=session.get_player(id)
	if not is_instance_valid(p): return false
	var d:Dictionary=stats[id]
	var origin:=p.position
	var angle:=p.rotation.y+dice.randf_range(-.36,.36)
	var forward:=Vector3.FORWARD.rotated(Vector3.UP,angle)
	var v=forest.valley
	var payload:=""
	match kind:
		"knock","blackout":
			if kind=="blackout" and (ending==3 or d.practice or day==sabotage_day): return false
			var found:=false
			for obj in structures.get_children():
				if obj.state.hp<=0 or obj.position.distance_to(p.position)>19.: continue
				if kind=="knock" and obj.structure_type not in ["door","window"]: continue
				if kind=="blackout":
					if obj.structure_type!="generator" or obj.state.power<=0. or not unguarded(obj.position): continue
					var victim=obj
					var score:=0.
					for panel in structures.get_children():
						if panel.structure_type!="fuse" or not panel.state.lit or panel.position.distance_to(obj.position)>12. or not unguarded(panel.position): continue
						var habit:float=echo.mind.heat(id,panel.position)
						if habit>score:
							victim=panel
							score=habit
					victim.set_meta("outage",8.)
					origin=victim.position
					sabotage_day=day
				if kind=="knock": origin=obj.position
				found=true
				break
			if not found: return false
		"veil","grave","twins","reverse","seat","sleeper","mine":
			if day+phase-d.get("observed_since",day+phase)<2+id%2: return false
			if kind=="mine" and d.get("zone_id","")!="mine": return false
			if kind=="veil" and d.get("zone_id","") not in ["falls","snow","helipad"]: return false
			if kind=="seat" and not d.warm: return false
			if kind=="sleeper" and not d.sheltered: return false
			origin=v.seat(origin+forward*(6. if kind in ["grave","seat","sleeper"] else 10.))
			if maxf(absf(origin.x),absf(origin.z))>limit-2. or not forest.clear_at(origin,1.): return false
			var event:=["fright",kind,origin,angle,str(id)]
			if kind in ["grave","twins","sleeper"]:
				if id==1: apply_event(event)
				else: apply_event.rpc_id(id,event)
			else: record(event,false)
			return true
		"fifth":
			if day+phase-d.get("observed_since",day+phase)<2+id%2: return false
			var found:=false
			for fire in fires.get_children():
				if fire.heat()<=0 or fire.position.distance_to(p.position)>12.: continue
				origin=v.seat(fire.position+forward*1.15)
				found=true
				break
			if not found: return false
		"embers","exchange": return disturb_camp(kind,id)
		"tent_steps","zipper","parcel":
			var anchor:Node3D
			var best:=14.
			var group=fires if kind=="parcel" and tents.get_child_count()==0 else tents
			for obj in group.get_children():
				var distance:=p.position.distance_to(obj.position)
				if distance<best and obj.state.get("hp",1)>0:
					best=distance
					anchor=obj
			if not anchor: return false
			angle=anchor.rotation.y
			origin=anchor.position
			if kind=="parcel": origin=v.seat(origin+anchor.basis*Vector3(1.6,0,2.1))
		"door_knocks":
			origin=v.lodge+Vector3(0,1.3,3)
			if origin.distance_to(p.position)>18.: return false
		"window","cave","mist","radio":
			var key:String={"window":"village","cave":"cave","radio":"radio","mist":d.get("zone_id","")}[kind]
			if kind=="mist" and key not in ["snow","helipad"]: return false
			if kind=="radio" and (ending==2 or not voice.can_imitate(id)): return false
			if p.position.distance_to(v.zones[key])>24.: return false
			return zone_fright(key,p,id,d)
		"dying_fire":
			origin=v.seat(origin+forward*dice.randf_range(18.,29.))
			if not forest.clear_at(origin,.65): return false
		"carving":
			var best:=12.
			var tree:Node3D
			for body in forest.nodes.values():
				if body.get_meta("kind","")!="pine": continue
				var dist:=p.position.distance_to(body.position)
				if dist<best and forward.dot(p.position.direction_to(body.position))>.15:
					best=dist
					tree=body
			if not tree: return false
			origin=tree.position
			angle=atan2(p.position.x-origin.x,p.position.z-origin.z)
			payload=Tools.teammate_name(id).to_upper()
		"double":
			if echo.visible or echo.demo or phase<Visuals.DUSK: return false
			var faces:=[]
			for peer in stats:
				if peer==id and stats.size()>1: continue
				if stats[peer].down>0 or stats[peer].get("explore",false): continue
				if day+phase-stats[peer].get("observed_since",day+phase)>=2+peer%2: faces.append(peer)
			if faces.is_empty(): return false
			faces.sort()
			var at:=ambush_point(id,v.seat(origin+forward*12.))
			if maxf(absf(at.x),absf(at.z))>limit-2. or not forest.clear_at(at,.8): return false
			for actor in players.get_children():
				if actor.position.distance_to(at)<5.: return false
			echo.victim=id
			echo.disguise(faces[dice.randi_range(0,faces.size()-1)])
			echo.injured=echo.mask_id!=id
			echo.position=at
			echo.last=at
			echo.rotation.y=atan2(at.x-origin.x,at.z-origin.z)
			echo.active(true)
			echo.begin_watch(p.position)
			return true
		"silence": pass
		_: return false
	if maxf(absf(origin.x),absf(origin.z))>limit: return false
	record(["fright",kind,origin,angle,payload],false)
	return true

func zone_fright(key:String,p:Node3D,id:int,data:Dictionary)->bool:
	if quiet_left>0. or echo.visible or (key=="radio" and ending==2): return false
	var slot:=("radio_%d"%id) if key=="radio" else key
	if Time.get_ticks_msec()<zone_cooldown.get(slot,0): return false
	if key in ["radio","snow","helipad"]:
		frontier_cue(key,p,id,data)
	else:
		zone_cooldown[key]=Time.get_ticks_msec()+90000
		var voiced:bool=key=="cave" and echo.cave_call(forest.valley.zones.cave+Vector3(0,1.5,-4))
		record(["zone_cue",key,voiced],false)
	quiet_left=12.
	return true

var receiver:AudioStreamPlayer3D

# Kısa ömürlü sesler G-P3 Footsteps kaynağını ve oyuncu adımlarını kullanmaz.
var zipper_sound:AudioStreamWAV
func event_sound(parent:Node3D,kind:String,offset:Vector3,pitch:float):
	if sound.muted or sound.sounds.is_empty(): return
	var source:=AudioStreamPlayer3D.new()
	source.bus="Effects"
	source.max_distance=30.
	source.unit_size=4.
	source.pitch_scale=pitch
	source.volume_db=-5.
	source.position=offset
	if kind=="zipper":
		if not zipper_sound:
			zipper_sound=AudioStreamWAV.new()
			zipper_sound.format=AudioStreamWAV.FORMAT_16_BITS
			zipper_sound.mix_rate=12000
			var bytes:=PackedByteArray()
			bytes.resize(19200)
			for j in 9600:
				var t:=j/12000.
				var teeth:=pow(maxf(0.,sin(TAU*(28.*t+37.*t*t))),6.)
				bytes.encode_s16(j*2,int(9100.*teeth*sin(TAU*(870.+t*470.)*t)*sin(PI*t/.8)))
			zipper_sound.data=bytes
		source.stream=zipper_sound
	else:
		source.stream=sound.sounds["step" if kind=="tent_steps" else "axe"]
	parent.add_child(source)
	source.finished.connect(source.queue_free)
	source.play()

func play_fright(kind:String,at:Vector3,angle:float,payload:String):
	var fx:=Node3D.new()
	fx.set_meta("persistent",false)
	fx.set_meta("hide_nametag_for_clone",true)
	forest.get_node("Terrain").add_child(fx)
	fx.position=at
	fx.rotation.y=angle
	if kind in ["veil","grave","twins","reverse","seat","sleeper","knock","blackout","mine","builder"]:
		MimicScenes.show_event(self,fx,kind,payload.to_int())
		return
	var tween:=fx.create_tween()
	var shapes:=preload("res://scripts/shapes.gd")
	var art:=preload("res://scripts/models.gd")
	match kind:
		"embers","exchange":
			ui.omen("Közler erken söndü. Ateşe sundurma kur." if kind=="embers" else "İki sandığın içindekiler yer değiştirdi.")
			for j in 4:
				var offset:=Vector3(.54*(1 if j%2 else -1),.025,.43*j)
				shapes.rock(fx,offset,Vector3(.17,.034,.35),Color("251d21"))
				tween.tween_callback(event_sound.bind(fx,"tent_steps",offset,.74))
				tween.tween_interval(.35)
			tween.tween_interval(8.)
		"cry":
			var alpha:=payload=="alpha"
			ui.omen("Alfa uludu · Sürü hızlandı" if alpha else "Çığlık diğerlerini çağırıyor")
			var voice_node:=AudioStreamPlayer3D.new()
			voice_node.bus="Effects"
			var sample:=AudioStreamWAV.new()
			sample.mix_rate=12000
			sample.format=AudioStreamWAV.FORMAT_16_BITS
			var bytes:=PackedByteArray()
			bytes.resize(28800)
			var wave:=0.
			for j in 14400:
				var t:=j/12000.
				wave+=TAU*(225. if alpha else 675.)*(.74+.45*sin(t*2.62)+.024*sin(39.*t))/12000.
				bytes.encode_s16(j*2,int(9400.*sin(t*2.618)*(sin(wave)+.32*sin(wave*2.04))))
			sample.data=bytes
			voice_node.stream=sample
			voice_node.unit_size=7.
			voice_node.max_distance=48.
			fx.add_child(voice_node)
			if not sound.muted: voice_node.play()
			tween.tween_interval(1.3)
		"answer_steps":
			# Steps run up from behind, veer to one side and stop short.
			var loud:=payload=="3"
			var count:=7 if loud else 4
			for j in count:
				var offset:=Vector3((.18 if j%2 else -.18)+.06*j*j,.12,-.68*j)
				tween.tween_callback(event_sound.bind(fx,"tent_steps",offset,.78+.045*j))
				tween.tween_interval(.29 if loud else .46)
			tween.tween_interval(.65)
			tween.tween_callback(sound.cue.bind("murmur",at+fx.basis*Vector3(2,1,-3),-6.,.89))
			tween.tween_interval(1.5)
		"silence":
			stillness=6.
			ui.omen("Orman sustu.")
		"tent_steps","door_knocks":
			var steps:=kind=="tent_steps"
			for j in (7 if steps else 3):
				var offset:=Vector3(2.3,.12,0).rotated(Vector3.UP,.57*j) if steps else Vector3.ZERO
				tween.tween_callback(event_sound.bind(fx,kind,offset,.82+.03*(j%3) if steps else .63))
				tween.tween_interval(.47 if steps else .34)
			tween.tween_interval(.8)
		"dying_fire":
			art.part(fx,"Hearth")
			var flame:=shapes.cone(fx,Vector3.UP*.84,.55,.025,1.45,Color("ff8c35"))
			var mat:=ShaderMaterial.new()
			mat.shader=preload("res://shaders/fire.gdshader")
			mat.set_shader_parameter("wind_vec",forest.get_node("Sky").get_wind_vec())
			flame.material_override=mat
			var light:=OmniLight3D.new()
			light.position.y=1.
			light.light_color=Color("ff8529")
			light.light_energy=6.
			light.omni_range=6.
			fx.add_child(light)
			tween.tween_interval(2.4)
			tween.tween_property(light,"light_energy",0.,.35)
			tween.parallel().tween_property(flame,"scale",Vector3.ONE*.01,.32)
			tween.tween_interval(2.)
		"fifth":
			fx.basis=forest.valley.slope(at)*Basis(Vector3.UP,angle)
			var ink:=Color("100e12")
			for side in [-1,1]:
				shapes.rock(fx,Vector3(side*.109,.017,-.69),Vector3(.148,.016,1.48),ink)
				shapes.rock(fx,Vector3(side*.32,.018,-1.93),Vector3(.11,.017,1.26),ink).rotation.y=side*.17
			shapes.rock(fx,Vector3(0,.018,-1.82),Vector3(.54,.019,1.44),ink)
			shapes.rock(fx,Vector3(0,.019,-2.69),Vector3(.31,.018,.48),ink)
			for piece in fx.get_children(): piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			fx.scale.z=.02
			tween.tween_property(fx,"scale:z",1.13,1.15)
			tween.tween_property(fx,"rotation:y",angle+.31,1.8)
			tween.tween_property(fx,"scale:z",.01,.26)
		"carving":
			forest.stream.sites.tree_glance(fx)
			var mark:=Label3D.new()
			mark.text=payload
			mark.position=Vector3(0,1.42,.34)
			mark.font_size=36
			mark.pixel_size=.0019
			mark.outline_size=5
			mark.modulate=Color("e2a66b")
			mark.outline_modulate=Color("361609")
			mark.shaded=true
			fx.add_child(mark)
			tween.tween_interval(15.)
			tween.tween_property(mark,"modulate:a",0.,1.)
			tween.parallel().tween_property(mark,"outline_modulate:a",0.,1.)
		"parcel":
			art.part(fx,"Crate").scale=Vector3.ONE*.64
			for j in 3:
				shapes.box(fx,Vector3((j-1)*.11,.54,0),Vector3(.045,.045,.45),Color("891e18")).rotation.y=.35
			ui.omen("Kampa bir şey bırakılmış.")
			tween.tween_interval(16.)
			tween.tween_property(fx,"position:y",at.y-1.2,.85)
		"zipper":
			var pull:=shapes.box(fx,Vector3(0,1.47,-1.42),Vector3(.057,.098,.06),Color("e7bd75"))
			var slit:=shapes.box(fx,Vector3(0,1.47,-1.4),Vector3(.095,1,.036),Color("080a0b"))
			slit.scale.y=.01
			event_sound(fx,kind,pull.position,1.)
			tween.tween_property(pull,"position:y",.25,.8)
			tween.parallel().tween_property(slit,"position:y",.86,.8)
			tween.parallel().tween_property(slit,"scale:y",1.22,.8)
			tween.tween_interval(3.)
	tween.tween_callback(fx.queue_free)

func radio_signal():
	if sound.muted: return
	if not receiver:
		receiver=AudioStreamPlayer3D.new()
		receiver.bus="Effects"
		receiver.max_distance=42.
		receiver.unit_size=9.
		var wave:=AudioStreamWAV.new()
		wave.mix_rate=12000
		wave.format=AudioStreamWAV.FORMAT_16_BITS
		var pcm:=PackedByteArray()
		pcm.resize(24000)
		var rng:=RandomNumberGenerator.new()
		rng.seed=843
		for j in 12000:
			var t:=j/12000.
			var pulse:=sin(2.*TAU*t)>.2
			var gate:=smoothstep(-.36,.26,sin(41.*t)+.62*cos(87.*t))
			var sample:=rng.randf_range(-.13,.13)*(.13+gate)+(.11*sin(TAU*(830.*t+3.*sin(t*17.))) if pulse else 0.)
			pcm.encode_s16(j*2,int(sample*(1.-t)*28000))
		wave.data=pcm
		receiver.stream=wave
		add_child(receiver)
	receiver.global_position=forest.valley.zones.radio+Vector3(-3,1.6,2)
	if not sound.sounds.is_empty(): receiver.play()

func frontier_cue(key:String,p:Node3D,id:int,data:Dictionary):
	if key=="radio" and ending==2: return
	var now:=Time.get_ticks_msec()
	var slot:=("radio_%d"%id) if key=="radio" else key
	if now<zone_cooldown.get(slot,0): return
	if key=="radio":
		zone_cooldown[slot]=now+45000
		var voiced:bool=voice.can_imitate(id)
		record(["zone_cue",key,voiced,id],false)
		if voiced:
			var at:Vector3=forest.valley.zones.radio+Vector3(-3,1.6,2)
			if id==1: voice.playback(at,voice.clips[id],id)
			else: voice.playback.rpc_id(id,at,voice.clips[id],id)
	elif key in ["snow","helipad"] and not echo.visible:
		zone_cooldown[slot]=now+90000
		var mask:=id if day+phase-data.observed_since>=2+id%2 else 0
		var at:Vector3=forest.valley.seat(p.position-p.basis.z*11.)
		record(["zone_cue",key,at,mask],false)


func visit_zone(p:Node3D,data:Dictionary,id:int):
	var v=forest.valley
	var key:String=v.zone_at(p.position)
	if not data.has("observed_since"): data.observed_since=day+phase
	data.zone_id=key
	if key=="" or data.down>0: return
	var distance:=p.position.distance_to(v.zones[key])
	if distance>24.: return
	var title:String=v.title(key)
	if not data.atlas.has(title):
		data.atlas.append(title)
		Growth.train(data,"wild",3)
		Growth.train(data,"health",2)
		Growth.award(data,35)
		tell(id,"Keşfedildi · "+title+"   [L]")
	if distance<16. and key in ["radio","snow","helipad","cave","village","facility"]:
		zone_fright(key,p,id,data)

func survive(p: Node3D, data: Dictionary, delta: float):
	var id := int(str(p.name))
	if not data.has("atlas"): data.atlas=[]
	if data.get("bite_guard",0.)>0.: data.bite_guard=maxf(0.,data.bite_guard-delta)
	fishing_tick(id,p,data,delta)
	visit_zone(p,data,id)
	if data.has("scan_left"):
		data.scan_left-=delta
		if data.scan_left<=0.: data.erase("scan_left")
	for label in ["Kaza alanı","Ormancı kulübesi"]:
		var point:Vector3=forest.valley.wreck if label=="Kaza alanı" else forest.valley.lodge
		if not data.atlas.has(label) and p.position.distance_to(point)<19:
			data.atlas.append(label)
			Growth.train(data,"wild",3)
			Growth.train(data,"health",2)
			Growth.award(data,35)
			tell(id,"Keşfedildi · "+label+"   [L]")
	if data.hp>0: Growth.hike(p,data)
	if data.hp<=0 or data.down>0 or data.practice: data.bleeding=0.0
	var bundles: int = data.get("carcass",0)
	if bundles>0:
		data.carcass=0
		data.raw+=bundles
		Growth.train(data,"wild",bundles)
		Growth.award(data,10*bundles)
		grant(id,"hide",bundles)
		grant(id,"bone",bundles)
		tell(id,"+%d deri · +%d kemik · +%d çiğ et"%[bundles,bundles,bundles])
	if data.practice and (data.hp<=0 or data.down>0):
		data.hp=float(data.get("max_hp",100))
		data.down=0.0
		data.rescue=0.0
	if data.down<=0 and data.hp>0:
		data.fiber_count=stores[id].get("fiber",0)
		if id!=1:
			var last: Vector3=last_pos.get(id,p.position)
			p.is_sprinting=Vector2(p.position.x-last.x,p.position.z-last.z).length()>delta*5.4
			last_pos[id]=p.position
		Tools.tool_state(data, stores[id], "pine")
		Tools.tool_state(data, stores[id], "rock")
		for k in ["torch","pick","sword"]: data[k]=stores[id].get(k,0)>0
		data.sabre=preferred(id,"sabre")
		data.longbow=preferred(id,"longbow")
		data.sword=data.sword or data.sabre
		data.arrows=stores[id].get("arrow",0) if data.longbow or stores[id].get("bow",0)>0 else -1
		data.shield=stores[id].get("shield",0)>0
		data.block_time=maxf(0.,data.get("block_time",0.)-delta)
		data.guard_wait=maxf(0.,data.get("guard_wait",0.)-delta)
		data.counter=maxf(0.,data.get("counter",0.)-delta)
		if data.get("strain_wait",0.)>0.: data.strain_wait=maxf(0.,data.strain_wait-delta)
		Survival.advance(self,p,data,delta)
		if data.zone_id=="snow" and not (data.warm or data.sheltered or data.hot>0 or data.get("explore",false)):
			var loss:=.29 if data.get("field_kit",{}).has("parka") else 1.45
			if data.get("strain","")=="frost":
				loss*=.65-.0025*data.get("adapt_frost",0.)
				RootStory.train(data,"frost",delta)
			data.heat=maxf(0.,data.heat-loss*delta)
	if free_test and data.practice: Survival.refill_test(data)
	if data.hp>0: return
	if data.down<=0:
		helpers.erase(id)
		data.down=(25.0 if stats.size()>1 else 4.0)+(10. if stats.size()>1 and Growth.tier(data,3)>=2 else 0.)
		sleepers.erase(id)
	var rescued := false
	var medic:=0
	for helper in helpers:
		var info: Array=helpers[helper]
		if info[0]==id and stats.has(helper) and stats[helper].down==0 and Time.get_ticks_msec()-info[1]<300 and session.get_player(helper).position.distance_to(p.position)<3.2:
			rescued=true
			medic=helper
			break
	data.rescue=data.rescue+delta if rescued else 0.0
	if data.rescue>=2:
		data.hp=minf(data.max_hp,Growth.heal(stats[medic],45)+(20 if Growth.tier(stats[medic],3)>=3 else 0))
		Growth.train(stats[medic],"med",4)
		Growth.award(stats[medic],25)
		data.down=0.0
		data.rescue=0.0
		data.bite_guard=5.
		tell(id,"Arkadaşın seni kaldırdı.")
		return
	data.down=maxf(0,data.down-delta)
	if data.down<=0:
		var point: Vector3=data.checkpoint
		pressure.pause=maxf(pressure.pause,55.)
		data.bite_guard=20.
		data.death_point=p.global_position
		data.merge(Survival.fresh(),true)
		data.hp=data.get("max_hp",100)
		data.stamina=data.get("max_stamina",100)
		data.practice=false
		data.checkpoint=point
		forest.stream.ensure(point)
		p.position=point
		if id==1: respawn(point)
		else: respawn.rpc_id(id,point)
		tell(id,"Yeniden doğdun. Çantan boşaldı.")

@rpc("authority","call_remote","reliable")
func respawn(point: Vector3):
	forest.stream.ensure(point)
	forest.stream.frame=0.
	var p = session.get_local_player()
	p.position=point
	p.velocity=Vector3.ZERO

func scent_multiplier(source: Vector3, hunter: Vector3) -> float:
	var breeze: Vector2 = forest.get_node("Sky").get_wind_vec()
	var trail := Vector2(hunter.x-source.x,hunter.z-source.z).normalized()
	return 1.0+clampf(trail.dot(breeze)*.18,-.25,.30)

var wave_day:=-1
var wave_index:=0
var tracks:={}
var samples:={}
var hearing:={}
const Hunt=preload("res://scripts/hunt_pack.gd")
var hunt_pack:=Hunt.new()
var sample_time:=0.
var recent:=[]
var sabotage_day:=-1

func companion(id:int)->bool:
	var at:Vector3=session.get_player(id).position
	for peer in stats:
		if peer!=id and stats[peer].down<=0 and not stats[peer].get("explore",false) and at.distance_squared_to(session.get_player(peer).position)<64.: return true
	return false

func observe_players(dt:float):
	echo.mind.clock+=dt
	sample_time+=dt
	if sample_time<.25: return
	for id in stats:
		if stats[id].down>0 or stats[id].get("explore",false): continue
		var actor=session.get_player(id)
		var at:Vector3=actor.position
		var step:float=at.distance_to(samples.get(id,at))/sample_time
		samples[id]=at
		echo.mind.observe(id,at,not companion(id),stats[id].warm)
		if encounters.known(self,id,stats[id]): stats[id].face_pitch=echo.mind.appeal(id)
		hearing[id]=0. if step<.35 else (3. if actor.is_crouching else (30. if step>5.35 else 15.))
		if Growth.tier(stats[id],2)>0: hearing[id]*=.65
		if stats[id].get("hit_wait",0.)>.1: hearing[id]=26.
		if not tracks.has(id): tracks[id]=[]
		var road:Array=tracks[id]
		if road.is_empty() or at.distance_squared_to(road.back())>12.25:
			road.append(at)
			if road.size()>48: road.pop_front()
	sample_time=0.

func night_kind(id:int)->String:
	if day<=1: return "wolf"
	if day>=4 and wave_index==0 and day+phase-stats[id].get("observed_since",day+phase)>=2+id%2:
		return "mother"
	var pool:=["watcher","crawler","screamer","wolf","shadow"]
	if day>=3: pool.append_array(["blind","alpha","heavy","scout"])
	return pool[posmod(session.world_seed+day+wave_index,pool.size())]

func pack_call(source,at:Vector3):
	for other in enemies.get_children():
		if source==other or source.position.distance_squared_to(other.position)>900.: continue
		other.noise=at
		other.alert=6.
		if source.archetype=="alpha": other.rally=6.
	record(["fright","cry",source.position,0.,source.archetype],false)

func wild(delta: float):
	var living:=[]
	var exposed:=[]
	for id in stats:
		if stats[id].down>0 or stats[id].get("explore",false): continue
		living.append(id)
		if forest.valley.dangerous(stats[id].get("zone_id","")): exposed.append(id)
	pressure.update(self,delta,living,exposed)
	encounters.defend(self,delta,living)
	var daylight:=phase<Visuals.DUSK
	if daylight:
		for wolf in enemies.get_children():
			if wolf.has_meta("den"): continue
			enemies.remove_child(wolf)
			wolf.queue_free()
		wave_wait=2
		sleepers.clear()
		if enemies.get_child_count()==0: return
	if wave_day!=day:
		wave_day=day
		wave_index=0
	wave_wait-=delta
	if not daylight and not living.is_empty() and wave_wait<=0 and enemies.get_child_count()<pressure.max_active:
		wave_wait=maxf(8.,(19. if exposed.is_empty() else 12.)+pressure.fatigue-(3. if Survival.blood_moon(day,phase) else 0.))
		var rng:=RandomNumberGenerator.new()
		rng.seed=session.world_seed ^ (day*65537+wave_index*1031+wolf_count)
		var pool:=living if exposed.is_empty() else exposed
		pool.sort()
		var chosen:int=pool[rng.randi_range(0,pool.size()-1)]
		var p=session.get_player(chosen)
		var clear:=false
		var raiding:bool=not pressure.raid.is_empty()
		var origin:Vector3=pressure.raid.at if raiding else p.position
		var pos:Vector3=origin
		var zone:String=stats[chosen].get("zone_id","")
		var underground:bool=not raiding and zone in forest.DEPTHS and forest.valley.below(pos)>.35
		if underground:
			# Orta şerit açık. Oyuncunun ve ekibinin üstüne doğma.
			var center:Vector3=forest.valley.zones[zone]
			for offset in [-18.,18.,0.]:
				var point:Vector3=center+Vector3.BACK*offset
				var distance:=point.distance_to(p.position)
				if distance<12. or distance>26. or not unguarded(point): continue
				clear=true
				for other in enemies.get_children():
					if other.position.distance_squared_to(point)<9.: clear=false
				if clear:
					pos=point
					break
		for i in (0 if underground else 12):
			pos=origin+Vector3(19 if raiding else 23,0,0).rotated(Vector3.UP,rng.randf()*TAU)
			pos.y=0
			if maxf(absf(pos.x),absf(pos.z))<limit-2. and forest.clear_at(pos,1.2) and unguarded(forest.valley.seat(pos)):
				clear=true
				break
		pos=pos.clamp(Vector3.ONE*(2.-limit),Vector3.ONE*(limit-2.))
		if clear:
			wolf_count+=1
			var kind:=night_kind(chosen)
			if raiding: kind="heavy" if day>=13 and pressure.count>=2 and pressure.remaining==1 and pressure.fatigue<=0 else "wolf"
			elif pressure.fatigue>0: kind="wolf"
			if underground and day>=2 and kind!="mother": kind="crawler" if zone=="geode" else "blind"
			wave_index+=1
			var spawned=spawn_wolf("W%d"%wolf_count,pos,kind)
			if spawned.archetype!="blind":
				var trail:Array=tracks.get(chosen,[])
				spawned.noise=trail.back() if not trail.is_empty() else p.position
				spawned.alert=11.
			if raiding: pressure.sent(spawned)
			elif kind!="": tell(chosen,PackHunter.BESTIARY[kind][0]+" · "+PackHunter.BESTIARY[kind][2])
		else:
			wave_wait=2.
			if raiding: pressure.delay=2.
	if enemies.get_child_count()>0: hunt_pack.plan(self,living,delta)
	for wolf in enemies.get_children():
		var near:=false
		for id in living:
			if wolf.position.distance_squared_to(session.get_player(id).position)<2500.:
				near=true
				break
		if wolf.has_meta("raider") and not pressure.raid.is_empty():
			near=true
			if wolf.alert<1. and wolf.focus_id<0:
				wolf.noise=pressure.raid.at
				wolf.alert=8.
		if near or living.is_empty(): wolf.hunt(self,delta)
		else:
			enemies.remove_child(wolf)
			wolf.queue_free()

# Yalnızca görsel poz seyreltilir. Av, darbe ve sunucu fiziği aynı hızda kalır.
class PackHunter extends "res://scenes/enemies/enemy.gd":
	var pose_dt:=0.
	func _process(dt):
		pose_dt+=dt
		var cam:=get_viewport().get_camera_3d()
		if cam and global_position.distance_squared_to(cam.global_position)>1600. and pose_dt<.083: return
		if position.distance_squared_to(prev)>16.:
			prev=position
			previous_yaw=rotation.y
			stride_speed=0.
			bank=0.
		super._process(pose_dt)
		pose_dt=0.
		if figure: return
		var brace:=smoothstep(.08,.9,recoil_pose)
		for j in legs.size():
			var foot=legs[j]
			foot.rotation.z=bank*.45
			foot.position.x=(-1. if j<2 else 1.)*(.129+.046*brace)
			foot.rotation.x*=1.-.56*brace
		neck.rotation.x+=.14*brace
		brush.rotation.x+=.23*brace

func spawn_wolf(key: String,pos: Vector3,kind: String=""):
	var wolf := WOLF.instantiate()
	wolf.set_script(PackHunter)
	wolf.name=key
	wolf.archetype=kind
	wolf.position=forest.valley.seat(pos)
	enemies.add_child(wolf)
	return wolf

func pack_wolves() -> Dictionary:
	var result := {}
	for wolf in enemies.get_children():
		result[str(wolf.name)]=[wolf.position,wolf.rotation.y,wolf.hp,wolf.windup,wolf.archetype]
	return result

func sync_wolves(packet: Dictionary):
	for wolf in enemies.get_children():
		if not packet.has(str(wolf.name)):
			enemies.remove_child(wolf)
			wolf.queue_free()
	for key in packet:
		var wolf = enemies.get_node_or_null(key)
		if not wolf: wolf=spawn_wolf(key,packet[key][0],packet[key][4] if packet[key].size()>4 else "")
		wolf.goal=packet[key][0]
		wolf.yaw=packet[key][1]
		wolf.hp=packet[key][2]
		wolf.windup=packet[key][3] if packet[key].size()>3 else 0.0


var jumps := {}
var arriving := {}
var jump_time := {}

func set_explore(id: int, on: bool):
	if not test_room: return
	var d: Dictionary=stats[id]
	if on:
		if id!=1 and not stats[1].get("explore",false):
			stock_to(id,"Önce sunucu F3 ile keşif modunu açmalı.")
			return
		d.before_test=d.practice
		d.explore=true
		d.practice=true
		Survival.refill_test(d)
		helpers.erase(id)
		sleepers.erase(id)
	else:
		d.practice=d.before_test
		d.erase("before_test")
		d.erase("explore")
		jumps.erase(id)
		if id==1:
			for peer in stats:
				if peer!=1 and stats[peer].get("explore",false): set_explore(peer,false)
	stock_to(id,"Keşif açık · L harita · Shift hız · Tab eşya" if on else "Keşif modu kapalı.")

func travel(point: Vector2):
	if multiplayer.is_server(): plan_jump(1,point)
	else: request_jump.rpc_id(1,point)

@rpc("any_peer","call_remote","reliable")
func request_jump(point: Vector2):
	if multiplayer.is_server(): plan_jump(multiplayer.get_remote_sender_id(),point)

func plan_jump(id: int, point: Vector2):
	if not test_room or not running or not stats.has(id) or not stats[id].get("explore",false): return
	if not point.is_finite() or arriving.has(id) or jumps.has(id): return
	var now:=Time.get_ticks_msec()
	if now<jump_time.get(id,0):
		tell(id,"Tekrar ışınlanmak için biraz bekle.")
		return
	jump_time[id]=now+500
	jumps[id]=Vector3(clampf(point.x,-limit,limit),0,clampf(point.y,-limit,limit))

func land(id:int, target:Vector3):
	var actor=session.get_player(id)
	var shape:=CapsuleShape3D.new()
	shape.height=1.85
	shape.radius=.39
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=shape
	query.exclude=[actor.get_rid()]
	var space: PhysicsDirectSpaceState3D=actor.get_world_3d().direct_space_state
	for i in 49:
		var candidate:=target+Vector3.RIGHT.rotated(Vector3.UP,i*2.4)*sqrt(float(i))*1.36
		if maxf(absf(candidate.x),absf(candidate.z))>limit or forest.valley.normal_at(candidate).y<.8: continue
		forest.stream.ensure(candidate)
		var point:Vector3=forest.valley.seat(candidate)+Vector3.UP*.16
		query.transform=Transform3D(Basis.IDENTITY,point+Vector3.UP*.925)
		if not space.intersect_shape(query,1).is_empty(): continue
		actor.position=point
		actor.velocity=Vector3.ZERO
		last_pos[id]=point
		forest.stream.frame=0.0
		if id==1: arrive(point)
		else:
			arriving[id]=true
			arrive.rpc_id(id,point)
		return
	tell(id,"Yakında güvenli zemin bulunamadı.")

@rpc("authority","call_remote","reliable")
func arrive(point:Vector3):
	respawn(point)
	if not multiplayer.is_server(): landed.rpc_id(1,sequence)

@rpc("any_peer","call_remote","reliable")
func landed(seq:int):
	var id:=multiplayer.get_remote_sender_id()
	if multiplayer.is_server() and arriving.erase(id):
		last_sequence[id]=maxi(seq,last_sequence.get(id,0))

func _physics_process(delta):
	if deadline > 0 and Time.get_ticks_msec() >= deadline:
		deadline = 0
		reset.call_deferred("Süre doldu. IP ve UDP 7777 ayarını kontrol et.")
		return
	if not running:
		return
	if multiplayer.is_server():
		for id in jumps.keys():
			land(id,jumps[id])
			jumps.erase(id)
	var points:=[]
	for actor in players.get_children():
		if multiplayer.is_server() and is_instance_valid(actor.ride): Expedition.drive(self,actor,delta)
		if multiplayer.is_server() or actor.is_multiplayer_authority(): points.append(actor.position)
	forest.stream.follow(points,delta)
	wildlife.step(delta)
	var speed:=0.55 if phase>=Visuals.START and phase<Visuals.DUSK else 1.0
	if phase+speed*delta/PERIOD>=1.0: day+=1
	phase=fposmod(phase+speed*delta/PERIOD,1.0)
	forest.get_node("Sky").local_climate(forest.valley,session.get_local_player().position)
	forest.daylight(phase)
	if multiplayer.is_server():
		observe_players(delta)
		quiet.tick(self,delta)
		direct_horror(delta)
		den.advance(self,delta)
		story.step(self,delta)
		check_assembly(delta)
		advance_camp(delta)
		camp_tick-=delta
		if camp_tick<=0 and stats.size()>1:
			camp_tick=0.25
			var packet:=camp_state()
			if previous_structures==packet[2]: packet[2]=[]
			else: previous_structures=packet[2]
			for peer in stats:
				if peer!=1: sync_camp.rpc_id(peer,packet)
		wild(delta)
		for worker in orders.keys():
			var order: Dictionary=orders[worker]
			if Craft.advance(order,stores[worker],delta):
				Growth.train(stats[worker],"craft",mini(order.n,5))
				pressure.noise(session.get_player(worker).position,minf(12.,2.*order.n))
				Growth.award(stats[worker],8*order.n)
				if order.item in BACKPACK:
					stats[worker][order.item]+=order.n
					stores[worker].erase(order.item)
				next_job(worker)
				stock_to(worker,"%s ×%d envantere eklendi."%[Craft.NAMES[order.item],order.n])
		tick += delta
		if tick >= 0.05:
			var poses := {}
			for id in stats:
				var p = players.get_node(str(id))
				survive(p,stats[id],tick)
				p.is_downed=stats[id].down>0
				p.rescue=stats[id].rescue
				p.down_left=stats[id].down
				var cast:Dictionary=stats[id].get("cast",{})
				p.float_point=cast.get("bobber",Vector3.ZERO)
				p.biting=cast.get("wait",1.)<=0.
				if stats.size()>1: p.hero_tag=Growth.NAMES[stats[id].hero]+" · Sv. "+str(stats[id].rank)
				poses[id] = [p.position,p.rotation.y,p.get_node("Head").rotation.x if id==1 else p.pitch,p.is_crouching,p.is_downed,stats[id].rescue,p.down_left]
				var motion_state=p.rig.network_state(stats[id])
				if stats.size()>1: poses[id].append_array([p.float_point,p.biting,motion_state,day+phase-stats[id].get("observed_since",day+phase)>=2+id%2,p.ride.get_index() if is_instance_valid(p.ride) else -1,p.motor,stats[id].hero,stats[id].rank])
			var wolves:=pack_wolves() if stats.size()>1 else {}
			for id in stats:
				if id != 1:
					var public_state:Dictionary=stats[id].duplicate()
					public_state.root_state=[story.hp,story.pulse]
					public_state.nest_hp=encounters.health
					public_state.erase("work_sites")
					snapshot.rpc_id(id,poses,phase,public_state,wolves,day)
			tick = 0
		autosave(delta)
	remaining -= delta
	var me := multiplayer.get_unique_id()
	var local = players.get_node(str(me))
	var d: Dictionary=stats[me]
	local.is_downed=d.down>0
	local.can_sprint=not d.exhausted
	local.lantern.visible=d.torch and phase>=Visuals.DUSK and d.down<=0
	var msg: String=notice if remaining>0 and local.builder.mode not in Build.PARTS else local.hint
	if d.has("cast"):
		msg="Şamandırayı izle…" if d.cast.wait>0. else "[Q] ÇEK!   %.1f sn"%maxf(0.,REEL_TIME+d.cast.wait)
	elif remaining<=0. and msg=="" and local.builder.mode=="" and forest.valley.shore(local.position)>=0:
		msg="[Q] Olta at" if d.get("rod",false) else "[Q] Olta yap · 2 odun + 3 lif"
	if d.down>0: msg="Bayıldın   •   %d sn   •   Kurtarma %d%%"%[ceil(d.down),d.rescue*50]
	var sky=forest.get_node("Sky")
	sound.update(local,d,phase>=Visuals.DUSK,rain() and sky.snow_mix<.35 and sky.interior<.2 and not d.get("roofed",false))
	if not sound.muted and sound.wind.playing:
		sound.wind.volume_db+=sky.snow_mix*8.-sky.interior*18.
		sound.wind.pitch_scale=1.-.28*sky.snow_mix
		if sky.snow_mix>.01:
			sound.hollow.volume_db=-19.+linear_to_db(sky.snow_mix)
			sound.hollow.pitch_scale=1.35+.14*sky.gust_amp
	if receiver and sound.muted: receiver.stop()
	if sound.muted and forest.has_node("LastSignal/Craft/Engine"):
		forest.get_node("LastSignal/Craft/Engine").stop()
	if stillness>0.:
		stillness=maxf(0.,stillness-delta)
		var hush:=smoothstep(0.,1.4,stillness)*smoothstep(0.,.22,6.-stillness)
		for channel in [sound.wind,sound.flame,sound.hollow]:
			if channel.playing: channel.volume_db=maxf(-80.,channel.volume_db-60.*hush)
	if echo.visible and is_instance_valid(forest.figure): forest.figure.queue_free()
	if ui.previous_hp>d.hp+2: audio_effect("hurt")
	encounter_delay-=delta
	if encounter_delay<=0:
		encounter_delay=.2
		encounters.refresh(self,local,d)
		story.refresh(self,local)
	if story.pulse>0:
		var alarm:=story.warning(self,local)
		if alarm!="": msg=alarm
	if msg=="" and local.builder.mode=="": msg=encounters.guide(self,local,d)
	ui.refresh(d,phase,msg,players.get_child_count())

@rpc("authority","call_remote","unreliable_ordered")
func snapshot(poses: Dictionary, clock: float, data: Dictionary, wolves: Dictionary, today: int):
	if not running:
		return
	phase = clock
	day=today
	if data.has("root_state"):
		story.hp=data.root_state[0]
		story.pulse=data.root_state[1]
	encounters.health=data.get("nest_hp",{})
	sync_wolves(wolves)
	stats[multiplayer.get_unique_id()] = data
	for id in poses:
		var p = players.get_node_or_null(str(id))
		if p and poses[id].size()>14:
			p.hero_tag=Growth.NAMES[poses[id][13]]+" · Sv. "+str(poses[id][14])
		if p and poses[id].size()>12:
			var slot:int=poses[id][11]
			var riding=is_instance_valid(p.ride)
			if slot>=0 and slot<structures.get_child_count() and structures.get_child(slot).structure_type=="atv":
				var bike=structures.get_child(slot)
				Expedition.attach(p,bike)
				bike.position=poses[id][0]
				bike.rotation.y=poses[id][1]
				p.motor=poses[id][12]
				p.position=bike.position
				p.rotation.y=bike.rotation.y
			elif riding:
				Expedition.attach(p,null)
				p.position=poses[id][0]
		if p and not p.is_multiplayer_authority():
			p.goal = poses[id][0]
			p.angle = poses[id][1]
			p.pitch = poses[id][2]
			p.set_crouching(poses[id][3])
			p.is_downed=poses[id][4]
			p.rescue=poses[id][5]
			p.down_left=poses[id][6] if poses[id].size()>6 else 0.0
			p.float_point=poses[id][7] if poses[id].size()>7 else Vector3.ZERO
			p.biting=poses[id].size()>8 and poses[id][8]
			if poses[id].size()>9: p.rig.unpack(poses[id][9])
			if poses[id].size()>10: p.set_meta("camera_observed",poses[id][10])

# Konum ve gönderen kimliği yalnızca sunucudan gelir.
const VOICE_BYTES := 960
var voice_limits := {}

@rpc("any_peer","call_remote","unreliable")
func voice_frame(seq: int, pcm: PackedByteArray):
	if multiplayer.is_server(): route_voice(multiplayer.get_remote_sender_id(),seq,pcm)

func route_voice(id: int, seq: int, pcm: PackedByteArray):
	if not running or not multiplayer.is_server() or not stats.has(id) or stats[id].down>0: return
	if pcm.size()!=VOICE_BYTES or seq<0: return
	var now := Time.get_ticks_msec()
	var quota: Dictionary = voice_limits.get(id,{"seq":-1,"time":now,"credit":4.0})
	if seq<=quota.seq: return
	var credit := minf(4.0,quota.credit+(now-quota.time)*.025)
	if credit<1.0: return
	voice_limits[id]={"seq":seq,"time":now,"credit":credit-1.0}
	var band:=quiet.classify(pcm)
	if band==0: return
	var origin: Vector3 = session.get_player(id).global_position
	if not stats[id].get("explore",false):
		quiet.note(id,origin,band)
		# Preserve soft syllables immediately following a loud onset.
		band=quiet.traces[id].band
	var soft:=PackedByteArray()
	for peer in stats:
		if peer==id: continue
		var dist:float=session.get_player(peer).global_position.distance_to(origin)
		if dist>quiet.RANGE[band]: continue
		var frame:=pcm
		if quiet.covered(self,id,peer):
			if dist>quiet.RANGE[band]*quiet.WALL: continue
			if soft.is_empty(): soft=quiet.through_wall(pcm)
			frame=soft
		if peer==1: hear_voice(id,seq,frame)
		else: hear_voice.rpc_id(peer,id,seq,frame)

@rpc("authority","call_remote","unreliable")
func hear_voice(id: int, seq: int, pcm: PackedByteArray):
	if running and pcm.size()==VOICE_BYTES and players.has_node(str(id)):
		players.get_node(str(id)).rig.radio_time=.32
		voice.stream_frame(id,seq,pcm)

func mimic_voice_cue(id: int, origin: Vector3):
	if not running or not multiplayer.is_server() or not echo.visible or echo.state!=echo.LURE or id!=echo.mask_id: return
	if not voice.can_imitate(id):
		whistle.rpc(origin)
		return
	voice.broadcast(id,origin,true)

func audio_effect(kind: String):
	sound.play(kind)

func query_stock():
	if multiplayer.is_server(): stock_to(1)
	else: bench_request.rpc_id(1,"",0)

func new_order(k: String,n: int):
	if multiplayer.is_server(): start_order(1,k,n)
	else: bench_request.rpc_id(1,k,n)

@rpc("any_peer","call_remote","reliable")
func bench_request(k: String,n: int):
	var id:=multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or not stats.has(id): return
	if k=="": stock_to(id)
	else: start_order(id,k,n)

func combined(id: int) -> Dictionary:
	var result: Dictionary=stores[id].duplicate()
	for k in BACKPACK: result[k]=stats[id][k]
	result.bonus_kg=stats[id].get("bonus_kg",0)
	result.work_speed=1.+.25*Growth.skill(stats[id],"craft")+(.2 if Growth.tier(stats[id],1)>=2 else 0.)
	result.technician=stats[id].get("hero",-1)==1
	if test_room and free_test: result.unlimited=true
	return result

func next_job(id:int):
	var waiting:Array=orders[id].get("waiting",[])
	if waiting.is_empty():
		orders.erase(id)
	else:
		var next:Dictionary=waiting.pop_front()
		next.waiting=waiting
		orders[id]=next

func commit_bag(id:int,bag:Dictionary):
	for part in BACKPACK:
		stats[id][part]=bag.get(part,0)
		bag.erase(part)
	bag.erase("unlimited")
	bag.erase("bonus_kg")
	bag.erase("technician")
	bag.erase("work_speed")
	stores[id]=bag
	supply_test(id)

# Build a fresh quote for every order. Station stock is never player inventory.
func station_stock(id:int,quote:Dictionary)->Array:
	var boxes:=[]
	var pos:Vector3=session.get_player(id).position
	var bench=null
	for unit in structures.get_children():
		if unit.structure_type!="bench" or unit.state.hp<=0 or pos.distance_to(unit.position)>4.: continue
		if bench==null or pos.distance_to(unit.position)<pos.distance_to(bench.position): bench=unit
	quote.tier_two=free_test or bench!=null
	if bench==null or quote.get("unlimited",false): return boxes
	quote.depot={}
	for unit in structures.get_children():
		if unit.state.hp<=0 or unit.position.distance_to(bench.position)>6.: continue
		if unit.structure_type=="chest" and unit.state.get("shared",false):
			boxes.append(unit)
			for mat in unit.state.items:
				if mat in Craft.MASS and mat not in Craft.GEAR:
					quote.depot[mat]=quote.depot.get(mat,0)+unit.state.items[mat]
		if unit.structure_type=="fuse" and unit.state.get("lit",false): quote.powered=true
	for fire in fires.get_children():
		if fire.position.distance_to(bench.position)<=6. and fire.heat()>0: quote.forge=true
	for tent in tents.get_children():
		if tent.position.distance_to(bench.position)<=6. and tent.state.hp>0: quote.clinic=true
	quote.boxes=boxes.size()
	return boxes

func pay_order(bag:Dictionary,boxes:Array,order:Dictionary)->bool:
	var sources:={}
	var wallet:={}
	for mat in order.paid:
		var total:int=order.paid[mat]*(1 if order.get("total_cost",false) else order.n)
		var pocket:=mini(total,bag.get(mat,0))
		if pocket>0: wallet[mat]=pocket
		total-=pocket
		for box in boxes:
			if total<=0: break
			var amount:=mini(total,box.state.items.get(mat,0))
			if amount<=0: continue
			var stamp:=Build.stamp(box)
			if not sources.has(stamp): sources[stamp]={}
			sources[stamp][mat]=amount
			total-=amount
		if total>0: return false
	for mat in wallet: bag[mat]-=wallet[mat]
	for box in boxes:
		var bill:Dictionary=sources.get(Build.stamp(box),{})
		for mat in bill:
			box.state.items[mat]-=bill[mat]
			if box.state.items[mat]==0: box.state.items.erase(mat)
		if not bill.is_empty(): box.refresh_structure()
	order.paid=wallet
	order.total_cost=true
	order.sources=sources
	camp_tick=0.
	return true

func refund_boxes(order:Dictionary,bag:Dictionary):
	for stamp in order.get("sources",{}):
		var box=null
		for unit in structures.get_children():
			if unit.structure_type=="chest" and Build.stamp(unit)==stamp and unit.state.hp>0:
				box=unit
				break
		var items:Dictionary=box.state.items if box else bag
		for mat in order.sources[stamp]: items[mat]=items.get(mat,0)+order.sources[stamp][mat]
		if box: box.refresh_structure()
	camp_tick=0.

func start_order(id:int,k:String,n:int):
	var d:Dictionary=stats[id]
	if not test_room and (k in ["explore","practice"] or k.begins_with("instant/") or k.begins_with("supply/")):
		stock_to(id,"Bu komut sadece test kampında kullanılabilir.")
		return
	if k=="explore":
		set_explore(id,not d.get("explore",false))
		return
	if k=="practice":
		if d.get("explore",false):
			stock_to(id,"Koruma için önce F3 ile keşif modundan çık.")
			return
		d.practice=not d.practice
		if d.practice:
			d.hp=float(d.get("max_hp",100))
			d.down=0.0
			d.rescue=0.0
		stock_to(id,"Test koruması açık." if d.practice else "Koruma kapalı · Normal hasar etkin.")
		return
	if d.down>0 or d.hp<=0:
		stock_to(id,"Şu an üretim yapamazsın.")
		return
	var bag:=combined(id)
	if free_test and test_room and Craft.RECIPES.has(k): k="instant/"+k
	if k.begins_with("instant/"):
		var item:=k.trim_prefix("instant/")
		if (not free_test and not d.get("explore",false)) or not Craft.RECIPES.has(item) or n<1 or n>99:
			stock_to(id,"Keşif modu ve geçerli bir tarif gerekli.")
			return
		var job: Dictionary=orders.get(id,{})
		if item in Craft.GEAR:
			if n!=1 or bag.get(item,0)>0:
				stock_to(id,"Bu ekipmandan bir tane alabilirsin.")
				return
			for entry in [job]+job.get("waiting",[]):
				if entry.get("item","")==item:
					stock_to(id,"Bu ekipman zaten sırada.")
					return
		bag[item]=bag.get(item,0)+n
		if Craft.mass(bag)>Craft.capacity(combined(id)):
			stock_to(id,"Çantada yer aç veya adedi azalt.")
			return
		commit_bag(id,bag)
		# Free test supplies do not represent completed production jobs.
		if not free_test:
			Growth.train(d,"craft",mini(n,5))
			Growth.award(d,8*n)
		stock_to(id,"Çantaya eklendi · %s ×%d"%[Craft.NAMES.get(item,item),n])
		return
	if k.begins_with("supply/"):
		var recipe:=k.get_slice("/",1)
		if not d.practice or not Craft.RECIPES.has(recipe) or n<1 or n>99 or (recipe in Craft.GEAR and n!=1):
			stock_to(id,"Yalnızca test modunda geçerli bir tarif seç.")
			return
		var cost:Dictionary=Craft.RECIPES[recipe][3]
		for mat in cost:
			bag[mat]=maxi(bag.get(mat,0),cost[mat]*n)
		if Craft.mass(bag)>Craft.capacity(combined(id)):
			stock_to(id,"Malzemeler için yeterli yer yok.")
			return
		commit_bag(id,bag)
		stock_to(id,"Eksikler tamamlandı · "+Craft.NAMES[recipe])
		return
	if k.begins_with("equip/"):
		var weapon:=k.trim_prefix("equip/")
		if weapon not in ["sword","sabre","bow","longbow"] or stores[id].get(weapon,0)<1: return
		d["melee" if weapon in ["sword","sabre"] else "ranged"]=weapon
		stock_to(id,"Kuşanıldı · "+Craft.NAMES[weapon])
		return
	if k.begins_with("food/"):
		var food:=k.get_slice("/",1)
		if food in Craft.FOODS: consume(id,food)
		stock_to(id)
		return
	var active:Dictionary=orders.get(id,{})
	var waiting:Array=active.get("waiting",[])
	if k=="cancel":
		if active.is_empty() or not active.has("paid"):
			stock_to(id,"İptal edilecek iş yok.")
			return
		var removed:Dictionary=active if waiting.is_empty() else waiting.pop_back()
		if removed==active: orders.erase(id)
		refund_boxes(removed,bag)
		for mat in removed.paid: bag[mat]=bag.get(mat,0)+removed.paid[mat]*(1 if removed.get("total_cost",false) else removed.n)
		commit_bag(id,bag)
		stock_to(id,"Malzemeler iade edildi.")
		return
	if k.begins_with("use/"):
		var item:=k.get_slice("/",1)
		if item not in Craft.USABLE or bag.get(item,0)<1:
			stock_to(id,"Eşya bulunamadı.")
			return
		if item=="tonic":
			d.stamina=float(d.get("max_stamina",100))
			d.boost=60.0
			d.exhausted=false
		elif d.hp>=d.get("max_hp",100):
			stock_to(id,"Canın zaten dolu.")
			return
		else: d.hp=minf(d.get("max_hp",100),d.hp+Growth.heal(d,20 if item=="bandage" else 50))
		if item!="tonic": Growth.train(d,"med",2)
		stores[id][item]-=1
		stock_to(id,Craft.NAMES[item]+" kullanıldı.")
		return
	var chained:=k.begins_with("chain/")
	if chained: k=k.trim_prefix("chain/")
	if waiting.size()>=3:
		stock_to(id,"Üretim sırası dolu.")
		return
	for other in [active]+waiting:
		if k in Craft.GEAR and other.get("item","")==k:
			stock_to(id,"Bu ekipman sırada.")
			return
	if k in Craft.TIER_TWO and not Build.tier_two(self,session.get_player(id).position):
		stock_to(id,"Tezgâh II gerekli · 4 m içine yaklaş")
		return
	var quote:=bag.duplicate()
	quote.field_tools=d.get("field_kit",{}).has("equipment")
	var boxes:=station_stock(id,quote)
	var order:=Craft.chain(k,n,quote) if chained else Craft.reserve(k,n,quote)
	if order.is_empty() or not pay_order(bag,boxes,order):
		stock_to(id,"Malzemeleri ve adedi kontrol et.")
		return
	commit_bag(id,bag)
	if active.is_empty(): orders[id]=order
	else:
		waiting.append(order)
		active.waiting=waiting
	stock_to(id)

func stock_to(id: int,message: String=""):
	supply_test(id)
	var bag:=combined(id)
	bag.melee="sabre" if preferred(id,"sabre") else "sword"
	bag.ranged="longbow" if preferred(id,"longbow") else "bow"
	bag.practice=stats[id].practice
	bag.field_tools=stats[id].get("field_kit",{}).has("equipment")
	bag.explore=stats[id].get("explore",false)
	station_stock(id,bag)
	var order: Dictionary=orders.get(id,{})
	if id==1: bench_sync(bag,order,message)
	else: bench_sync.rpc_id(id,bag,order,message)

@rpc("authority","call_remote","reliable")
func bench_sync(bag: Dictionary,order: Dictionary,message: String):
	ui.crafting.sync_server(bag,order,message)
	if not ui.crafting.visible and not message.is_empty(): feedback(message)

var removal:={}
func threshold_busy(obj)->bool:
	for actor in players.get_children():
		var offset:Vector3=obj.to_local(actor.position)
		if absf(offset.x)<2.35 and absf(offset.z)<.64 and offset.y> -1.85 and offset.y<2.66: return true
	return false

func salvage(id:int,obj,d:Dictionary):
	var error:=Build.can_remove(self,obj)
	if error!="":
		tell(id,error)
		return
	var now:=Time.get_ticks_msec()
	var check:Dictionary=removal.get(id,{})
	if check.get("instance",0)!=obj.get_instance_id() or now>check.get("until",0):
		removal[id]={"instance":obj.get_instance_id(),"until":now+2400}
		tell(id,"Sökmek için tekrar [G] · Temel maliyetin yarısı iade")
		return
	removal.erase(id)
	var slot:int=obj.get_index()
	var index:=-1
	for j in history.size():
		if history[j][0]!="structure": continue
		index+=1
		if index!=slot: continue
		var cost:Array=Build.PARTS[obj.structure_type]
		var wood:=floori(cost[1]*.5)
		var stone:=floori(cost[2]*.5)
		if Craft.mass(combined(id))+wood*Craft.MASS.wood+stone*Craft.MASS.stone>Craft.capacity(combined(id)):
			tell(id,"İade için çantada yer aç")
			return
		d.wood+=wood
		d.stone+=stone
		history.remove_at(j)
		record(["remove_module",slot],false)
		tell(id,"Söküldü · +%d odun · +%d taş"%[wood,stone])
		return

var camp_tick:=0.0
var station_time:=0.
var previous_structures:=[]

func advance_camp(dt: float):
	for fire in fires.get_children(): fire.advance(dt,rain() and forest.valley.below(fire.position)<.5)
	for tent in tents.get_children(): tent.advance(dt)
	station_time+=dt
	if station_time<.5: return
	var parts:=structures.get_children()
	for obj in parts:
		if obj.structure_type in Build.STATIONS and obj.structure_type in ["generator","rainbarrel","rack"]:
			var wet:bool=rain() and forest.valley.below(obj.position)<.5 and Build.cover(self,obj.position+Vector3.UP*.2)==0
			obj.station_tick(station_time,wet,parts)
	var available:=parts
	for obj in parts:
		if not obj.has_meta("outage"): continue
		var left:float=obj.get_meta("outage")-station_time
		if left<=0.:
			obj.remove_meta("outage")
		else:
			obj.set_meta("outage",left)
			if is_same(available,parts): available=parts.duplicate()
			available.erase(obj)
	power_grid(parts,available,station_time)
	for obj in parts:
		if obj.structure_type in ["sensor","shock","snare"]: Expedition.defend(self,obj,station_time)
	station_time=0.

func camp_state() -> Array:
	var result:=[[],[],[]]
	for f in fires.get_children(): result[0].append(f.state.duplicate())
	for t in tents.get_children(): result[1].append(t.state.duplicate())
	for obj in structures.get_children(): result[2].append(obj.state.duplicate(true))
	return result

@rpc("authority","call_remote","reliable")
func sync_camp(packet:Array):
	for k in mini(3,packet.size()):
		var group:Node=[fires,tents,structures][k]
		for i in mini(group.get_child_count(),packet[k].size()):
			var obj = group.get_child(i)
			if k==0:
				obj.state=packet[k][i]
			else:
				obj.state.merge(packet[k][i],true)
				obj.refresh_structure()

@rpc("authority","call_local","reliable")
func whistle(pos:Vector3):
	sound.whistle(pos)

func use_site(id:int,key:String):
	var site=forest.stream.sites
	if not site.handles.has(key): return
	var obj=site.handles[key]
	var player=session.get_player(id)
	var origin:Vector3=player.position+Vector3.UP*(1.15 if player.is_crouching else 1.6)
	var end:Vector3=obj.get_child(obj.get_child_count()-1).global_position if key=="door" else obj.global_position
	if origin.distance_to(end)>4.: return
	var query:=PhysicsRayQueryParameters3D.create(origin,end,1|8|16|32|256,[player.get_rid()])
	var result=player.get_world_3d().direct_space_state.intersect_ray(query)
	if result and result.collider!=obj: return
	if key=="note" or key.begins_with("photo"):
		tell(id,{"note":"12 Ekim · Kuzey devriyesi. İkinci düdüğe cevap verme.","photo0":"1978 · Kulübenin ilk bekçisi. Arkasında tek bir iz yok.","photo1":"1979 · İki bekçi. İkisinin de adı aynı."}[key])
		return
	var on:bool=not site.switches[key]
	record(["site",key,on])
	if on and key.begins_with("drawer") and not gone.has("R"+str(820+int(key.right(1)))):
		var item:="bandage" if key=="drawer0" else "fiber"
		grant(id,item,1 if item=="bandage" else 4)
		erase_item.rpc("R"+str(820+int(key.right(1))))
		tell(id,"+1 bandaj" if item=="bandage" else "+4 lif")
		stock_to(id)

# Bölümler ekipçe açılmış sandıklardan türetilir. Oylar yalnızca oturumda yaşar.
const RECORDS:={
	"R840":["Kulenin son çağrısı","Kule görevlisi","Dört kişi yardım istedi. Kaydı yavaşlatınca beşinci bir ses duydum. Benim sesimdi. Kuleye henüz varmamıştım."],
	"R842":["Deney 05","Laboratuvar defteri","KÖK, Taklitçi aracılığıyla bizi yuvalara gönderiyor. Her kırılan yuva bedenimizi değiştiriyor. Üçü susunca tesiste kalbi açığa çıkacak. Ana kayıt Sığınak 11’de."],
	"R868":["Açık kanal","Sığınak nöbetçisi","Tahliye vericisini susturdum. Piste gidecekseniz dikkat edin. Yardım çağrısıyla birlikte kaydın tamamı karşıya geçiyor."],
	"R843":["Son uçuş","Pilot","Depoda tek uçuşluk yakıt var. Ya sizi alırım ya da burada kalıp vericiyi sökersiniz. Yaklaşma izni için ekibin kararını bekliyorum."],
	"R865":["Ters faz","Kristal Geçidi saha notu","Kristalin içinden geçirilen işareti ters çevirdim. Kulaklıkta önce bir çığlık, sonra sadece kendi nefesim kaldı. Aynı filtreyi piste bağlayabiliriz."]
}
const REQUIRED:=["R840","R842","R868","R843"]
const FINALS:=[
	["Tahliye çağrısı yap","Beşinci yolcu","Helikopter vadiden ayrıldı. Pilot yolcu listesini iki kez kontrol etti. Kulenin boş frekansından bir ses daha geldi. “Ben de bindim.”"],
	["Vericiyi parçala","Son nöbet","Anten devrildi. Pilot rotasını denize çevirdi. Orman artık dışarıya ses gönderemiyor. Bu gece ateşin başında ilk nöbet sizde."],
	["Kristal filtreyi bağla","Temiz frekans","Parazit kesildi. Pilot bir ses denemesi istedi. Bu kez kulaklıktan tek bir yankı bile gelmedi. Pist ışıkları sönerken vadi sessizdi."]
]
var ending:=0
var ballots:={}
var assembly:=0
var assembly_tick:=0.

func objective()->String:
	for key in REQUIRED:
		if key not in gone:
			for lock in forest.LOCKS.get(key,[]):
				if lock not in gone: return lock
			return key
	return ""

func destination(key:String)->Vector3:
	if key=="": return forest.valley.zones.helipad
	var entry:Array=forest.ZONE_CACHES[int(key.substr(1))]
	return forest.valley.zones[entry[0]]+entry[1]

func at_pad(id:int)->bool:
	var d:Dictionary=stats[id]
	return d.down<=0 and d.hp>0 and not d.get("explore",false) and session.get_player(id).position.distance_to(destination(""))<=10.

func clear_ballots():
	ballots.clear()
	assembly=-1
	check_assembly(0.,true)

func check_assembly(dt:float,force:=false):
	if ending!=0: return
	assembly_tick-=dt
	if not force and assembly_tick>0.: return
	assembly_tick=.25
	if objective()!="": return
	var present:=0
	for id in stats:
		if at_pad(id): present+=1
	if present!=stats.size(): ballots.clear()
	if force or assembly!=present:
		record(["assembly",present,ballots.duplicate()],false)

func cast_vote(id:int,choice:int):
	if not multiplayer.is_server() or ending!=0 or objective()!="" or choice<1 or choice>3: return
	if choice==3 and "R865" not in gone: return
	for peer in stats:
		if not at_pad(peer):
			if not ballots.is_empty(): clear_ballots()
			tell(id,"Tüm ekip pistte ve ayakta olmalı. Keşif modunu kapatın.")
			return
	if ballots.get(id,0)==choice: return
	ballots[id]=choice
	check_assembly(0.,true)
	if ballots.size()!=stats.size(): return
	for result in range(1,4):
		if ballots.values().count(result)*2<=stats.size(): continue
		# Canlı efekt yalnızca oylama anında oynatılır.
		history.append(["ending",result])
		record(["ending",result,true],false)
		save_camp(true)
		return

func closest_power(unit,options:Array):
	var best=null
	var distance:=144.001
	for other in options:
		var d:float=unit.position.distance_squared_to(other.position)
		if d<distance:
			distance=d
			best=other
	unit.state.link=[] if not best else [best.position.x,best.position.y,best.position.z]
	return best

func power_grid(parts:Array,available:Array,dt:float):
	var sources:=[]
	var panels:=[]
	var cells:=[]
	var loads:=[]
	for unit in parts:
		match unit.structure_type:
			"generator":
				if unit.state.hp>0 and unit.state.power>0 and unit in available: sources.append(unit)
			"fuse": panels.append(unit)
			"battery": cells.append(unit)
			"lamp","monitor","cctv","sensor","shock": loads.append(unit)
	for panel in panels:
		var source=closest_power(panel,sources)
		panel.state.lit=source!=null and panel.state.hp>0 and not panel.state.off and panel in available
	for cell in cells:
		var panel=closest_power(cell,panels)
		if panel and cell.state.hp>0 and panel.state.hp>0 and not panel.state.off and panel in available:
			if panel.state.lit and not panel.state.link.is_empty():
				cell.state.charge=minf(90.,cell.state.charge+dt*2.)
			elif not panel.state.lit and cell.state.charge>0:
				cell.state.charge=maxf(0.,cell.state.charge-dt)
				panel.state.lit=true
		cell.state.lit=cell.state.charge>0.
		cell.refresh_module()
	for panel in panels: panel.refresh_module()
	for unit in loads:
		var panel=closest_power(unit,panels)
		unit.state.lit=unit.state.hp>0 and (panel.state.lit if panel else closest_power(unit,sources)!=null)
		unit.refresh_module()
