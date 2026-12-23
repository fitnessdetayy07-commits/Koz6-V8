extends Node
signal game_started
signal game_ended
signal player_joined(peer_id: int)
signal player_left(peer_id: int)
enum GameState { MAIN_MENU, CONNECTING, PLAYING, GAME_OVER }
const MAX_PLAYERS := 4
const DEFAULT_PORT := 7777
const MAP_SIZE := 4000.0
const DAY_DURATION := 600.0
var world_seed := 731
var current_state := GameState.MAIN_MENU
var players := {}

func start_game(value: int):
	world_seed = value
	current_state = GameState.PLAYING
	game_started.emit()

func register_player(id: int, player: CharacterBody3D):
	players[id] = player
	player_joined.emit(id)

func unregister_player(id: int):
	if players.erase(id):
		player_left.emit(id)

func get_player(id: int) -> CharacterBody3D:
	return players.get(id)

func get_local_player() -> CharacterBody3D:
	return get_player(multiplayer.get_unique_id())

func get_player_count() -> int:
	return players.size()

func is_playing() -> bool:
	return current_state == GameState.PLAYING

const SAVE := "user://save.json"
const TEST_SAVE := "user://test_camp.json"
const LEGACY := "user://camp4.save"

# ENet bağlantı numarası yeniden bağlanınca değişebilir.
static func profile_id() -> String:
	var path := "user://camp_profile.cfg"
	var cfg := ConfigFile.new()
	if cfg.load(path)==OK:
		var key: String=cfg.get_value("player","id","")
		if key.length()==32 and key.is_valid_hex_number(): return key
	var key:=Crypto.new().generate_random_bytes(16).hex_encode()
	cfg.set_value("player","id",key)
	cfg.save(path)
	return key

static func encode_value(value):
	if value is Vector3: return {"$v3":[value.x,value.y,value.z]}
	if value is Array: return value.map(encode_value)
	if value is Dictionary:
		var result:={}
		for k in value: result[k]=encode_value(value[k])
		return result
	return value

static func decode_value(value):
	if value is Array: return value.map(decode_value)
	if value is Dictionary:
		if value.has("$v3"):
			var v=value["$v3"]
			if not v is Array or v.size()!=3: return null
			for n in v:
				if not (n is float or n is int) or not is_finite(n): return null
			return Vector3(v[0],v[1],v[2])
		for k in value: value[k]=decode_value(value[k])
	if value is float and value==floor(value): return int(value)
	return value

static func write_world(path: String, data: Dictionary) -> Error:
	var tmp:=path+".tmp"
	var file:=FileAccess.open(tmp,FileAccess.WRITE)
	if not file: return FileAccess.get_open_error()
	file.store_string(JSON.stringify(encode_value(data),"\t",false,true))
	file.flush()
	var error:=file.get_error()
	file.close()
	if error!=OK: return error
	var dest:=ProjectSettings.globalize_path(path)
	# Yalnızca açılabilen önceki sürümü yedekle. Bozuk ana dosya sağlam yedeği ezmesin.
	if FileAccess.file_exists(path) and not read_world(path).is_empty():
		var backup:=dest+".bak"
		error=DirAccess.copy_absolute(dest,backup+".tmp")
		if error!=OK: return error
		error=DirAccess.rename_absolute(backup+".tmp",backup)
		if error!=OK: return error
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp),dest)

static func has_save(path:String)->bool:
	return FileAccess.file_exists(path) or FileAccess.file_exists(path+".bak") or (path==SAVE and FileAccess.file_exists(LEGACY))

static func read_world(path: String) -> Dictionary:
	if path==SAVE and not FileAccess.file_exists(path) and not FileAccess.file_exists(path+".bak"): path=LEGACY
	if not FileAccess.file_exists(path): return {}
	var file:=FileAccess.open(path,FileAccess.READ)
	if not file: return {}
	if path==LEGACY:
		var old=file.get_var(false)
		if not old is Array or old.size() not in [7,9,10]: return {}
		return {"seed":old[0],"phase":old[1],"day":old[2],"history":old[3],"gone":old[4],
			"next_item":old[5],"camp":old[9] if old.size()==10 else [],
			"players":{"host":{"stats":old[6],"inventory":old[7] if old.size()>=9 else {},
			"order":old[8] if old.size()>=9 else {}}}}
	var json:=JSON.new()
	if json.parse(file.get_as_text())!=OK: return {}
	var world=decode_value(json.data)
	if not world is Dictionary or world.get("version")!=1: return {}
	if not world.get("taken",{}) is Dictionary or not world.get("fish_stock",{}) is Dictionary: return {}
	for amount in world.get("fish_stock",{}).values():
		if not amount is int or amount<0 or amount>6: return {}
	if world.has("test_room") and not world.test_room is bool: return {}
	if not world.get("seed") is int or not world.get("day") is int or not world.get("next_item") is int: return {}
	if not (world.get("phase") is float or world.get("phase") is int): return {}
	if world.day<1 or world.phase<0 or world.phase>=1 or world.next_item<1000: return {}
	if not world.get("players") is Dictionary or not world.players.has("host"): return {}
	for player in world.players.values():
		if not player is Dictionary or not player.get("stats") is Dictionary: return {}
		if not player.get("inventory") is Dictionary or not player.get("order") is Dictionary: return {}
		if not player.stats.get("checkpoint") is Vector3: return {}
		if not player.stats.get("field_kit",{}) is Dictionary or not player.stats.get("atlas",[]) is Array: return {}
		for pos in [player.stats.checkpoint,player.get("position",Vector3.ZERO)]:
			if not pos is Vector3 or not pos.is_finite() or maxf(absf(pos.x),absf(pos.z))>MAP_SIZE*.5: return {}
		if not player.order.is_empty() and not player.order.has_all(["item","left","n"]): return {}
	if not world.get("camp") is Array or world.camp.size()!=3: return {}
	for group in world.camp:
		if not group is Array: return {}
		for state in group:
			if not state is Dictionary: return {}
	if not world.get("gone") is Array or not world.get("history") is Array: return {}
	for key in world.gone:
		if not key is String or not key.begins_with("R") or not key.substr(1).is_valid_int(): return {}
	var has_ending:=false
	var sizes:={"ending":2,"site":3,"cut":2,"fire":2,"tent":3,"structure":4,"drop":4,"parcel":5}
	for event in world.history:
		if not event is Array or event.is_empty() or event.size()!=sizes.get(event[0],-1): return {}
		match event[0]:
			"ending":
				if has_ending or not event[1] is int or event[1] not in [1,2,3]: return {}
				for needed in ["R840","R842","R868","R843","R866","R867"]:
					if needed not in world.gone: return {}
				if event[1]==3 and "R865" not in world.gone: return {}
				has_ending=true
			"site":
				if event[1] not in ["door","drawer0","drawer1"] or not event[2] is bool: return {}
			"cut":
				if not event[1] is String: return {}
			"tent","fire":
				if not event[1] is Vector3: return {}
			"structure":
				if event[1] not in ["chest","wall","spikes","bench"] and not preload("res://scripts/build_system.gd").PARTS.has(event[1]): return {}
				if not event[2] is Vector3 or not (event[3] is float or event[3] is int): return {}
			"parcel","drop":
				if not event[1] is int or not event[3] is Vector3: return {}
				if event[0]=="drop" and event[2] not in ["raw","wood","stone"]: return {}
				if event[0]=="parcel" and not event[4] is Dictionary: return {}
	return world

func reset_game():
	players.clear()
	world_seed = 731
	current_state = GameState.MAIN_MENU
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	game_ended.emit()
