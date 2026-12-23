extends SceneTree
# Üç bağımsız SceneMultiplayer, bellek içi paket kuyruğu.
class Bus extends MultiplayerPeerExtension:
	var id: int
	var target := 0
	var peers: Dictionary
	var queue := []
	var mode := MultiplayerPeer.TRANSFER_MODE_RELIABLE
	var channel := 0
	func _get_packet_script() -> PackedByteArray: return queue.pop_front()[1]
	func _put_packet_script(bytes: PackedByteArray) -> Error:
		for k in peers:
			if k != id and (target == k or (target <= 0 and k != -target)):
				peers[k].queue.append([id,bytes.duplicate(),mode,channel])
		return OK
	func _get_packet_peer() -> int: return queue[0][0]
	func _get_packet_mode() -> MultiplayerPeer.TransferMode: return queue[0][2]
	func _get_packet_channel() -> int: return queue[0][3]
	func _get_available_packet_count() -> int: return queue.size()
	func _get_max_packet_size() -> int: return 65535
	func _get_unique_id() -> int: return id
	func _is_server() -> bool: return id==1
	func _poll() -> void: pass
	func _close() -> void: pass
	func _set_target_peer(n: int) -> void: target=n
	func _set_transfer_channel(n: int) -> void: channel=n
	func _get_transfer_channel() -> int: return channel
	func _set_transfer_mode(n: MultiplayerPeer.TransferMode) -> void: mode=n
	func _get_transfer_mode() -> MultiplayerPeer.TransferMode: return mode
	func _get_connection_status() -> MultiplayerPeer.ConnectionStatus: return MultiplayerPeer.CONNECTION_CONNECTED
	func _is_server_relay_supported() -> bool: return false
	func _is_refusing_new_connections() -> bool: return false
	func _set_refuse_new_connections(_n: bool) -> void: pass

var peers := {}
func _initialize():
	run.call_deferred()

func branch(id: int):
	var holder := SubViewport.new()
	holder.own_world_3d = true
	holder.name = "Branch%d" % id
	root.add_child(holder)
	var api := SceneMultiplayer.new()
	set_multiplayer(api,holder.get_path())
	var game = load("res://scenes/main.tscn").instantiate()
	holder.add_child(game)
	game = game.get_node("NetworkManager")
	var bus := Bus.new()
	bus.id = id
	bus.peers = peers
	api.multiplayer_peer = bus
	for k in peers:
		peers[k].peer_connected.emit(id)
		bus.peer_connected.emit(k)
	peers[id] = bus
	if id==1:
		game.prepare(81780)
		game.add_player(1)
		game.begin()
	else:
		game.enter.rpc_id(1)
	return game

func run():
	var host = branch(1)
	var client = branch(2)
	await create_timer(0.3).timeout
	assert(client.running)
	var p = client.get_node("../Players/2")
	assert(p.is_multiplayer_authority() and not client.get_node("../Players/1").is_multiplayer_authority())
	for n in 5:
		p.position = Vector3((n-2)*1.55,0.02,0)
		p.get_node("Head").rotation.x = -0.57
		await physics_frame
		p.use = true
		await create_timer(0.14).timeout
	print(host.stats,client.stats)
	assert(client.stats[2].wood==3 and client.stats[2].stone==2)
	host.act(1,"R2",false)
	assert(host.stats[1].wood==0)
	p.position = Vector3(0,0.05,1)
	p.use_slot(5)
	assert(p.builder.mode=="fire")
	p.attack=true
	await create_timer(0.3).timeout
	assert(host.stats[2].wood==0 and client.stats[2].stone==0)
	host.stats[2].wet=1
	client.submit(p.position,0,"wet/0",false)
	await create_timer(0.45).timeout
	assert(client.fires.get_child(0).state.kind=="wet" and host.stats[2].wet==0)
	client.submit(p.position,0,"whistle",false)
	await create_timer(0.2).timeout
	assert(host.sound.call_sound and client.sound.call_sound)
	print("PASS remote fuel and whistle")
	var bush
	for obj in client.get_node("../World/Forest/Items").get_children():
		if obj.is_in_group("berry"):
			bush = obj
			break
	assert(bush != null)
	var before: Vector3 = p.position
	p.position = bush.position
	client.submit(p.position,0,str(bush.name),false)
	await create_timer(0.24).timeout
	assert(client.stats[2].berry==1)
	host.stats[2].food = 40
	host.stats[2].water = 35
	client.ui.workshop()
	await create_timer(0.2).timeout
	var menu=client.ui.crafting
	assert(menu.visible and menu.stock.berry==1)
	menu.request_action("food/berry")
	await create_timer(0.22).timeout
	assert(client.stats[2].berry==0 and client.stats[2].food>70 and client.stats[2].water>73)
	assert(menu.stock.berry==0)
	menu.close_menu()
	p.position = before
	print("PASS inventory")
	host.phase = 0.72
	host.wave_wait=0
	host.stats[2].wood=5
	p.position=Vector3(0,0,-5.7)
	for i in 4:
		host.stats[2].hit_wait=0
		client.submit(p.position,0,"hit/P0",false)
		await create_timer(0.09).timeout
	assert(not host.forest.nodes.has("P0"))
	p.position=before
	client.submit(p.position,-PI/2,"tent",false)
	await create_timer(0.14).timeout
	assert(host.tents.get_child_count()==1)
	print("PASS remote harvest and shelter")
	var late = branch(3)
	var fourth = branch(4)
	await create_timer(0.4).timeout
	assert(fourth.running and late.running)
	for world in [host,client,late,fourth]:
		assert(world.session.world_seed == 81780 and world.forest.trees == host.forest.trees)
		assert(world.session.get_player_count()==4)
		assert(not world.forest.nodes.has("P0") and world.forest.has_node("Items/R1001"))
		assert(world.fires.get_child(0).state.kind=="wet")
		assert(world.tents.get_child_count()==1 and world.enemies.get_child_count()==1)
		assert(world.session.get_local_player().camera.current)
		assert(world.session.get_local_player().hands.visible)
		print(world.name,world.gone,world.phase,world.session.get_player(2).position)
		assert(world.get_node("../Players").get_child_count()==4)
		assert(world.gone.size()==6 and not world.has_node("../World/Forest/Items/R3"))
		assert(world.get_node("../World/Fires").get_child_count()==1 and world.phase>0.7)
		assert(world.get_node("../Players/2").position.distance_to(Vector3(0,0,1))<0.2)
	p.rotation.y = 0.8
	p.get_node("Head").rotation.x = -0.33
	p.set_crouching(true)
	p.set_movement_enabled(false)
	await create_timer(0.40).timeout
	for other in [host,late,fourth]:
		var remote = other.session.get_player(2)
		assert(not remote.hands.visible and not remote.camera.current)
		assert(remote.is_crouching and is_equal_approx(remote.pitch,-0.33))
		assert(absf(remote.rotation.y-0.8)<0.04)
		assert(other.session.get_local_player().get_node("CollisionShape3D").shape.height>1.8)
	print("PASS 4 peers, authority, seed, pitch, crouch and yaw")
	set_multiplayer(null,late.get_parent().get_parent().get_path())
	late.get_parent().get_parent().queue_free()
	await process_frame
	peers.erase(3)
	peers[1].queue.clear()
	peers[1].peer_disconnected.emit(3)
	await create_timer(0.15).timeout
	assert(not client.has_node("../Players/3"))
	assert(fourth.session.get_player_count()==3)
	client.new_order("practice",1)
	await create_timer(0.2).timeout
	assert(not host.stats[2].practice and host.stats[1].practice)
	host.stats[2].hp=0
	var helper=fourth.session.get_local_player()
	helper.position=p.position+Vector3.RIGHT
	await create_timer(0.3).timeout
	assert(p.is_downed and fourth.session.get_player(2).is_downed)
	for i in 24:
		fourth.submit(helper.position,0,"help/2",false)
		await create_timer(0.1).timeout
	assert(not p.is_downed and client.stats[2].hp>30)
	print("PASS revive RPC")
	assert(host.stores[2].fiber==3 and host.stores[2].hard==1)
	host.grant(2,"iron",2)
	host.grant(2,"strap",1)
	client.ui.workshop()
	await create_timer(0.18).timeout
	var bench=client.ui.crafting
	assert(bench.stock.iron==2 and bench.visible)
	bench.jump("pick")
	bench.produce()
	await create_timer(0.18).timeout
	assert(host.stores[2].iron==0 and host.orders.has(2))
	assert(not host.stores[1].has("iron") and not host.stores[2].has("pick"))
	client.new_order("pick",1)
	client.new_order("rope",1)
	await create_timer(0.25).timeout
	assert(bench.job.waiting.size()==1 and host.stores[2].fiber==0)
	bench.cancel.pressed.emit()
	await create_timer(0.25).timeout
	assert(bench.job.waiting.is_empty() and host.stores[2].fiber==3)
	await create_timer(2.25).timeout
	assert(bench.stock.pick==1 and host.stores[2].pick==1)
	assert(not host.stores[1].has("pick") and not host.orders.has(2))
	bench.close_menu()
	print("PASS remote crafting and no double deduction")
	print("PASS RPC")
	peers.clear()
	quit()


