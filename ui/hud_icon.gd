extends Control

var kind: String
var ink: Color

func _init(key:String,color:Color):
	kind=key
	ink=color
	mouse_filter=MOUSE_FILTER_IGNORE

func polygon(points:Array,c:Color):
	var pts:=PackedVector2Array()
	for i in range(0,points.size(),2):
		pts.append(Vector2(points[i],points[i+1]))
	draw_colored_polygon(pts,c)

func disk(x:float,y:float,r:float,c:Color):
	draw_circle(Vector2(x,y),r,c,true,-1,true)

func _draw():
	draw_set_transform(Vector2.ZERO,0,size/24)
	match kind:
		"dot":
			disk(12,12,11,Color("54e89424"))
			disk(12,12,6.5,ink)
		"hp":
			disk(7.2,8.7,5.6,ink)
			disk(16.8,8.7,5.6,ink)
			polygon([2.4,11.5,12,8,21.6,11.5,12,21],ink)
		"food":
			draw_line(Vector2(4,20),Vector2(12,12),ink,3.2,true)
			disk(4,18,2.3,ink)
			disk(6,20,2.3,ink)
			disk(15,9,7.1,ink)
			disk(11,13,5.2,ink)
		"water":
			polygon([4.4,13,12,1,19.6,13],ink)
			disk(12,15,7.8,ink)
			draw_arc(Vector2(12,15),5,1.76,3.0,9,Color("b6eaff"),1.6,true)
		"stamina":
			polygon([15,0,3,14,10,14,8,24,21,9,13,9],ink)
		"heat":
			polygon([4,18,4,13,8,6,9,11,12,7,12,0,18,7,21,15,20,19,16,23,9,23],ink)
			polygon([9,22,9,18,13,12,16,19,15,23,11,23],Color("ffdb89"))
		"cross":
			for w in [4,2]:
				for dir in [Vector2.RIGHT,Vector2.DOWN]:
					draw_line(Vector2(12,12)-dir*8,Vector2(12,12)+dir*8,Color("191e1caa") if w==4 else Color.WHITE,w,true)
		"scale":
			for i in range(-10,11):
				var x:=12+i*1.1
				var h:=4 if i%5==0 else 2
				draw_line(Vector2(x,0),Vector2(x,h),ink,0.07)
			draw_line(Vector2(12,0),Vector2(12,4),Color("ffe3ab"),0.14)

