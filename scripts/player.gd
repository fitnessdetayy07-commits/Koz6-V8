extends CharacterBody3D
const Models = preload("res://scripts/models.gd")
const STAND := 1.85
const CROUCH := 1.15
@export_group("Movement")
@export var walk_speed := 4.5
@export var sprint_speed := 7.5
@export_enum("off","realistic","mute_sprint") var sprint_footstep_mode: String = "realistic"
@export var crouch_speed := 2.2
@export var acceleration := 22.0
@export var friction := 26.0
@export var air_acceleration := 6.0
@export var jump_force := 5.5
@export var gravity := 18.0
@export_group("Camera")
var mouse_axes:=Vector2.ONE
@export var mouse_sensitivity := 0.002
@export var head_bob_enabled := true
@export var bob_amplitude := 0.035
@export var normal_fov := 80.0
@export var sprint_fov := 87.0
@onready var game = get_node("../../NetworkManager")
@onready var camera: Camera3D = $Head/CameraPivot/Camera3D
@onready var ray: RayCast3D = $Head/CameraPivot/Camera3D/InteractionRay
@onready var hands: Node3D = $Head/CameraPivot/Camera3D/HandPivot
var is_crouching := false
var is_sprinting := false
var can_sprint := true
var movement_enabled := true
var is_downed := false
var rescue := 0.0
var down_left := 0.0
var consent_voice_clone: bool = false
var name_tag: Label3D

func clone_stance() -> Vector3:
	var look: float = $Head.rotation.x if is_multiplayer_authority() else pitch
	return Vector3(.73 if is_crouching else 1.0,clampf(look,-1.4,1.4)*.62,-1.45 if is_downed else 0.0)

var hero_tag:=""
var tag_distance := -1
var tag_pixel := Vector2.INF

static func teammate_name(id: int) -> String:
	return "Kaptan" if id==1 else "Kampçı %04d" % (id%10000)
var attack := false
var builder = preload("res://scripts/build_system.gd").new()
var help_tick := 0.0
var helping := false
var goal := Vector3.ZERO
var angle := 0.0
var pitch := 0.0
var elapsed := 0.0
var use := false
var context_id:=0
var context_age:=0.
var context_released:=false

func tick_context(obj,delta:float)->bool:
	if not context_id: return false
	if not movement_enabled or not captured or is_downed or builder.mode!="" or not is_instance_valid(obj) or obj.get_instance_id()!=context_id or attack:
		context_id=0
		return false
	context_age+=delta
	if context_age<.34 and not context_released: return false
	context_id=0
	if context_age>=.34:
		game.ui.open_build(true)
		return true
	if obj.get_meta("structure","")=="bench" and obj.state.hp>0:
		game.ui.workshop()
		return true
	use=true
	return false
var build := false
var hint := ""
var previous := Vector3.ZERO
var pace := 0.0
var swing := 0.0
var bob_time := 0.0
var captured := true

var lantern:=OmniLight3D.new()
const Harvest = preload("res://scripts/harvest.gd")
# Hız, ganimet çarpanı, azami dayanıklılık
const TOOLS = {
	"stone_axe": [1.0, 1.0, 40],
	"iron_axe": [1.25, 1.5, 80],
	"steel_axe": [1.5, 2.0, 120],
	"pick": [1.0, 1.0, 80]
}
static func harvest_duration(tier: String, sweet: bool) -> float:
	var speed: float = TOOLS[tier][0] if tier != "" else 1.0
	return .43 / (speed * (Harvest.SWEET_MULTIPLIER if sweet else 1.0))

@export_range(0.0, 2.0, .05) var hit_shake_strength := 1.0
const SHAKE_DURATION := .14
var shake_time := 0.0

static func tool_state(data: Dictionary, bag: Dictionary, kind: String) -> Dictionary:
	var slot := "pick" if kind == "rock" and bag.get("pick", 0) > 0 else "axe"
	if slot == "axe" and bag.get("axe", 0) == 0: return {}
	var name_id := "pick" if slot == "pick" else "stone_axe"
	if not data.has("tools"): data.tools = {}
	if not data.tools.has(slot):
		var capacity: int = TOOLS[name_id][2]
		data.tools[slot] = {"tier":name_id, "durability":capacity, "max_durability":capacity}
	return data.tools[slot]

static func repair_tool(state: Dictionary, data: Dictionary) -> String:
	if state.is_empty(): return "Önce taş balta üret"
	if state.durability >= state.max_durability: return "Tamir gerekmiyor"
	if data.stone < 1: return "Tamir için 1 taş gerekli"
	data.stone -= 1
	state.durability = state.max_durability
	return "Alet tamir edildi"

static func upgrade_tool(state: Dictionary, bag: Dictionary) -> String:
	if state.is_empty(): return "Önce taş balta üret"
	if state.tier == "steel_axe": return "Balta son kademede"
	var metal := "iron" if state.tier == "stone_axe" else "steel"
	if bag.get(metal, 0) < 2: return "2 demir külçe gerekli" if metal == "iron" else "2 çelik gerekli"
	bag[metal] -= 2
	state.tier = metal + "_axe"
	state.max_durability = TOOLS[state.tier][2]
	state.durability = state.max_durability
	return "Balta yükseltildi"

func hit_position(target: Node3D) -> Vector3:
	if not is_multiplayer_authority():
		$Head.rotation.x = pitch
		$Head.position.y = 1.0 if is_crouching else 1.65
	ray.force_raycast_update()
	return ray.get_collision_point() if ray.get_collider() == target else Vector3.INF

func impact_feedback(duration: float):
	if not is_multiplayer_authority(): return
	shake_time = SHAKE_DURATION
	if hands.swing > 0:
		hands.swing *= duration / hands.swing_duration
		hands.swing_duration = duration
		Harvest.hit_stop(hands)
		if hands.stop_length>0.0:
			shake_time+=maxf(0.0,hands.stop_start-(duration-hands.swing))

func structure_key(target: Node, action: String) -> String:
	var group := "tent" if target.get_parent()==game.tents else "base"
	var key:="%s/%s/%d" % [action,group,target.get_index()]
	if target.structure_type in builder.PARTS: key+="/"+builder.stamp(target)
	return key

var rig=preload("res://scripts/body_motion.gd").new()

func _ready():
	collision_mask |= 512
	lantern.visible=false
	lantern.position=Vector3(0,1.65,0)
	lantern.omni_range=8
	lantern.light_energy=2.6
	lantern.light_color=Color("ffbd72")
	add_child(lantern)
	goal = position
	previous = position
	var local := is_multiplayer_authority()
	Models.camper($Visuals,int(str(name)))
	rig.bind(self)
	hands.visible = local
	ray.enabled = local
	ray.add_exception(self)
	$CeilingCheck.enabled = local
	$CeilingCheck.add_exception(self)
	set_process_unhandled_input(local)
	set_process(true)
	add_child(builder)
	builder.top_level=true
	builder.hide()
	if local:
		$Head.rotation.x=-0.172
		camera.make_current()
		set_movement_enabled(true)
	else:
		name_tag=Label3D.new()
		name_tag.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		name_tag.fixed_size=true
		name_tag.pixel_size=.00075
		name_tag.font_size=24
		name_tag.outline_size=6
		add_child(name_tag)

func set_movement_enabled(value: bool):
	movement_enabled = value
	captured = value
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if value else Input.MOUSE_MODE_VISIBLE
	if not value:
		context_id=0
		builder.choose("")
		attack=false
		use = false
		build = false
		is_sprinting = false
		velocity.x = 0
		velocity.z = 0

var ride:Node3D
var motor:=0.
var throttle:=Vector2.ZERO
var input_age:=0.
var nav_time:=0.

func drive_local(dt:float):
	var control:bool=movement_enabled and captured and not is_downed
	throttle=Input.get_vector("move_left","move_right","move_forward","move_backward") if control else Vector2.ZERO
	input_age=0.
	elapsed+=dt
	if elapsed>=.05:
		elapsed=0.
		if not multiplayer.is_server(): game.steering.rpc_id(1,throttle)
	hands.hide()
	view_local(dt)
	nav_time-=dt
	if nav_time<=0.:
		hint=game.Expedition.navigation(game,self)
		nav_time=.2

func _unhandled_input(event):
	if not is_multiplayer_authority() or not movement_enabled or not game.running:
		return
	if is_instance_valid(ride):
		if event.is_action_pressed("interact"):
			if multiplayer.is_server(): game.Expedition.leave(game,self)
			else: game.dismount.rpc_id(1)
		elif event.is_action_pressed("pause"):
			captured=false
			Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		elif event is InputEventMouseButton and event.pressed and not captured:
			captured=true
			Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
		elif event is InputEventMouseMotion and captured:
			$Head.rotation.x=clampf($Head.rotation.x-event.relative.y*mouse_sensitivity,-1.1,.7)
		return
	if event.is_action_released("interact") and context_id:
		context_released=true
		return
	if event.is_action_pressed("cancel_build") and builder.mode=="" and captured and not is_downed:
		ray.force_raycast_update()
		var aimed=ray.get_collider()
		var kit:Dictionary=game.stats[multiplayer.get_unique_id()]
		if equipped and (kit.get("shield",false) or kit.get("sword",false)) and (not aimed or aimed.get_meta("kind","")=="wolf" or (not aimed.has_meta("action") and not aimed.has_meta("structure") and not aimed.has_meta("loot") and not aimed.has_meta("site") and not aimed.has_meta("encounter"))):
			context_id=0
			game.submit(position,rotation.y,"guard",false)
			return
		game.ui.open_build(true)
		return
	if event.is_action_pressed("cancel_build") or (event.is_action_pressed("pause") and builder.mode!=""):
		builder.choose("")
		return
	if event.is_action_pressed("pause"):
		captured = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	if is_downed: return
	if not captured:
		if event is InputEventMouseButton and event.pressed:
			captured = true
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	var pressed:bool=(event is InputEventKey or event is InputEventMouseButton) and event.is_pressed() and not event.is_echo()
	var hotkey:int=game.ui.prefs.binds.code(event) if pressed else 0
	if pressed:
		if hotkey in [KEY_F4,KEY_B]:
			game.ui.open_build()
			return
		if builder.mode in builder.PARTS:
			if hotkey==KEY_R:
				builder.turns=(builder.turns+1)%4
				builder.plan_tick=0.
				return
			if hotkey in [KEY_Q,KEY_E]:
				builder.browse(1 if hotkey==KEY_E else -1)
				return
	if builder.mode in builder.PARTS and event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		builder.browse(1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1)
		return
	if hotkey==-MOUSE_BUTTON_MIDDLE:
		game.submit(position,rotation.y,"ping",false)
		return
	if pressed:
		var mode: String = {KEY_7:"wall",KEY_8:"spikes",KEY_9:"bench",KEY_0:"chest"}.get(hotkey,"")
		if mode!="" and not is_downed:
			builder.choose("" if builder.mode==mode else mode)
			return
	if pressed and builder.mode=="":
		var code:int=hotkey
		if code==KEY_Q:
			game.submit(position,rotation.y,"angle",false)
			return
		var command:String={KEY_U:"upgrade_axe",KEY_X:"shoot",KEY_V:"whistle",KEY_J:"wash",KEY_6:"eat/burnt"}.get(code,"")
		var target=ray.get_collider()
		if code==KEY_F and target and str(target.get_meta("encounter","")).begins_with("talk/"):
			command="probe/"+str(target.get_meta("encounter")).get_slice("/",1)
		if code == KEY_K:
			var on_rock: bool = target != null and target.get_meta("kind", "") == "rock"
			command = "repair_pick" if on_rock and hands.active_tool == "pick" else "repair_axe"
		if target and target.has_meta("structure"):
			var actions := {KEY_K:"repair"}
			if target.structure_type in builder.PARTS: actions[KEY_G]="salvage"
			if target.structure_type in builder.EDGES: actions[KEY_U]="upgrade"
			if target.get_meta("structure") in ["wall","tent"]: actions[KEY_U]="upgrade"
			if target.get_meta("structure")=="chest":
				actions.merge({KEY_F:"deposit",KEY_G:"withdraw"})
			if actions.has(code): command=structure_key(target,actions[code])
		if target and target.has_meta("action") and command=="":
			var fire:bool=target.get_meta("action")=="cook"
			var options:Dictionary={KEY_O:"fuel",KEY_N:"canopy",KEY_F:"wood",KEY_G:"wet",KEY_T:"resin",KEY_Y:"stone",KEY_R:"ash"} if fire else {KEY_Y:"bed",KEY_G:"garden"}
			if options.has(code):
				command=options[code]+"/"+str(target.get_parent().get_index() if fire else target.get_index())
		if code==KEY_G and command=="":
			command="drop/"
			if recent_slot in [1,2,3] and Time.get_ticks_msec()<highlight_until:
				command+=["berry","cooked","bottle"][recent_slot-1]
		if code==KEY_R and command=="":
			hands.inspect()
			return
		if command!="":
			if command=="shoot" and game.stats[multiplayer.get_unique_id()].arrows>0: hands.draw_bow()
			game.submit(position,rotation.y,command,false)
			return
	if event is InputEventMouseMotion:
		rotate_y(-event.relative.x*mouse_sensitivity*mouse_axes.x)
		$Head.rotation.x = clampf($Head.rotation.x-event.relative.y*mouse_sensitivity*mouse_axes.y,-deg_to_rad(85),deg_to_rad(85))
	if event.is_action_pressed("interact"):
		if game.detector.watching:
			game.detector.select(0)
			use=false
			return
		ray.force_raycast_update()
		var focus=ray.get_collider()
		if captured and builder.mode=="" and focus and (focus.has_meta("structure") or focus.has_meta("action")):
			context_id=focus.get_instance_id()
			context_age=0.
			context_released=false
		else: use=true
	if event.is_action_pressed("build_fire"):
		builder.choose("" if builder.mode=="fire" else "fire")
	if event.is_action_pressed("build_shelter"):
		game.ui.open_build()
	if event.is_action_pressed("attack"):
		attack=true
	for i in range(1,6):
		if event.is_action_pressed("quick_slot_%d"%i):
			use_slot(i)

var equipped:=true
var recent_slot:=0
var highlight_until:=0

func active_slot() -> int:
	if is_downed: return 0
	if Time.get_ticks_msec()<highlight_until: return recent_slot
	if builder.mode=="fire": return 5
	return 4 if equipped and builder.mode=="" else 0

func use_slot(n:int):
	if not is_multiplayer_authority() or is_downed or not game.running or not movement_enabled: return
	if not captured:
		Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
		captured=true
	highlight_until=0
	if n>=1 and n<=3:
		game.eat(["berry","cooked","bottle"][n-1])
		recent_slot=n
		highlight_until=Time.get_ticks_msec()+420
	elif n==4:
		equipped=not equipped if builder.mode=="" else true
		builder.choose("")
		hands.get_node("ToolHolder").visible=equipped
	elif n==5:
		builder.choose("" if builder.mode=="fire" else "fire")


func set_crouching(value: bool):
	if is_crouching == value:
		return
	is_crouching = value
	var h := CROUCH if value else STAND
	$CollisionShape3D.shape.height = h
	$CollisionShape3D.position.y = h/2

var pack_load:=0.
var weigh_in:=0.
const KG:={"wood":1.3,"stone":1.75,"plank":1.6,"bottle":.74,"raw":.45,"fish":.6,"ore":2.1,"coal":.85,"iron":2.4,"sulfur":.62,"axe":1.4,"pick":2.55,"sword":1.25,"hammer":1.75,"bow":.8}
static func carried_mass(stats:Dictionary,bag:Dictionary)->float:
	if stats.get("practice",false) or stats.get("explore",false) or bag.get("unlimited",false): return 0.
	var kg:=0.
	for key in KG:
		kg+=float(stats.get(key,bag.get(key,0)))*KG[key]
	return maxf(0.,kg)

func move_local(delta: float):
	weigh_in-=delta
	if weigh_in<=0.:
		weigh_in=.24
		var id:=multiplayer.get_unique_id()
		var bag:Dictionary=game.stores.get(id,{}) if multiplayer.is_server() else game.ui.crafting.stock
		pack_load=smoothstep(6.,38.,carried_mass(game.stats.get(id,{}),bag))
	var control: bool = movement_enabled and captured and not is_downed
	var input_dir := Vector2.ZERO
	if control:
		input_dir = Input.get_vector("move_left","move_right","move_forward","move_backward")
		if Input.is_action_pressed("crouch"):
			set_crouching(true)
		elif is_crouching:
			$CeilingCheck.force_shapecast_update()
			if not $CeilingCheck.is_colliding():
				set_crouching(false)
	is_sprinting = can_sprint and not is_crouching and input_dir.y < -0.1 and Input.is_action_pressed("sprint") and is_on_floor()
	var speed := crouch_speed if is_crouching else (sprint_speed if is_sprinting else walk_speed)
	var fast: bool = game.stats.get(multiplayer.get_unique_id(),{}).get("explore",false)
	if fast and control and not is_crouching and Input.is_action_pressed("sprint"):
		speed=sprint_speed*5.0
		is_sprinting=input_dir.length_squared()>0
	var target := basis*Vector3(input_dir.x,0,input_dir.y)*speed
	var rate := acceleration if input_dir.length_squared()>0 else friction
	if not is_on_floor():
		rate = air_acceleration
	if is_on_floor() and not fast:
		rate*=1.-pack_load*(.24 if input_dir.length_squared()>0 else .12)
	if fast: rate*=8.0
	var flat := Vector2(velocity.x,velocity.z).move_toward(Vector2(target.x,target.z),rate*delta)
	velocity.x = flat.x
	velocity.z = flat.y
	if control and is_on_floor() and not is_crouching and Input.is_action_just_pressed("jump"):
		velocity.y = jump_force
	else:
		velocity.y = maxf(-45,velocity.y-gravity*delta)
	game.forest.stream.ensure(position)
	floor_max_angle=PI/4
	for floor_piece in game.structures.get_children():
		if floor_piece.structure_type=="stairs" and builder.flat(position,floor_piece.position)<2.25:
			floor_max_angle=.953
			break
	move_and_slide()
	position.x = clampf(position.x,-game.limit,game.limit)
	position.z = clampf(position.z,-game.limit,game.limit)

func view_local(delta: float):
	shake_time = maxf(0, shake_time - delta)
	var age:=maxf(0.0,SHAKE_DURATION-shake_time)
	var envelope:=smoothstep(0.0,SHAKE_DURATION,shake_time)*hit_shake_strength
	camera.h_offset = sin(age*114.0)*.017*envelope
	camera.v_offset = sin(age*156.0)*.012*envelope
	var speed := Vector2(velocity.x,velocity.z).length()
	var offset := Vector3.ZERO
	if is_on_floor() and speed>0.2 and head_bob_enabled:
		bob_time += delta*10*speed/walk_speed
		var amount := bob_amplitude*(0.5 if is_crouching else (1.35 if is_sprinting else 1.0))
		offset = Vector3(0.55*cos(bob_time*0.5),sin(bob_time),0)*amount
	$Head/CameraPivot.position = $Head/CameraPivot.position.lerp(offset,1.0-exp(-14*delta))
	$Head.position.y = lerpf($Head.position.y,1.0 if is_crouching else 1.65,1.0-exp(-12*delta))
	camera.fov = lerpf(camera.fov,sprint_fov if is_sprinting else normal_fov,1.0-exp(-8*delta))

func _physics_process(delta):
	if not game.running:
		return
	if is_multiplayer_authority():
		var line:Dictionary=game.stats[multiplayer.get_unique_id()].get("cast",{})
		float_point=line.get("bobber",Vector3.ZERO)
		biting=line.get("wait",1.)<=0.
	if float_point!=Vector3.ZERO or (rod and rod.visible): draw_line_rig()
	if not is_multiplayer_authority():
		if not multiplayer.is_server():
			position = goal if position.distance_squared_to(goal)>25.0 else position.lerp(goal, minf(1,delta*16))
			rotation.y = lerp_angle(rotation.y,angle,minf(1,delta*16))
		return
	if is_instance_valid(ride):
		drive_local(delta)
		return
	move_local(delta)
	view_local(delta)
	ray.force_raycast_update()
	var obj := ray.get_collider()
	if tick_context(obj,delta): return
	var kit:Dictionary=game.stats[multiplayer.get_unique_id()]
	var kind:String=obj.get_meta("kind","") if obj else ""
	hands.consume(kit)
	var tool:="axe"
	if kind=="rock" and kit.pick: tool="pick"
	if (kind in ["wolf","mimic","animal"] or (obj and str(obj.get_meta("encounter","")).begins_with("nest/"))) and kit.sword: tool="sword"
	hands.show_tool(tool)
	hint = ""
	var key := ""
	help_tick-=delta
	if is_downed:
		builder.choose("")
		hands.hide()
		$Head.position.y=0.46
		attack=false
		use=false
		build=false
	else:
		hands.visible=true
	var holding_help := false
	if movement_enabled and captured and not is_downed:
		for other in game.players.get_children():
			if other!=self and other.is_downed and other.position.distance_to(position)<2.7 and -basis.z.dot(position.direction_to(other.position))>0.62:
				obj=other
				break
	if builder.mode!="":
		hint=builder.update_preview(game,self,game.stats[multiplayer.get_unique_id()])
		var placing:=attack
		attack=false
		if placing and builder.active:
			build=builder.mode=="fire"
			key="" if build else builder.mode
			use=true
			if builder.mode in builder.PARTS:
				key="house/%s/%d"%[builder.mode,builder.turns]
				builder.plan_tick=0.
			else: builder.choose("")
	elif obj and not is_downed:
		if use and hands.visible and (obj.has_meta("site") or obj.has_meta("loot")):
			hands.reach_out()
		if obj.has_meta("encounter"):
			key=str(obj.get_meta("encounter"))
			var zone:=key.get_slice("/",1)
			if key.begins_with("core/"):
				hint="[Sol tık] KÖK · %s · %d/36"%[game.story.PARTS[game.story.stage()],game.story.hp]
				use=attack and equipped and hands.swing<=0
			elif key.begins_with("nest/"):
				hint="[Sol tık] Yuvayı kır · %d/8"%game.encounters.health.get(zone,8)
				use=attack and equipped and hands.swing<=0
			else:
				var prompt:="Görevi al"
				if kit.get("task_from","")!="": prompt="Konuş"
				if kit.get("casebook",{}).has(zone): prompt="İpucu"
				hint="%s · Güven %d/100 · [E] %s · [F] Sorgula"%[game.encounters.FACES[zone][0],kit.get("face_trust",50),prompt]
		elif obj.has_meta("site"):
			key="site/"+str(obj.get_meta("site"))
			hint="[E] "+str(obj.get_meta("label"))
		elif obj.has_meta("loot"):
			key=str(obj.name)
			if obj.has_meta("parcel"):
				hint="[E] Al · "+game.Craft.NAMES[obj.get_meta("parcel")]
			else:
				hint="[E] Topla: "+str({"supplies":"Malzeme sandığı","plants":"Şifalı ot ve lif","wood":"Odun","stone":"Taş","berry":"Meyve","water":"Su","raw":"Çiğ et","carcass":"Deri, kemik ve çiğ et"}[obj.get_meta("loot")])
			if obj.get_meta("loot")=="supplies":
				var lock:String=game.lock_hint(key)
				hint="[E] Malzeme sandığını aç" if lock=="" else "Kilitli · "+lock
		elif kind=="animal":
			hint="%s · %d can   [Sol tık] Vur   [X] Yay"%[obj.TYPES[obj.species][0],obj.hp]
			if attack and equipped and hands.swing<=0:
				key="hit/"+str(obj.name)
				use=true
		elif obj.has_meta("kind"):
			hint="[Sol tık] "+str({"pine":"Ağaç kes","log":"Kütük parçala","rock":"Kaya kır","wolf":"Kurda vur","mimic":"Geri püskürt"}[obj.get_meta("kind")])
			if tool=="pick": hint="[Sol tık] Kazmayla kır"
			if tool=="sword": hint="[Sol tık] Kılıçla vur"
			if kind=="wolf": hint=obj.title()+" · "+obj.BESTIARY[obj.archetype][2]+"  [Sol tık] Vur"
			if kind=="wolf" and kit.get("sabre",false): hint+=" · Dağ Palası"
			if kind=="wolf" and kit.get("counter",0.)>0.: hint+=" · Karşı vuruş!"
			if kind not in ["wolf","mimic"]:
				if kind == "rock":
					hint += " · " + str({"stone":"Taş","iron":"Demir","coal":"Kömür","sulfur":"Kükürt"}[obj.get_meta("ore_type")])
				var state: Dictionary = kit.get("tools", {}).get(tool, {})
				if not state.is_empty():
					var label: String = {"stone_axe":"Taş balta","iron_axe":"Demir balta","steel_axe":"Çelik balta","pick":"Kazma"}[state.tier]
					hint += " · %s %d/%d" % [label, state.durability, state.max_durability]
					if state.durability < state.max_durability: hint += " [K] Tamir"
					if tool == "axe" and state.tier != "steel_axe": hint += " [U] Yükselt"
				if Harvest.sweet(obj, ray.get_collision_point()): hint += " ★ +%50"
			if not equipped: hint="[4] Alet kuşan"
			if attack and equipped and hands.swing<=0:
				key="hit/"+str(obj.name)
				use=true
		elif obj.has_meta("structure") and obj.get_parent()==game.structures:
			var title:String=builder.PARTS.get(obj.structure_type,[builder.LABELS.get(obj.structure_type,"Yapı")])[0]
			hint="%s   •   %d/%d can\n[Sağ tık] İşlemler"%[title,obj.state.hp,obj.state.max_hp]
			if obj.structure_type=="bench" and obj.state.hp>0: hint="Tezgâh II · [E] Üret · [E] basılı tut · İşlemler"
			if obj.structure_type=="atv":
				hint="[E] Bin · %d m   [Sağ tık] Yakıt / bagaj / tamir"%obj.state.tank if obj.state.hp>0 else "Sağ tık · Tamir et"
				key=structure_key(obj,"operate")
			if obj.structure_type=="snare":
				hint="Kapan kurulu" if obj.state.armed else "[E] Kapanı kur"
				key=structure_key(obj,"operate")
			if obj.structure_type in ["sensor","shock"]: hint=title+(" · Aktif" if obj.state.lit else " · Güç yok")
			if obj.structure_type in ["monitor","cctv"]:
				if obj.state.hp<=0: hint="Hasarlı   •   Sağ tık ile tamir et"
				elif not obj.state.lit: hint=title+"   •   Güç yok · Jeneratör veya sigorta (12 m)"
				elif obj.structure_type=="monitor":
					hint="[E] Yayını kapat" if game.detector.station==obj else "[E] Dış kamerayı izle  •  [Ctrl] Otur"
					if use:
						game.detector.watch(obj)
						use=false
				else: hint="Dış kamera   •   Güç açık"
			if obj.structure_type=="fuse":
				hint="[E] Sigorta · "+("Devre dışı" if obj.state.off else "Enerji var" if obj.state.lit else "Güç yok")
				key=structure_key(obj,"operate")
			if obj.structure_type=="battery": hint="Akü · %d / 90 sn"%int(obj.state.charge)
			if obj.structure_type in ["door","rainbarrel","generator","rack","chest"]: hint+="    [E] Kullan"
			if obj.structure_type in ["door","rainbarrel","generator","rack"]: key=structure_key(obj,"operate")
			if obj.get_meta("structure")=="chest":
				key=structure_key(obj,"stack")
				if attack:
					use=true
					attack=false
			if obj.structure_type=="chest":
				hint="Sandık · %s · [E] Aktar · [E] basılı tut · İşlemler"%("Üretime açık" if obj.state.get("shared",false) else "Bağımsız")
		elif obj.has_meta("action"):
			key=obj.get_meta("action")
			var fire:bool=key=="cook"
			var station=obj.get_parent() if fire else obj
			key+="/"+str(station.get_index())
			if fire:
				hint="Ateş   •   %d sn     %s\n[E] basılı tut · Dal, yakıt ve işlemler"%[ceili(station.state.left),station.meal_prompt(kit)]
			else:
				hint="Çadır   •   %d/%d can\n[E] Dinlen     [Sağ tık] İşlemler"%[station.state.hp,station.state.max_hp]
		elif obj.get_parent()==game.players and obj.is_downed:
			hint="[E basılı] Kaldır · %d%% · %d sn" % [int(obj.rescue*50),ceili(obj.down_left)]
			holding_help=movement_enabled and captured and Input.is_action_pressed("interact")
			if holding_help and help_tick<=0:
				key="help/"+str(obj.name)
				use=true
				help_tick=0.1
	if context_id:
		hint="İşlemler  ·  %d%%"%mini(100,roundi(context_age/.34*100))
	elif kit.get("block_time",0.)>0.: hint="Savunma · Önünü koru"
	elif kind=="wolf" and (kit.get("sword",false) or kit.get("shield",false)): hint+=" · [Sağ tık] Savun"
	if hint=="" and not is_downed and kit.arrows>0 and builder.mode=="":
		var eye:=global_position+Vector3.UP*(1. if is_crouching else 1.65)
		var q:=PhysicsRayQueryParameters3D.create(eye,eye-$Head.global_basis.z*(36. if kit.get("longbow",false) else 24.),255|256|512,[get_rid()])
		var hit:=get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty() and hit.collider.get_parent()==game.wildlife:
			var prey=hit.collider
			hint="[X] %s · %d can · %d m"%[prey.TYPES[prey.species][0],prey.hp,roundi(position.distance_to(prey.position))]
	if (use and not holding_help) or attack: rig.interrupted=.28
	if holding_help: rig.target_id=int(str(obj.name))
	if helping and not holding_help:
		rig.target_id=0
		game.submit(position,rotation.y,"help_stop",false)
		help_tick=0.0
	helping=holding_help
	if attack and equipped and hands.visible and hands.swing<=0:
		hands.swing_duration = .42
		if obj and kind in ["pine","log","rock"] and obj.has_meta("kind"):
			var tier: String = kit.get("tools", {}).get(tool, {}).get("tier", "stone_axe")
			hands.swing_duration = harvest_duration(tier, Harvest.sweet(obj, ray.get_collision_point()))
		hands.swing = hands.swing_duration
		game.audio_effect("axe")
	attack=false
	elapsed += delta
	if elapsed >= 0.05 or use or build:
		elapsed = 0
		game.submit(position,rotation.y,key if use else "",build)
	use = false
	build = false

var remote_cut:=0.
var remote_duration:=.43
var remote_tool:MeshInstance3D

func harvest_pose(duration:float,rock:bool):
	if is_multiplayer_authority() or not $Visuals.has_node("Arm1"): return
	if not remote_tool:
		remote_tool=MeshInstance3D.new()
		$Visuals/Arm1.add_child(remote_tool)
		remote_tool.position=Vector3(0,-.591,-.128)
		remote_tool.visibility_range_end=33.
	remote_tool.mesh=Models.geometry("Pick") if rock else preload("res://scripts/salvage.gd").geometry("Breaker")
	remote_duration=maxf(.1,duration)
	remote_cut=remote_duration

func _process(delta):
	if not game.running: return
	var local=game.session.get_local_player()
	if local and name_tag:
		var meters := global_position.distance_to(local.global_position)
		if absf(meters-tag_distance)>.65: tag_distance=roundi(meters)
		var cam: Camera3D = local.camera
		var anchor := global_position+Vector3.UP*(.95 if is_downed else (1.6 if is_crouching else 2.15))
		var depth := -cam.to_local(anchor).z
		name_tag.visible=(tag_distance<=85 or is_downed) and depth>cam.near and not game.ui.hide_nametag_for_clone(self)
		if name_tag.visible:
			var pixel := cam.unproject_position(anchor)
			if absf(pixel.x-tag_pixel.x)>.75: tag_pixel.x=roundf(pixel.x)
			if absf(pixel.y-tag_pixel.y)>.75: tag_pixel.y=roundf(pixel.y)
			name_tag.global_position=cam.project_position(tag_pixel,depth)
		name_tag.modulate=Color("ff806c") if is_downed else Color("a3f4cf")
		var caption := "%s · %d m" % [hero_tag if hero_tag!="" else teammate_name(int(str(name))),tag_distance]
		if is_downed: caption+=" · %d sn" % ceili(down_left)
		if name_tag.text!=caption: name_tag.text=caption
	var travel:=global_basis.inverse()*(position-previous)
	var step:=Vector2(travel.x,travel.z).length()
	if step>1.75: step=0.
	var forward:=clampf(-travel.z/maxf(step,.0001),-1.,1.)
	var sideways:=clampf(travel.x/maxf(step,.0001),-1.,1.)
	previous = position
	pace=fposmod(pace+step*lerpf(3.65,2.85,smoothstep(2.5,6.0,step/maxf(delta,.001))),TAU)
	var strength := clampf(step/maxf(delta,0.001)*0.14,0,0.63)
	swing = lerpf(swing,strength,minf(1,delta*12))
	rig.conditions(delta)
	var lean:=swing*sin(pace)
	remote_cut=maxf(0.,remote_cut-delta) if not is_downed else 0.
	var t:=1.-remote_cut/remote_duration
	var windup:=smoothstep(0.,.21,t)*(1.-smoothstep(.21,.4,t))
	var strike:=smoothstep(.21,.4,t)*(1.-smoothstep(.49,1.,t))
	if remote_tool:
		remote_tool.visible=remote_cut>0.
		remote_tool.rotation.x=-1.12+.39*windup-.73*strike
	$Visuals.rotation.z=.038*lean-.068*sideways*swing
	$Visuals.rotation.y=.079*lean-.38*windup+.43*strike
	$Visuals.get_node("Face").rotation.x = lerpf($Visuals.get_node("Face").rotation.x,pitch*0.62,minf(1,delta*14))
	for side in [-1,1]:
		var phase:=pace+(PI if side<0 else 0.)
		var a:float=sin(phase)*swing*forward
		var arm=$Visuals.get_node("Arm%d"%side)
		arm.basis=Basis.IDENTITY
		arm.rotation.x=-a*.88+.014*sin(Time.get_ticks_msec()*.0018)
		arm.rotation.z=side*(.028+swing*.065)
		if side>0:
			arm.rotation.x+=2.22*windup+1.4*strike
			arm.rotation.z+=.41*windup-.22*strike
		else:
			arm.rotation.x+=.67*strike+.33*windup
			arm.rotation.z-=.42*strike
	rig.solve_legs(delta,travel)
	rig.arms()
	monitor_seat(step,delta)
	if is_instance_valid(ride):
		$Visuals.position.y=-.06
		$Visuals.rotation.x=-.18
		for side in [-1,1]:
			var leg=$Visuals.get_node("Leg%d"%side)
			leg.rotation=Vector3(1.32,0,side*.38)
			leg.get_node("Knee").rotation=Vector3(-1.39,0,0)
			$Visuals.get_node("Arm%d"%side).rotation.x=1.03
		for child in ride.get_children():
			if child.is_in_group("quad_tire"): child.rotate_y(motor*delta/.31)
	if not is_multiplayer_authority():
		$CollisionShape3D.position.y = 0.4 if is_downed else $CollisionShape3D.shape.height/2

var rod:Node3D
var float_point:=Vector3.ZERO
var biting:=false
var float_mesh:Node3D
var pole:MeshInstance3D
var thread_mesh:MeshInstance3D

func draw_line_rig():
	if not rod:
		var s:=preload("res://scripts/shapes.gd")
		rod=Node3D.new()
		add_child(rod)
		pole=s.cone(rod,Vector3.ZERO,.023,.005,1.,Color("986036"))
		thread_mesh=s.cone(rod,Vector3.ZERO,.003,.003,1.,Color("eee2be"))
		float_mesh=Node3D.new()
		rod.add_child(float_mesh)
		s.rock(float_mesh,Vector3.ZERO,Vector3(.122,.18,.122),Color("f4eac4"))
		s.cone(float_mesh,Vector3.UP*.078,.058,.038,.088,Color("ff4b20"),true)
		s.cone(float_mesh,Vector3.UP*.169,.014,.014,.12,Color("ffbd39"),true)
	rod.visible=float_point!=Vector3.ZERO
	if is_multiplayer_authority(): hands.get_node("ToolHolder").visible=equipped and not rod.visible and hands.release_time<=0.
	if not rod.visible: return
	var start:=Vector3(.31,.88 if is_crouching else 1.17,-.32)
	if is_multiplayer_authority(): start=to_local(hands.get_node("ToolHolder").global_position)
	var t:=Time.get_ticks_msec()*.001
	var bob:=sin(t*3.)*.013
	if biting: bob=-.103+.042*sin(t*21.)
	var point:=to_local(float_point)+Vector3.UP*bob
	float_mesh.position=point
	var tip:=start+Vector3(-.12,.42+bob,-1.76)
	for segment in [pole,thread_mesh]:
		var a:=start if segment==pole else tip
		var b:=tip if segment==pole else point+Vector3.UP*.18
		segment.position=(a+b)*.5
		segment.basis=Basis(Quaternion(Vector3.UP,a.direction_to(b))).scaled_local(Vector3(1.,maxf(.01,a.distance_to(b)),1.))

var seat_check:=0.
var stool:Node3D
var seated:=false

func monitor_seat(step:float,delta:float):
	seat_check-=delta
	if not is_crouching or is_downed or step>.15*delta:
		seated=false
		seat_check=.22
	elif seat_check<=0.:
		seat_check=.3
		seated=false
		for device in game.structures.get_children():
			if device.structure_type=="monitor" and device.state.hp>0 and global_position.distance_squared_to(device.global_position)<6.76:
				seated=true
				break
	if stool: stool.visible=seated
	if not seated: return
	if not stool:
		stool=Node3D.new()
		add_child(stool)
		var shapes=preload("res://scripts/shapes.gd")
		shapes.box(stool,Vector3(0,.405,.09),Vector3(.48,.06,.38),Color("65563d"))
		for side in [-1,1]:
			for tilt in [-1,1]:
				shapes.box(stool,Vector3(side*.19,.19,.09),Vector3(.032,.48,.032),Color("434a48")).rotation.x=tilt*.68
	$Visuals.position.y=-.37
	for side in [-1,1]:
		var leg=$Visuals.get_node("Leg%d"%side)
		leg.rotation=Vector3(PI*.5,0,0)
		leg.get_node("Knee").rotation=Vector3(-PI*.5,0,0)
