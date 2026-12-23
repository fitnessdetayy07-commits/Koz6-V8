extends RefCounted

static func mark(body: StaticBody3D, angle: float):
	body.set_meta("sweet_spot_dir", Vector3.RIGHT.rotated(Vector3.UP, angle))

const SWEET_MULTIPLIER := 1.5

static func sweet(body: Node3D, hit_pos: Vector3) -> bool:
	if not hit_pos.is_finite() or not body.has_meta("sweet_spot_dir"):
		return false
	var radial := hit_pos - body.global_position
	radial.y = 0
	return radial.normalized().dot(body.get_meta("sweet_spot_dir")) >= cos(deg_to_rad(22.5))

const HIT_STOP := .03

# Yalnızca vuran oyuncunun el animasyonunu tut. Bekleme süresi işlemeye devam eder.
static func hit_stop(hands):
	if not hands.is_multiplayer_authority() or hands.swing<=HIT_STOP: return
	hands.stop_start=maxf(hands.CONTACT*hands.swing_duration,hands.swing_duration-hands.swing)
	hands.stop_length=minf(hands.swing-.001,HIT_STOP+(.042 if hands.active_tool=="axe" else 0.))

static func surface_normal(body: Node3D, hit_pos: Vector3) -> Vector3:
	var outward := hit_pos-body.global_position
	if body.get_meta("kind")=="pine": outward.y=0.0
	else: outward.y-=.55 if body.get_meta("kind")=="rock" else .33
	outward=outward.normalized()
	if outward.is_zero_approx(): outward=Vector3.UP
	if body is CollisionObject3D:
		var ray:=PhysicsRayQueryParameters3D.create(hit_pos+outward*.22,hit_pos-outward*.22,body.collision_layer)
		var hit:=body.get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.get("collider")==body and not hit.normal.is_zero_approx(): return hit.normal
	return outward

static func impact(body: Node3D, hit_pos: Vector3,delay:=0.):
	if body.get_meta("kind")=="pine":
		var away:=body.global_position-hit_pos
		away.y=0.0
		if away.length_squared()>.0001: body.set_meta("fall_dir",away.normalized())
	var normal:=surface_normal(body,hit_pos)
	var force:=body.global_basis.inverse()*(-normal)
	var torque:=body.to_local(hit_pos).cross(force)
	if torque.length_squared()<.001: torque=Vector3.UP.cross(force)
	if torque.length_squared()<.001: torque=Vector3.RIGHT
	var axis:=torque.normalized()
	var rock: bool = body.get_meta("kind") == "rock"
	var ore:String=body.get_meta("ore_type","stone")
	if rock and body.has_meta("fracture"):
		var crack:Callable=body.get_meta("fracture")
		crack.call(body,hit_pos,normal,delay)
	for part in body.get_children():
		if part is MeshInstance3D and part.name not in [&"MossBase", &"Scree"]:
			var rest: Quaternion = part.get_meta("rest_rotation",part.quaternion)
			part.set_meta("rest_rotation",rest)
			if part.has_meta("recoil"): part.get_meta("recoil").kill()
			var shake := part.create_tween()
			part.set_meta("recoil",shake)
			var angle:=.026 if rock else .042
			shake.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			shake.tween_property(part,"quaternion",Quaternion(axis,angle)*rest,.038)
			shake.tween_property(part,"quaternion",Quaternion(axis,-angle*.28)*rest,.055)
			shake.tween_property(part,"quaternion",rest,.085)
			shake.tween_callback(part.remove_meta.bind("recoil"))
	var root:=body.get_parent()
	var cam:=body.get_viewport().get_camera_3d()
	if cam and cam.global_position.distance_squared_to(hit_pos)>40.*40.: return
	# Only the debris waits for blade contact. The server owns the actual hit.
	if delay>0.:
		var burst:=root.create_tween()
		burst.tween_interval(delay)
		burst.tween_callback(emit_debris.bind(root,hit_pos,normal,rock,ore))
	else:
		emit_debris(root,hit_pos,normal,rock,ore)

static var haze:QuadMesh
static var splinter:ArrayMesh
static func shard_mesh()->ArrayMesh:
	if splinter: return splinter
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var v:=[Vector3(-.012,0,-.005),Vector3(.012,0,-.006),Vector3(.005,.009,.007),Vector3(.017,.145,.018)]
	for i in [0,2,1,0,1,3,1,2,3,2,0,3]: st.add_vertex(v[i])
	st.generate_normals()
	var mat:=StandardMaterial3D.new()
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.albedo_color=Color("d99c61")
	mat.roughness=.94
	st.set_material(mat)
	splinter=st.commit()
	return splinter

static func bounce(chip:MeshInstance3D,t:float,origin:Vector3,v:Vector3,floor_y:float,hit:float):
	var after:=maxf(t-hit,0.)
	var shift:=minf(hit,t)+minf(.23,after)*.42
	var pos:=origin+v*shift
	if t>=hit:
		pos.y=floor_y+maxf(0.,after*(1.09-4.905*after))
	chip.global_position=pos-Vector3.UP*(4.905*minf(t,hit)*minf(t,hit) if t<hit else 0.)
	chip.rotation=Vector3(1.54+maxf(0.,hit+.21-t)*17.,v.x*3.,.03)
	if after>.38: chip.scale=Vector3.ONE*maxf(.01,1.-(after-.38)*6.)

static func splinters(root:Node,at:Vector3,normal:Vector3,game):
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash(at)^Time.get_ticks_msec()
	var side:=normal.cross(Vector3.UP).normalized()
	for i in 3:
		var chip:=MeshInstance3D.new()
		chip.name="WoodShard"
		chip.mesh=shard_mesh()
		chip.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(chip)
		var v:=normal*rng.randf_range(.43,1.25)+side*rng.randf_range(-1.38,1.38)+Vector3.UP*rng.randf_range(.36,1.86)
		var floor_y:float=game.forest.valley.height(at+v*.62)+.017
		var hit:float=(v.y+sqrt(maxf(.0,v.y*v.y+19.62*(at.y-floor_y))))/9.81
		hit=clampf(hit,.08,1.22)
		chip.global_position=at
		var tween:=chip.create_tween()
		tween.tween_method(func(t:float): bounce(chip,t,at,v,floor_y,hit),.0,hit+.56,hit+.56)
		tween.tween_callback(chip.queue_free)

static func emit_debris(root:Node,hit_pos:Vector3,normal:Vector3,rock:bool,ore:="stone"):
	if not is_instance_valid(root) or not root.is_inside_tree(): return
	var scene:=root.get_tree().current_scene
	var game:=scene.get_node_or_null("NetworkManager") if scene else null
	if game:
		game.sound.cue("snap",hit_pos,-14. if rock else -10.,1.52 if rock else .96)
		if not rock and game.forest.get_node("Sky").particle_level>0:
			splinters(root,hit_pos+normal*.035,normal,game)
	var chips := CPUParticles3D.new()
	var sparks:=rock and ore in ["stone","iron"]
	var grain:Color={"coal":Color("443e39"),"sulfur":Color("d6ba61"),"iron":Color("cc8050")}.get(ore,Color("cfc6b9"))
	var chip := BoxMesh.new()
	chip.size = Vector3(.012, .085, .012) if sparks else (Vector3(.034,.032,.042) if rock else Vector3(.02,.119,.015))
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("ffb143") if sparks else (grain if rock else Color("d39a58"))
	if sparks:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	chip.material = mat
	chips.mesh = chip if rock else shard_mesh()
	chips.amount = 23 if rock else 15
	chips.one_shot = true
	chips.explosiveness = 1.0
	chips.lifetime = .47
	chips.direction = normal
	chips.particle_flag_align_y = true
	chips.spread = 34 if rock else 48
	chips.initial_velocity_min = 1.4
	chips.initial_velocity_max = 5.1 if rock else 3.9
	chips.gravity = Vector3.DOWN * 9.8
	chips.finished.connect(chips.queue_free)
	root.add_child(chips)
	chips.global_position = hit_pos + normal*.025
	chips.restart()

	if not haze:
		var tex:=GradientTexture2D.new()
		tex.width=48
		tex.height=48
		tex.fill=GradientTexture2D.FILL_RADIAL
		tex.fill_from=Vector2(.5,.5)
		tex.fill_to=Vector2(1.,.5)
		tex.gradient=Gradient.new()
		tex.gradient.colors=PackedColorArray([Color.WHITE,Color(1,1,1,0)])
		var dust:=StandardMaterial3D.new()
		dust.albedo_texture=tex
		dust.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
		dust.billboard_keep_scale=true
		dust.vertex_color_use_as_albedo=true
		dust.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		dust.albedo_color=Color(1,1,1,.36)
		haze=QuadMesh.new()
		haze.size=Vector2(.39,.33)
		haze.material=dust
	var puff:=CPUParticles3D.new()
	puff.mesh=haze
	puff.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	puff.one_shot=true
	puff.lifetime=.87
	puff.amount=15
	puff.spread=61.
	puff.explosiveness=.86
	puff.direction=normal
	puff.initial_velocity_min=.26
	puff.initial_velocity_max=1.41
	puff.gravity=Vector3(.16,.53,-.12)
	puff.scale_amount_curve=Curve.new()
	puff.scale_amount_curve.add_point(Vector2(.0,.12))
	puff.scale_amount_curve.add_point(Vector2(.89,1.))
	puff.color_ramp=Gradient.new()
	var tint:=grain if rock else Color("c08e54")
	puff.color_ramp.colors=PackedColorArray([tint,Color(tint,0.)])
	puff.finished.connect(puff.queue_free)
	root.add_child(puff)
	puff.global_position=hit_pos+normal*.06
	puff.restart()
	if sparks:
		var spark:=OmniLight3D.new()
		spark.light_color=Color("ffac53")
		spark.light_energy=2.8
		spark.omni_range=1.73
		root.add_child(spark)
		spark.global_position=hit_pos+normal*.19
		var flash:=spark.create_tween()
		flash.tween_property(spark,"light_energy",0.,.108)
		flash.tween_callback(spark.queue_free)
