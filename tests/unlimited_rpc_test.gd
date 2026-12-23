extends "res://tests/rpc_test.gd"

func run():
	var host=branch(1)
	host.free_test=true
	host.supply_test(1)
	var client=branch(2)
	await create_timer(.45).timeout
	assert(client.running and client.stats[2].unlimited and client.stats[2].wood==99)
	client.new_order("steel",50)
	await create_timer(.45).timeout
	assert(host.stores[2].steel==149 and host.stores[1].steel==99)
	assert(client.ui.crafting.stock.unlimited and client.ui.crafting.stock.steel==149)
	var late=branch(3)
	await create_timer(.45).timeout
	assert(late.running and late.stats[3].unlimited and late.stats[3].wood==99)
	assert(late.stats[3].pick and late.stats[3].arrows==99)
	print("PASS server-side test stock, instant remote crafting and late join")
	quit()
