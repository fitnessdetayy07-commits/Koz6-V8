extends RefCounted
const S=preload("res://scripts/shapes.gd")
const Art=preload("res://scripts/models.gd")

# Aynı kısa sahneler hem sunucu olaylarında hem de kamp sahnesinde kullanılır.
static func show_event(g,root:Node3D,kind:String,who:int):
	root.set_meta("persistent",false)
	root.set_meta("hide_nametag_for_clone",true)
	var t:=root.create_tween()
	var ink:=Color("231b1d")
	match kind:
		"builder":
			var worker:=Node3D.new()
			root.add_child(worker)
			Art.camper(worker,who)
			var arm:=worker.get_node("Arm1") as Node3D
			S.box(arm,Vector3(0,-.78,0),Vector3(.044,.66,.044),Color("845c35"))
			S.box(arm,Vector3(0,-1.09,0),Vector3(.32,.15,.15),Color("5c646f"))
			for i in 3:
				t.tween_property(arm,"rotation:x",2.62,.43)
				t.tween_property(arm,"rotation:x",1.22,.15)
				t.tween_callback(g.event_sound.bind(root,"axe",Vector3.UP,1.04-.07*i))
			t.tween_property(worker.get_node("Face"),"rotation:y",2.43,.37)
			t.tween_interval(.65)
			t.tween_property(worker,"scale",Vector3(.025,1.,.025),.25)
		"shadow":
			var shade:=Node3D.new()
			root.add_child(shade)
			for side in [-1,1]:
				S.rock(shade,Vector3(side*.1,.026,-.48),Vector3(.16,.024,1.12),ink)
				S.rock(shade,Vector3(side*.35,.026,-1.44),Vector3(.13,.019,.85),ink).rotation.y=side*.4
			S.rock(shade,Vector3(0,.028,-1.32),Vector3(.54,.026,1.05),ink)
			S.rock(shade,Vector3(0,.03,-2.01),Vector3(.34,.023,.4),ink)
			shade.rotation.y=PI
			shade.scale.z=.02
			t.tween_property(shade,"scale:z",1.25,1.25)
			t.tween_property(shade,"rotation:y",PI+.65,1.8)
			t.tween_property(shade,"scale:z",.01,.2)
		"mine":
			var rock:=S.rock(root,Vector3(0,.31,-.65),Vector3(1.22,.9,1.1),Color("4c4544"))
			var miner:=Node3D.new()
			root.add_child(miner)
			Art.camper(miner,who)
			var arm:=miner.get_node("Arm1") as Node3D
			S.box(arm,Vector3(0,-.89,0),Vector3(.048,.96,.048),Color("926141"))
			S.box(arm,Vector3(0,-1.34,0),Vector3(.58,.08,.09),Color("adb4b7"))
			for i in 4:
				t.tween_property(arm,"rotation:x",2.72,.58)
				if i==3: t.tween_interval(1.45)
				t.tween_property(arm,"rotation:x",.94,.22)
				t.tween_callback(g.event_sound.bind(root,"axe",rock.position,.78+i*.04))
			t.tween_property(miner.get_node("Face"),"rotation:y",PI,.61)
			t.tween_interval(.8)
		"grave":
			S.rock(root,Vector3(0,.03,.45),Vector3(.96,.36,1.8),Color("463731"))
			S.box(root,Vector3.UP*.55,Vector3(.85,1.1,.2),Color("525557"))
			var nameplate:=Label3D.new()
			nameplate.text=g.Tools.teammate_name(who).to_upper()+"\n✝"
			nameplate.position=Vector3(0,.68,.12)
			nameplate.font_size=42
			nameplate.pixel_size=.002
			root.add_child(nameplate)
			t.tween_interval(5.)
			t.tween_property(root,"position:y",root.position.y-1.4,1.2)
		"blackout":
			var light:=OmniLight3D.new()
			root.add_child(light)
			light.position=Vector3.UP*1.3
			light.light_color=Color("ff4319")
			light.omni_range=5.
			for i in 3:
				t.tween_callback(g.event_sound.bind(root,"axe",Vector3.UP,.57+i*.12))
				t.tween_property(light,"light_energy",3.,.08)
				t.tween_property(light,"light_energy",0.,.42)
			t.tween_interval(1.)
		"knock":
			for i in 3:
				t.tween_callback(g.event_sound.bind(root,"axe",Vector3.UP,1.12-.08*i))
				t.tween_interval(.27 if i==0 else .84)
			t.tween_interval(1.4)
		"seat","sleeper","twins","reverse","veil":
			var count:=2 if kind=="twins" else 1
			for i in count:
				var body:=Node3D.new()
				root.add_child(body)
				Art.camper(body,who)
				body.rotation.y=PI
				if count==2: body.position.x=-1.+2.*i
				if kind=="veil":
					for mesh in body.find_children("*","MeshInstance3D",true,false):
						var mist:=StandardMaterial3D.new()
						mist.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
						mist.albedo_color=Color("61737ecc")
						mesh.set_surface_override_material(0,mist)
						mesh.create_tween().tween_property(mist,"albedo_color:a",0.,1.7).set_delay(.56)
				if kind=="seat":
					S.box(root,Vector3.UP*.44,Vector3(.73,.13,.65),Color("805734"))
					for x in [-.28,.28]:
						for z in [-.24,.24]:
							S.box(root,Vector3(x,.21,z),Vector3(.07,.42,.07),ink)
					body.position.y=-.37
					for side in [-1,1]:
						var thigh:=body.get_node("Leg%d"%side) as Node3D
						thigh.rotation.x=PI*.5
						thigh.get_node("Knee").rotation.x=-PI*.5
				if kind=="sleeper":
					body.position.y=.22
					body.rotation.z=PI*.5
				var head:=body.get_node("Face") as Node3D
				body.create_tween().tween_property(head,"rotation:y",2.35 if i==0 else -2.35,.84).set_delay(1.3+i*.55)
			if kind in ["reverse","veil"]:
				for i in 7:
					t.tween_callback(g.event_sound.bind(root,"tent_steps",Vector3.ZERO,.75+i*.02))
					t.tween_property(root,"position",root.position+root.basis.z*(-.55*(i+1)),.34)
					for side in [-1,1]:
						t.parallel().tween_property(root.get_child(0).get_node("Leg%d"%side),"rotation:x",side*(.48 if i%2 else -.48),.34)
			else: t.tween_interval(4.4)
			t.tween_property(root,"scale:x",.01,.28)
			t.parallel().tween_property(root,"scale:z",.01,.28)
		_:
			t.tween_interval(.1)
	t.tween_callback(root.queue_free)
