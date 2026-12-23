extends RefCounted

const NEAR_TREE = preload("res://art/pine.glb")
const FAR_TREE = preload("res://art/pine_far.glb")
static var trunk: Mesh
static var base: Mesh
static var distant: Mesh

static func add_to(body: StaticBody3D, yaw: float, factor: float, quality:=2):
	preload("res://scripts/harvest.gd").mark(body, yaw)
	if trunk == null:
		var detail = NEAR_TREE.instantiate()
		var proxy = FAR_TREE.instantiate()
		trunk = detail.get_node("Canopy").mesh
		base = detail.get_node("ForestFloor").mesh
		distant = proxy.get_node("Canopy").mesh
		for i in distant.get_surface_count():
			distant.surface_set_material(i, trunk.surface_get_material(i))
		detail.free()
		proxy.free()
	for part in [["ScotsPine",trunk],["DistantPine",distant],["MossBase",base]]:
		var mesh := MeshInstance3D.new()
		mesh.name = part[0]
		mesh.mesh = part[1]
		mesh.rotation.y = yaw
		mesh.scale = Vector3.ONE * factor
		if mesh.mesh == distant:
			mesh.custom_aabb = trunk.get_aabb()
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(mesh)
	configure_lod(body,quality)
	for segment in [[Vector3(0,.90,-.02),1.80,.31],[Vector3(-.155,2.46,.047),1.34,.274],[Vector3(.041,3.74,-.07),1.29,.233]]:
		var collider := CollisionShape3D.new()
		var cylinder := CylinderShape3D.new()
		cylinder.height = segment[1] * factor
		cylinder.radius = segment[2] * factor
		collider.shape = cylinder
		collider.position = segment[0].rotated(Vector3.UP,yaw) * factor
		body.add_child(collider)

static func fall(body: StaticBody3D) -> void:
	var terrain := body.get_parent_node_3d()
	var world_dir: Vector3 = body.get_meta("fall_dir",Vector3.FORWARD)
	var direction := (terrain.global_basis.inverse()*world_dir).slide(Vector3.UP).normalized()
	if direction.is_zero_approx(): direction=Vector3.FORWARD
	var axis := Vector3.UP.cross(direction).normalized()
	var rest := body.quaternion
	var reach := 5.0
	if body.has_node("ScotsPine"):
		var mesh: MeshInstance3D = body.get_node("ScotsPine")
		reach = mesh.get_aabb().end.y*mesh.scale.y*.72
		var mound := body.get_node("MossBase")
		mound.reparent(terrain)
		var sink := mound.create_tween()
		sink.tween_property(mound,"position:y",mound.position.y-1.0,.4).set_delay(.94)
		sink.tween_callback(mound.queue_free)
	elif body.has_node("Trunk"):
		reach *= body.get_node("Trunk").scale.y
	# Gövde ve iki LOD aynı kök çevresinde döner.
	var forest:Node=terrain
	while forest and not ("valley" in forest): forest=forest.get_parent()
	var landing:=1.49
	if forest:
		for fraction:float in [.42,.72,1.]:
			var distance:=reach*fraction
			var pt:=terrain.to_global(body.position+direction*distance)
			var rise:float=forest.valley.height(pt)-body.global_position.y
			var contact:=PI*.5-atan2(rise+.32,distance)
			landing=clampf(contact,1.08,1.86) if fraction==.42 else minf(landing,clampf(contact,1.08,1.86))
	var tween := body.create_tween()
	var impact:=body.position+direction*reach*sin(landing)
	var scene:=body.get_tree().current_scene
	var game:=scene.get_node_or_null("NetworkManager") if scene else null
	if game: game.sound.cue("snap",body.global_position+Vector3.UP,-6.,.71)
	tween.tween_property(body,"quaternion",Quaternion(axis,.092)*rest,.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_property(body,"quaternion",Quaternion(axis,landing)*rest,.72).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(ground_burst.bind(terrain,impact,direction))
	tween.tween_property(body,"quaternion",Quaternion(axis,landing-.086)*rest,.095).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(body,"quaternion",Quaternion(axis,landing+.019)*rest,.125).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(body,"position:y",body.position.y-2.4,.36)
	tween.tween_callback(body.queue_free)

static func ground_burst(terrain: Node3D, point: Vector3, direction: Vector3) -> void:
	var forest=terrain.get_parent()
	while forest and not ("valley" in forest): forest=forest.get_parent()
	if forest: point=terrain.to_local(forest.valley.seat(terrain.to_global(point)))
	var scene:=terrain.get_tree().current_scene
	var game:=scene.get_node_or_null("NetworkManager") if scene else null
	if game:
		var listener=game.session.get_local_player()
		var distance:=terrain.to_global(point).distance_to(listener.global_position) if listener else 12.
		game.sound.cue("trunk",terrain.to_global(point),-4.,clampf(1.12-distance*.017,.73,1.06))
	for dust in [true,false]:
		var fx := CPUParticles3D.new()
		fx.one_shot=true
		fx.explosiveness=.94
		fx.amount=14 if dust else 26
		fx.lifetime=.56 if dust else .68
		fx.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX
		fx.emission_box_extents=Vector3(.85,.04,.85)
		fx.direction=Vector3.UP+direction*.34
		fx.spread=60
		fx.initial_velocity_min=.65 if dust else 1.5
		fx.initial_velocity_max=1.4 if dust else 3.2
		fx.gravity=Vector3.DOWN*(1.2 if dust else 9.8)
		var mat:=StandardMaterial3D.new()
		if dust:
			var puff:=SphereMesh.new()
			puff.radial_segments=6
			puff.rings=3
			puff.radius=.22
			puff.height=.28
			mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.vertex_color_use_as_albedo=true
			mat.albedo_color=Color(.53,.39,.24,.32)
			fx.color_ramp=Gradient.new()
			fx.color_ramp.colors=PackedColorArray([Color.WHITE,Color(1,1,1,0)])
			fx.mesh=puff
		else:
			var needle:=BoxMesh.new()
			needle.size=Vector3(.014,.11,.012)
			mat.albedo_color=Color("668047")
			fx.particle_flag_align_y=true
			fx.mesh=needle
		fx.mesh.material=mat
		fx.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fx.position=point+Vector3.UP*.12
		fx.finished.connect(fx.queue_free)
		terrain.add_child(fx)
		fx.restart()

static func configure_lod(body: StaticBody3D, quality: int):
	var distance: float = [13.0,18.0,23.0][quality]
	var detail: MeshInstance3D = body.get_node("ScotsPine")
	var proxy_mesh: MeshInstance3D = body.get_node("DistantPine")
	var ground: MeshInstance3D = body.get_node("MossBase")
	detail.visibility_range_end = distance
	proxy_mesh.visibility_range_begin = distance
	proxy_mesh.visibility_range_end = 136.0
	ground.visibility_range_end = distance
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
