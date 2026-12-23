extends SceneTree
var game
func _initialize():
	run.call_deferred()

func run():
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	game = main.get_node("NetworkManager")
	var args := OS.get_cmdline_user_args()
	var role := "solo" if args.is_empty() else args[0]
	game.start(role in ["host","solo"],"127.0.0.1")
	print(role,game.running,game.get_node("../UI").status.text,get_multiplayer().multiplayer_peer)
	for i in 120:
		if i%20==0:
			print(get_multiplayer().get_peers(),game.running,game.get_node("../UI").status.text)
		await create_timer(0.05).timeout
		if not game.running:
			continue
		var id := get_multiplayer().get_unique_id()
		var p = game.get_node("../Players/"+str(id))
		if role == "host":
			if game.gone.size()==5 and game.get_node("../World/Fires").get_child_count()==1:
				game.phase = 0.7
				var d: Dictionary = game.stats[1]
				d.hp = 50
				game.survive(p,d,1)
				assert(d.warm and d.hp>50)
				p.position.x = 10
				game.survive(p,d,1)
				assert(not d.warm and d.hp<53)
				print("PASS host: pickup, build, heat, cold")
				if not args.is_empty() and args[0]=="host":
					await create_timer(4).timeout
				quit()
				return
		elif role in ["client","solo"]:
			for n in 5:
				p.position = Vector3((n-2)*1.55,0.02,0)
				p.get_node("Head").rotation.x = -0.57
				await physics_frame
				await physics_frame
				print("ray ",p.hint)
				assert(p.hint != "")
				p.use = true
				await create_timer(0.16).timeout
			print("inventory ",game.stats[id])
			assert(game.stats[id].wood==3 and game.stats[id].stone==2)
			p.position = Vector3(0,0.02,2)
			p.build = true
			await create_timer(0.4).timeout
			assert(game.stats[id].wood==0 and game.stats[id].stone==0)
			assert(game.get_node("../World/Fires").get_child_count()==1)
			print("PASS gameplay: ray, inventory, fire")
			if role == "solo":
				role = "host"
				continue
			await create_timer(1.8).timeout
			quit()
			return
		else:
			assert(game.gone.size()==5 and game.get_node("../World/Fires").get_child_count()==1)
			assert(game.phase>0.5 and game.get_node("../Players").get_child_count()>=2)
			print("PASS late join")
			quit()
			return
	print("FAIL timeout ",role,game.gone)
	quit(1)



