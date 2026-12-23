extends RefCounted
# Worker owns plain arrays only. Positions are in world metres.
var maps:=PackedFloat32Array()
var samples:=[]
var brush:=PackedVector3Array()
var placement:=PackedVector2Array()
var task:=-1
const N:=26
func bake(v,c:Vector2i):
	var rng:=RandomNumberGenerator.new()
	rng.seed=v.seed_id ^ (c.x*78233+c.y*413897)
	var base:=Vector3(c.x*50,0,c.y*50)
	maps.resize(N*N)
	for j in N:
		for i in N:
			maps[i+N*j]=v.height(base+Vector3(i*2,0,j*2))
	for i in 64:
		var p:=base+Vector3(3+6.25*(i%8)+rng.randf_range(-1.86,1.86),0,3+6.25*floorf(i/8.)+rng.randf_range(-1.86,1.86))
		if v.meadow(p) or v.reserve(p,2.6) or rng.randf()<.18+.16*sin(p.z*.074)*cos(p.x*.105): continue
		var kind:=rng.randi_range(0,16)
		samples.append([i,v.seat(p),kind,rng.randf_range(.72,1.54),rng.randf()*TAU,rng.randf_range(-.085,.085)])
	for i in 220:
		var p:=base+Vector3(rng.randf()*50,0,rng.randf()*50)
		if not v.meadow(p) and not v.reserve(p,1.45):
			brush.append(v.seat(p))
			placement.append(Vector2(rng.randf()*TAU,rng.randf_range(.55,1.31)))
