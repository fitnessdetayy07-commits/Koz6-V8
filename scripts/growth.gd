extends RefCounted

const NAMES:=["Kaan","Emre","Deniz","Ece"]
const TRAITS:=["Asker · Yay %10 hızlı toparlanır","Teknisyen · Üretim süresi −%10","Sağlıkçı · Tedavi +%10","Dağcı · Koşu tüketimi −%10"]
const MAX_LEVEL:=50

static func threshold(rank:int)->int:
	return (rank-1)*(80+5*(rank-2))

static func sync(d:Dictionary):
	var points:=clampi(int(d.get("career_xp",0)),0,threshold(MAX_LEVEL))
	var rank:=1
	while rank<MAX_LEVEL and points>=threshold(rank+1): rank+=1
	d.career_xp=points
	d.rank=rank
	d.max_hp=100+roundi((rank-1)*2.5) if rank<=5 else 100+roundi(rank*2.5)
	if tier(d,0)>=3: d.max_hp+=15
	d.max_stamina=100 if rank==1 else 100+2*rank
	d.bonus_kg=(0 if rank==1 else mini(50,rank))+int(20*skill(d,"power"))+(10 if tier(d,0)>=1 else 0)

static func assign(d:Dictionary,team:Dictionary):
	var role:=int(d.get("hero",-1))
	var taken:=[]
	for other in team.values():
		if not is_same(other,d): taken.append(other.get("hero",-1))
	if role not in range(4) or role in taken:
		for i in 4:
			if i not in taken:
				role=i
				break
	d.hero=role
	sync(d)

static func award(d:Dictionary,points:int):
	if points<=0 or d.get("rank",1)>=MAX_LEVEL: return
	var old_hp:int=d.get("max_hp",100)
	var old_energy:int=d.get("max_stamina",100)
	d.career_xp=d.get("career_xp",0)+points
	sync(d)
	if d.down<=0 and d.hp>0 and d.max_hp>old_hp:
		d.hp=minf(d.max_hp,d.hp+d.max_hp-old_hp)
		d.stamina=minf(d.max_stamina,d.stamina+d.max_stamina-old_energy)

static func built(d:Dictionary,at:Vector3):
	var seen:Array=d.get("work_sites",[])
	var slot:=str(Vector3i((at*2.).round()))
	if slot in seen: return
	seen.append(slot)
	if seen.size()>256: seen.pop_front()
	d.work_sites=seen
	award(d,18)
	train(d,"build",2)

static func heal(d:Dictionary,amount:float)->float:
	return amount*(1.1 if d.get("hero",-1)==2 else 1.)*(1.+.30*skill(d,"med")+(.2 if tier(d,3)>=1 else 0.))

const SKILLS:={
	"wood":["Odunculuk","Kesim süresi −%25"],
	"ore":["Madencilik","Kazma enerjisi −%30"],
	"build":["İnşaat","Tamir +30 can"],
	"craft":["Zanaat","Üretim hızı +%25"],
	"combat":["Savaş","Vuruş aralığı −%20"],
	"med":["Tıp","Tedavi +%30"],
	"wild":["Doğada yaşam","Açlık ve susuzluk −%20"],
	"power":["Kuvvet","Taşıma +20 kg"],
	"health":["Direnç","Doğal iyileşme +%50"],
	"run":["Atletizm","Koşu tüketimi −%25"]
}
const PATHS:=["Beden","Ustalık","Gözcü","Destek"]
const TREE:=[
	[["Taşıyıcı","+10 kg"],["Maratoncu","Koşu tüketimi −%15"],["Demir beden","+15 azami can"]],
	[["Oduncu","Kesim süresi −%15"],["Teknisyen","Üretim hızı +%20"],["Usta inşaatçı","Tamir +20 can"]],
	[["Sessiz adım","Yürüme sesi −%35"],["Okçu","Atış aralığı −%15"],["Siper","Isırık hasarı −3"]],
	[["İlk yardım","Tedavi +%20"],["Son nefes","Baygınlık +10 sn"],["Can yoldaşı","Kaldırılan kişiye +20 can"]]
]

static func skill(d:Dictionary,key:String)->float:
	return clampf(float(d.get("skills",{}).get(key,0))*.01,0.,1.)

static func train(d:Dictionary,key:String,amount:int=1):
	if not SKILLS.has(key) or amount<=0: return
	if not d.has("skills"): d.skills={}
	d.skills[key]=mini(100,d.skills.get(key,0)+amount)
	if key=="power": sync(d)

static func tier(d:Dictionary,path:int)->int:
	return clampi(int(d.get("perks",{}).get(str(path),0)),0,3)

static func available(d:Dictionary)->int:
	var points:=int(d.get("rank",1)/5.)
	for i in 4: points-=tier(d,i)
	return maxi(0,points)

static func learn(d:Dictionary,path:int,step:int)->bool:
	if path<0 or path>3 or step<1 or step>3 or available(d)<1 or step!=tier(d,path)+1: return false
	if not d.has("perks"): d.perks={}
	d.perks[str(path)]=step
	sync(d)
	return true

static func hike(p,d:Dictionary):
	var last:Vector3=p.get_meta("walk_start",p.position)
	p.set_meta("walk_start",p.position)
	if is_instance_valid(p.ride) or d.down>0 or d.get("explore",false): return
	var length:=Vector2(last.x-p.position.x,last.z-p.position.z).length()
	if length>2. or length<.001: return
	var meters:float=d.get("on_foot",0.)+length
	if meters>=75.:
		train(d,"run")
		meters-=75.
	d.on_foot=meters
