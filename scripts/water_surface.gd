extends MeshInstance3D
# Local effects live on each streamed body. No gameplay or save state.
var sky
var radii:Vector2
var inside:={}
var waves:=PackedVector4Array()
var cursor:=0

func configure(climate,size:Vector2,current:Vector2,torrent:bool):
	sky=climate
	radii=size
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://shaders/runoff.gdshader")
	mat.set_shader_parameter("grain",preload("res://art/outcrop_Loam_grain.png"))
	mat.set_shader_parameter("flow",current.normalized())
	mat.set_shader_parameter("spray",1. if torrent else 0.)
	mat.set_shader_parameter("radii",radii)
	waves.resize(4)
	mat.set_shader_parameter("rings",waves)
	material_override=mat
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func advance(dt:float,actors:Array):
	var now:={}
	for actor in actors:
		var offset:Vector3=actor.global_position-global_position
		var at:=Vector2(offset.x,offset.z)
		if absf(offset.y)>.61 or (at/radii).length_squared()>1.: continue
		var id:int=actor.get_instance_id()
		var previous:Vector2=inside.get(id,at)
		if not inside.has(id) or previous.distance_squared_to(at)>.93:
			waves[cursor]=Vector4(at.x,at.y,0.,1.)
			cursor=(cursor+1)%4
			previous=at
		now[id]=previous
	inside=now
	for i in 4:
		if waves[i].w<=0.: continue
		waves[i].z+=dt
		waves[i].w=1.-smoothstep(.06,1.65,waves[i].z)
	material_override.set_shader_parameter("rings",waves)
	material_override.set_shader_parameter("rain",sky.storm_level)

func _process(dt):
	advance(dt,sky.contacts)
