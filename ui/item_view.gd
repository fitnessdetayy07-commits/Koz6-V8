extends TextureRect
# Small isolated scene. Refresh only on selection or mouse drag.
const Assets=preload("res://scripts/models.gd")
var viewport3d:=SubViewport.new()
var item:=MeshInstance3D.new()
var pivot:=Node3D.new()
var current:=""
var dragging:=false

func _ready():
	mouse_filter=Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape=Control.CURSOR_DRAG
	tooltip_text="Modeli döndürmek için sürükle"
	expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	viewport3d.size=Vector2i(384,384)
	viewport3d.own_world_3d=true
	viewport3d.transparent_bg=true
	viewport3d.render_target_update_mode=SubViewport.UPDATE_DISABLED
	viewport3d.msaa_3d=Viewport.MSAA_2X
	add_child(viewport3d)
	texture=viewport3d.get_texture()
	var camera:=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=2.1
	camera.position.z=3
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("e4efff")
	env.ambient_light_energy=.8
	env.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED
	camera.environment=env
	viewport3d.add_child(camera)
	viewport3d.add_child(pivot)
	pivot.add_child(item)
	for i in 3:
		var lamp:=DirectionalLight3D.new()
		lamp.rotation_degrees=[Vector3(-38,-32,0),Vector3(-17,133,0),Vector3(22,37,0)][i]
		lamp.light_color=[Color("ffe4bd"),Color("b8deff"),Color("dddfff")][i]
		lamp.light_energy=[2.05,2.6,.63][i]
		viewport3d.add_child(lamp)

func show_item(key:String):
	visible=key!=""
	if not visible:
		current=""
		return
	if current==key: return
	current=key
	item.mesh=Assets.geometry(key.capitalize())
	var bounds:=item.mesh.get_aabb()
	var factor:=1.89/bounds.size.length()
	item.scale=Vector3.ONE*factor
	item.position=-bounds.get_center()*factor
	pivot.rotation=Vector3(.29,2.59,.07)
	if key in ["axe","pick","sword","bow","torch","arrow"]:
		pivot.rotation=Vector3(.08,1.17,-.56)
	if key in ["plank","iron","steel","rope"]: pivot.rotation=Vector3(.57,.92,.09)
	viewport3d.render_target_update_mode=SubViewport.UPDATE_ONCE

func _gui_input(event):
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		dragging=event.pressed
	if event is InputEventMouseMotion and dragging and event.button_mask&MOUSE_BUTTON_MASK_LEFT:
		pivot.rotate_y(event.relative.x*.014)
		pivot.rotate_object_local(Vector3.RIGHT,event.relative.y*.012)
		viewport3d.render_target_update_mode=SubViewport.UPDATE_ONCE
