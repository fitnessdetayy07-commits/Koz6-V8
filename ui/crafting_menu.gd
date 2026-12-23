extends Control
## KÖZ • Zanaat. Bu sahne tek başına veya oyunun CanvasLayer düğümünde çalışır.
signal closed
signal order_requested(item: String, number: int)
signal crafted(item: String, number: int)

const GOLD := Color("efb559")
const INK := Color("20160f")
const IVORY := Color("f1dfbd")
const MUTED := Color("b69f82")
const EDGE := Color("805d36")
const GREEN := Color("a7d38b")
const BAD := Color("ff8872")
const RARITY := {"Nadir":Color("75bffe"),"Sıradışı":GREEN,"Destansı":GOLD}
const CAP := 3500 # 0,1 kg biriminde
const CATEGORIES := ["Tümü","Aletler","Silahlar","Zırhlar","İnşaat","Hayatta Kalma","Simya"]
const ICONS={"cloth":"bandage","plate":"steel","cord":"rope","sabre":"sword","longbow":"bow","mail":"vest","bracer":"wrap"}
const NAMES := {
	"cloth":"Dokuma Kumaş","plate":"Zırh Levhası","cord":"Örgü Kiriş","sabre":"Dağ Palası","longbow":"Uzun Yay","mail":"Plakalı Yelek","bracer":"Çelik Kolluk",
	"fish":"Alabalık","grilled":"Izgara Alabalık",
	"bone":"Kemik",
	"sulfur":"Kükürt",
	"iron":"Demir Külçe","hard":"Sert Odun","strap":"Deri Şerit","coal":"Kömür",
	"wood":"Odun","stone":"Taş","steel":"Çelik","fiber":"Lif","hide":"Deri",
	"crystal":"Gök Kristali","herb":"Şifalı Ot","bottle":"Su","berry":"Meyve","raw":"Çiğ Et",
	"cooked":"Pişmiş Et","ore":"Demir Cevheri","ruby":"Yakut","rope":"Halat",
	"axe":"Taş Balta","pick":"Demir Kazma","sword":"Çelik Kısa Kılıç","bow":"Avcı Yayı",
	"shield":"Güçlendirilmiş Kalkan","oven":"Fırın","vest":"Deri Göğüslük","potion":"İyileştirme İksiri",
	"wrap":"Deri Bileklik","plank":"Ahşap Kalas","torch":"Meşale","tonic":"Orman Özütü",
	"ash":"Kül","resin":"Reçineli Odun","flat":"Düz Taş","wet":"Yaş Odun","burnt":"Yanık Et","bandage":"Sargı","arrow":"Av Oku"
}
const MASS := {"cloth":5,"plate":26,"cord":8,"sabre":37,"longbow":25,"mail":64,"bracer":14,"fish":5,"grilled":4,"bone":8,"sulfur":10,"iron":30,"hard":25,"strap":3,"coal":10,"wood":20,"stone":20,"steel":30,"fiber":2,"hide":15,
	"crystal":8,"herb":1,"bottle":10,"berry":2,"raw":5,"cooked":4,"ore":25,"ruby":3,"rope":7,
	"axe":35,"pick":48,"sword":31,"bow":19,"shield":55,"oven":90,"vest":29,"potion":5,"wrap":6,"plank":15,"torch":9,"tonic":5,"ash":1,"resin":20,"flat":10,"wet":20,"burnt":2,"bandage":2,"arrow":1}
# Kategori, nadirlik, saniye, maliyet, kullanım, etki
const RECIPES := {
	"axe":[1,"Sıradışı",1.5,{"stone":2,"wood":1,"fiber":2},"Otomatik","Ağaca +1 darbe"],
	"pick":[1,"Nadir",2.5,{"iron":2,"hard":1,"strap":1},"Otomatik","Kayaya +1 darbe"],
	"rope":[1,"Sıradışı",1.0,{"fiber":3},"Bileşen","Yay ve fırın"],
	"strap":[1,"Sıradışı",1.0,{"hide":1},"Bileşen","Kazma ve zırh"],
	"iron":[1,"Sıradışı",2.0,{"ore":2,"coal":1},"Bileşen","Kazma ve çelik"],
	"steel":[1,"Nadir",3.0,{"iron":2,"coal":1},"Bileşen","Kılıç ve kalkan"],
	"sword":[2,"Destansı",3.5,{"steel":1,"hard":1,"strap":1},"Sol tık","2 hasar · Hızlı savunma"],
	"bow":[2,"Nadir",2.0,{"hard":2,"rope":1,"hide":1},"X + av oku","24 m • 2 hasar"],
	"arrow":[2,"Sıradışı",0.6,{"wood":1,"stone":1},"X ile at","Yay gerekir"],
	"shield":[3,"Destansı",4.0,{"steel":2,"plank":1},"Otomatik","Önden −4 · Sağ tıkla savun"],
	"vest":[3,"Nadir",3.0,{"hide":2,"strap":1},"Otomatik","−5 ısırık hasarı"],
	"wrap":[3,"Sıradışı",1.0,{"hide":1,"fiber":2},"Otomatik","−2 ısırık hasarı"],
	"plank":[4,"Sıradışı",1.0,{"wood":2},"B ile çadır","3 odun yerine"],
	"oven":[4,"Nadir",6.0,{"stone":6,"coal":2,"plank":2,"rope":1},"Otomatik","%25 hızlı üretim"],
	"torch":[5,"Sıradışı",1.5,{"wood":1,"fiber":1,"resin":1},"Otomatik","8 m gece ışığı"],
	"bandage":[5,"Sıradışı",1.2,{"fiber":2,"ash":1},"Çantada tıkla","+20 can · Kanamayı durdurur"],
	"potion":[6,"Destansı",3.0,{"herb":3,"bottle":1},"Çantada tıkla","+50 can"],
	"cloth":[1,"Sıradışı",1.4,{"fiber":4},"Bileşen","Kiriş ve zırh"],
	"plate":[1,"Nadir",2.3,{"iron":1,"coal":1},"Tezgâh II","Pala ve zırh"],
	"cord":[1,"Nadir",1.8,{"rope":1,"cloth":1},"Bileşen","Uzun yay"],
	"sabre":[2,"Destansı",4.,{"plate":2,"steel":1,"strap":1},"Sol tık","3 hasar · 14 güç"],
	"longbow":[2,"Destansı",3.7,{"hard":3,"cord":1,"strap":1},"X + av oku","36 m · 3 hasar"],
	"mail":[3,"Destansı",5.,{"plate":2,"cloth":1,"strap":1},"Otomatik","−8 ısırık hasarı"],
	"bracer":[3,"Nadir",2.4,{"plate":1,"cloth":1},"Otomatik","−3 · Karşı vuruş"],
	"tonic":[6,"Nadir",2.0,{"herb":1,"berry":1,"bottle":1},"Çantada tıkla","60 sn güç"]
}
const TIER_TWO = ["sabre","longbow","mail","bracer","plate","steel","sword","shield","oven","tonic"]
const GEAR=["sabre","longbow","mail","bracer","axe","pick","sword","bow","shield","vest","wrap","oven","torch"]
const FOODS=["grilled","berry","bottle","cooked","burnt"]
const USABLE=["bandage","potion","tonic"]
const SOURCE={"fiber":"Çam kes veya mor çiçek topla.","hard":"Çam veya kütük parçala.","wood":"Yerden topla veya ağaç kes.","ore":"Kaya kır veya sandık aç.","coal":"Kaya kır veya sandık aç.","stone":"Yerden topla veya kaya kır.","hide":"Kurt avla veya sandık aç.","herb":"Mor çiçek veya meyve topla.","bottle":"Su şişesi topla.","ash":"Sönmüş ateşte R.","resin":"Çam kes.","berry":"Ormandan topla veya hasat et."}
const EXAMPLE={"wood":8,"stone":5,"fiber":6,"ore":6,"coal":3,"hard":2,"hide":2,"bottle":1,"berry":2,"herb":1}
const FULL := Vector2(1600,900)
var stock: Dictionary = {}
var selected := "axe"
var category := 1
var overview := true
var filtering := 0
var favorites := {}
var quantity := 1
var external := false
var pending := false
var job := {}
var rows := {}
var slots := []

var buttons := []
var hero=preload("res://ui/item_view.gd").new()
var star: Art
var plate_art: Art
var toast: Label

var serif := SystemFont.new()
var bold := SystemFont.new()

var message_left := 0.0

var supply_button:Button
var instant_button:Button
var queue_text:Label
var cancel:Button
var slot_keys:=[]
var queued:={}
static func level(bag:Dictionary) -> int:
	return mini(10,1+int(bag.get("xp",0)/50.0))

static func speed(bag:Dictionary) -> float:
	return (1.0+0.05*(level(bag)-1)+(0.25 if bag.get("oven",0)>0 else 0.0)+(.25 if bag.get("field_tools",false) else 0.))*bag.get("work_speed",1.)/(.9 if bag.get("technician",false) else 1.)

static func capacity(bag:Dictionary)->int:
	return CAP+10*clampi(bag.get("bonus_kg",0),0,80)


static func mass(bag: Dictionary) -> int:
	if bag.get("unlimited",false): return 0
	var total := 0
	for k in MASS: total+=int(bag.get(k,0))*MASS[k]
	return total

static func unlocked(k: String) -> bool:
	return RECIPES.has(k)

static func available(bag:Dictionary,key:String)->int:
	return bag.get(key,0)+bag.get("depot",{}).get(key,0)

static func station(k:String,bag:Dictionary)->String:
	if k in ["iron","plate","steel","sabre","mail","bracer"] and bag.get("forge",false): return "Ocak"
	if k in ["bandage","potion","tonic","cloth"] and bag.get("clinic",false): return "Revir"
	if k in GEAR and bag.get("powered",false): return "Atölye"
	return ""

static func duration(k:String,bag:Dictionary)->float:
	return RECIPES[k][2]/speed(bag)/(1.25 if station(k,bag)!="" else 1.)

static func fits(k:String,n:int,bag:Dictionary)->bool:
	var after:=mass(bag)+n*int(MASS[k])
	for mat in RECIPES[k][3]:
		after-=mini(bag.get(mat,0),n*RECIPES[k][3][mat])*MASS[mat]
	return after<=capacity(bag)

static func maximum(k: String, bag: Dictionary) -> int:
	if not unlocked(k): return 0
	if k in GEAR and bag.get(k,0)>0: return 0
	var n := 1 if k in GEAR else 99
	if bag.get("unlimited",false): return n
	var cost: Dictionary=RECIPES[k][3]
	for mat in cost:
		n=mini(n,floori(float(available(bag,mat))/cost[mat]))
	while n>0 and not fits(k,n,bag): n-=1
	return maxi(0,n)

# Girdileri yalnızca doğrulama sonrasında düş. Çıktıyı advance tamamlar.
static func reserve(k: String,n: int,bag: Dictionary) -> Dictionary:
	if n<1 or n>maximum(k,bag): return {}
	if not fits(k,n,bag): return {}
	var r: Array=RECIPES[k]
	for mat in r[3]:
		var amount:int=r[3][mat]*n
		var pocket:=mini(bag.get(mat,0),amount)
		if pocket: bag[mat]-=pocket
		if amount>pocket and not bag.get("unlimited",false): bag.depot[mat]-=amount-pocket
	var seconds:=duration(k,bag)*n
	return {"item":k,"n":n,"time":seconds,"left":seconds,"paid":r[3].duplicate()}

# Expand missing intermediate parts against a private copy, including mixed stock.
static func consume_parts(key:String,n:int,left:Dictionary,plan:Dictionary,depth:int)->bool:
	if depth>8 or not RECIPES.has(key) or (key in TIER_TWO and not plan.bench): return false
	var r:Array=RECIPES[key]
	for part in r[3]:
		var needed:int=n*r[3][part]
		var used:=mini(needed,int(left.get(part,0)))
		if used>0:
			left[part]-=used
			plan.paid[part]=plan.paid.get(part,0)+used
		if needed>used:
			if part in GEAR or not consume_parts(part,needed-used,left,plan,depth+1): return false
	plan.seconds+=duration(key,left)*n
	if depth>0: plan.steps.append(NAMES[key]+" ×"+str(n))
	return true

static func chain(key:String,n:int,bag:Dictionary)->Dictionary:
	if n<1 or n>99 or not RECIPES.has(key) or bag.get("unlimited",false): return {}
	if key in GEAR and (n!=1 or bag.get(key,0)>0): return {}
	var plan:={"paid":{},"seconds":0.,"steps":[],"bench":bag.get("tier_two",false)}
	var left:=bag.duplicate()
	for part in bag.get("depot",{}): left[part]=available(bag,part)
	if not consume_parts(key,n,left,plan,0) or plan.steps.is_empty(): return {}
	var after:=mass(bag)+n*int(MASS[key])
	for part in plan.paid: after-=mini(bag.get(part,0),plan.paid[part])*MASS[part]
	if after>capacity(bag): return {}
	var secs:float=plan.seconds
	return {"item":key,"n":n,"time":secs,"left":secs,"paid":plan.paid,"total_cost":true,"steps":plan.steps}

static func advance(work: Dictionary,bag: Dictionary,dt: float) -> bool:
	if work.is_empty() or work.left<=0: return false
	work.left=maxf(0,work.left-dt)
	if work.left>0.00001: return false
	work.left=0.0
	bag[work.item]=bag.get(work.item,0)+work.n
	bag.xp=bag.get("xp",0)+10*work.n
	return true

static func fold(s: String) -> String:
	return s.replace("İ","i").replace("ı","i").to_lower().replace("ş","s").replace("ü","u").replace("ğ","g").replace("ç","c").replace("ö","o")

# Bütün simgeler, yüzeyler ve metal süslemeler Godot çizim komutlarından oluşur.
class Art extends Control:
	var kind := ""

	const DARK := Color("170f0a")
	const BRASS := Color("d6a05c")
	func _init(k: String=""):
		kind=k
		mouse_filter=MOUSE_FILTER_IGNORE
	func poly(points: Array,color: String,outline:=false):
		var a := PackedVector2Array()
		for i in range(0,points.size(),2): a.append(Vector2(points[i],points[i+1]))
		draw_colored_polygon(a,Color(color))
		if outline:
			a.append(a[0])
			draw_polyline(a,DARK,1.4,true)
	func line(x: float,y: float,x2: float,y2: float,c: String,w:=1.0):
		draw_line(Vector2(x,y),Vector2(x2,y2),Color(c),w,true)
	func disk(x: float,y: float,r: float,c: String):
		draw_circle(Vector2(x,y),r,Color(c),true,-1,true)
	func jewel(x: float,y: float,r: float,c: String):
		poly([x-r,y,x,y-r,x+r,y,x,y+r],c)
		poly([x-r,y,x,y-r,x,y],"fff3be66")
	func _draw():
		match kind:
			"back": backdrop(); return
			"frame": frame(); return
			"rule":
				line(0,0,size.x,0,"795734")
				jewel(size.x/2,0,4,"ad7842")
				return
			"page": page(); return

			"craft","busy","off","lit": plate(); return
			"tab","active": tab(); return
		var scale_factor:=minf(size.x,size.y)/100
		draw_set_transform((size-Vector2.ONE*100*scale_factor)/2,0,Vector2.ONE*scale_factor)
		icon(kind)
	func handle():
		poly([7,88,62,29,72,37,17,97,8,96],"824526",true)
		poly([9,87,62,30,65,33,12,92],"d89951")
		poly([17,94,68,35,70,37],"452419")
		for i in 8:
			var x:=15+i*3
			var y:=83-i*3.25
			line(x-1,y-1,x+7,y+5,"42251b",4.2)
			line(x-2,y-2,x+6,y+4,"ac6337",1.7)
		for v in [Vector2(9,89),Vector2(37,59),Vector2(54,41)]:
			line(v.x-2,v.y-2,v.x+8,v.y+6,"432310",5)
			line(v.x-2,v.y-2,v.x+8,v.y+6,"ebb75a",3)
			line(v.x-2,v.y-3,v.x+4,v.y+1,"fff2b3",1)
	func icon(k: String):
		match k:
			"mallet":
				line(20,82,69,26,"291b10",15)
				line(20,82,69,26,"d39647",10)
				line(18,78,62,29,"ffce83",3)
				poly([36,14,49,4,93,43,79,60,65,51,69,45,45,25],"c68b40",true)
				poly([36,14,49,4,93,43,83,44],"ffda89")
			"brick":
				for i in 4:
					for j in 3:
						rect(9+j*28,15+i*18,25,15,"d1ab71" if (i+j)%2==0 else "ae8551")
			"tent":
				poly([8,86,54,6,92,86],"f5d890",true)
				poly([35,86,54,45,68,86],"473623")
				line(11,86,56,6,"ffdf82",7)
				line(88,86,43,6,"ffdf82",7)
			"buckler":
				poly([7,23,48,6,94,23,85,68,51,95,14,68],"98a9b5",true)
				poly([14,29,48,14,85,29,78,64,50,86,21,64],"884526",true)
				disk(49,46,24,"3d4147")
				disk(49,44,19,"9cacaf")
				disk(44,37,8,"cad6d7")
			"arrow":
				line(12,88,78,22,"e2bb76",6)
				poly([60,19,93,7,81,40],"b1cdd9",true)
				poly([8,69,27,51,28,72,10,89],"df7049",true)
			"bone":
				line(24,76,76,24,"efdfbb",14)
				for point in [Vector2(18,70),Vector2(30,82),Vector2(70,18),Vector2(82,30)]:
					disk(point.x,point.y,10,"efdfbb")
			"bandage":
				poly([7,41,74,13,94,58,26,87],"ede4c9",true)
				rect(45,32,11,34,"bc4633")
				rect(34,43,33,11,"bc4633")
			"resin","wet":
				icon("wood")
				disk(72,65,16,"ffb740" if k=="resin" else "51a8df")
			"ash","flat","burnt":
				icon("coal" if k=="burnt" else "stone")
			"pick":
				handle()
				poly([20,5,39,6,58,11,69,17,75,14,80,19,78,26,88,40,94,57,96,80,85,59,73,45,58,33,42,19],"748897",true)
				poly([20,5,39,6,58,11,73,20,82,34,66,24,46,14],"cedce1")
				poly([22,6,44,14,64,24,77,37,90,56,96,80,85,59,73,45,58,33,42,19],"354959")
				poly([64,24,76,20,87,38,94,57,96,80,88,53,81,40],"9eacb7")
				poly([84,34,93,52,96,80,91,56],"edf7ff")
				line(24,5,45,8,"f6fcff",1.2)
				line(44,14,58,20,"a1b9c7",1.1)
				poly([51,28,66,14,82,28,69,44],"936430",true)
				poly([53,27,66,14,81,27,68,40],"f0cc7d")
				poly([56,27,66,18,77,28,68,37],"62402a")
				jewel(66.8,27.4,7,"799cb6")
				jewel(66.8,27.4,4,"94d9ff")
				line(46,11,50,16,"5c6f7c",0.9)
				line(86,44,90,45,"5d7283")
			"axe","hammer":
				handle()
				poly([28,18,46,9,83,41,67,56,38,48,19,32],"79868a",true)
				poly([28,18,46,9,83,41,67,38],"c0cbca")
				poly([19,32,38,48,67,56,53,67,28,53,12,37],"dce8e9",true)
				poly([44,24,53,16,74,34,66,43],"bf8645",true)
			"sword":
				handle()
				poly([28,59,73,10,94,5,89,27,41,72],"94abb6",true)
				poly([28,59,73,10,94,5,38,65],"ecf7fc")
				poly([38,65,94,5,86,22,41,69],"506879")
				line(18,51,52,82,"543321",11)
				line(18,49,52,80,"eabd5f",7)
				jewel(35,65,9,"923f33")
			"bow":
				line(12,10,87,88,"ddcb9b",2)
				var a:=PackedVector2Array([Vector2(12,10),Vector2(31,12),Vector2(52,18),Vector2(75,42),Vector2(84,68),Vector2(87,88)])
				draw_polyline(a,Color("5d321c"),9,true)
				draw_polyline(a,Color("c6853b"),5,true)
				line(22,79,82,14,"e8cd8f",3)
				poly([84,11,69,16,80,28],"b8d0d8",true)
			"iron","steel","plank":
				var wood:=k=="plank"
				poly([6,52,13,36,62,17,87,25,94,46,42,78,8,68],"566372" if not wood else "794329",true)
				poly([13,36,62,17,87,25,39,48],"d5dce1" if not wood else "e3ac69")
				poly([13,36,39,48,42,78,6,65],"899eaa" if not wood else "b26a38")
				poly([39,48,87,25,94,46,42,78],"526475" if k=="iron" else ("906039" if wood else "8799a9"))
				line(40,49,86,26,"fff4d9",2)
				line(13,37,38,48,"efe9ce",2)
			"wood","hard","torch":
				for i in (1 if k=="torch" else 3):
					var v: Vector2=[Vector2(19,62),Vector2(43,77),Vector2(25,44)][i]
					var x:=v.x
					var y:=v.y
					poly([x-9,y-9,x+33,y-37,x+48,y-34,x+51,y-20,x+9,y+9],"90512d",true)
					line(x-7,y-9,x+35,y-35,"cf8743",5)
					line(x+10,y+4,x+48,y-23,"59331e",4)
					disk(x,y,13,"4e2818")
					disk(x,y,10,"d99650")
					disk(x,y,6,"995728")
					disk(x,y,3,"f4ca7a")
				if k=="torch": poly([48,35,52,8,62,19,70,2,81,24,68,48],"ffb337",true)
			"strap","rope","wrap":
				draw_arc(Vector2(50,41),24,0,TAU,40,Color("572d1b"),22,true)
				draw_arc(Vector2(50,41),24,0,TAU,40,Color("ac6933") if k!="rope" else Color("d2a858"),15,true)
				draw_arc(Vector2(50,41),30,0,TAU,40,Color("e1a352"),3,true)
				poly([12,71,76,38,85,55,23,90],"914626" if k!="rope" else "c79550",true)
				line(14,71,75,40,"f3b56a",3)
				for i in 4: disk(26+i*9,76-i*5,2,"3e2118")
			"sulfur","coal","ore","stone","ruby","crystal":
				var c: String={"sulfur":"e5cb37","coal":"34353c","stone":"888379","ore":"865a3b","ruby":"c03136","crystal":"2498ba"}[k]
				for a in [Vector2(54,32),Vector2(28,59),Vector2(66,63)]:
					var x: float=a.x
					var y: float=a.y
					poly([x-24,y-5,x-12,y-23,x+11,y-20,x+23,y+4,x+9,y+21,x-16,y+16],c,true)
					poly([x-24,y-5,x-12,y-23,x+11,y-20,x+2,y-5],"d5e9fc59")
					poly([x+2,y-5,x+11,y-20,x+23,y+4,x+9,y+21],"110f187c")
					poly([x-24,y-5,x+9,y+21,x-16,y+16],"0a05084f")
			"bottle","potion","tonic":
				disk(50,60,31,"172630")
				disk(50,60,28,"a2c6c7")
				disk(50,61,24,{"bottle":"2673a1","potion":"af253b","tonic":"33885c"}[k])
				poly([37,39,38,16,62,16,63,39],"90adad",true)
				poly([36,24,34,9,66,9,63,24],"c68b42",true)
				line(35,29,65,29,"f8d989",5)
				line(37,48,32,59,"dcfcff",4)
			"shield","vest","hide":
				poly([10,23,29,9,48,20,72,9,92,23,79,45,80,78,50,92,17,78,21,45],"82492d",true)
				poly([10,23,29,9,48,20,72,9,92,23,76,33,49,42,24,31],"ba7945")
				line(50,22,50,84,"522f1d",5)
				line(23,59,76,59,"d6953c",5)
				jewel(50,59,8,"f6c363")
			"herb","fiber","berry":
				for i in 5:
					var d:=Vector2.RIGHT.rotated(-PI*0.8+i*0.43)
					var o:=Vector2(42,76)
					draw_colored_polygon(PackedVector2Array([o,o+d*38+d.orthogonal()*10,o+d*73,o+d*38-d.orthogonal()*10]),Color("6b9137") if k!="fiber" else Color("c49954"))
					draw_line(o,o+d*63,Color("e2c77b"),2,true)
				if k=="berry":
					for v in [Vector2(36,56),Vector2(63,49),Vector2(55,72)]:
						disk(v.x,v.y,15,"ad2b37")
						disk(v.x-4,v.y-6,4,"ff8d82")
			"fish","grilled":
				var skin:="57a69c" if k=="fish" else "dc8745"
				poly([10,32,33,45,51,34,73,34,92,49,74,64,46,64,32,55,10,70,15,50],skin,true)
				poly([42,41,51,24,68,35],"e9b56a",true)
				poly([38,54,73,60,50,63],"eedca4")
				line(65,37,62,49,"303832",2)
				line(62,49,68,62,"303832",2)
				disk(76,45,5,"f6e5ba")
				disk(77,45,3,"1d2222")
			"raw","cooked":
				disk(48,50,35,"facb98")
				disk(48,50,30,"be4f42" if k=="raw" else "80452d")
				disk(62,50,10,"f9ead9")
				for i in 3: line(27,40+i*10,48,29+i*10,"743721",3)
			"oven":
				poly([13,82,14,44,36,25,39,8,60,8,64,25,86,43,87,82],"98715a",true)
				disk(50,60,21,"221817")
				jewel(50,63,15,"fdbb4e")
			"lock":
				draw_arc(Vector2(50,40),21,PI,TAU,22,Color("bcaa8a"),9,true)
				poly([18,38,82,38,82,87,18,87],"bcaa8a")
				disk(50,58,8,"38271b")
				line(50,58,50,73,"38271b",7)
			"star","empty_star":
				var a:=PackedVector2Array()
				for i in 10: a.append(Vector2(50,50)+Vector2.UP.rotated(TAU*i/10)*(44 if i%2==0 else 21))
				if k=="star": draw_colored_polygon(a,Color("f4b343"))
				a.append(a[0])
				draw_polyline(a,BRASS,5,true)
			"coin":
				disk(50,50,44,"945218")
				disk(50,48,41,"ffda72")
				disk(50,48,32,"c17a2b")
				jewel(50,48,24,"ffe3a1")
			"anvil":
				poly([5,23,89,23,94,35,73,44,58,45,56,62,80,76,80,84,18,84,18,76,39,62,36,51,15,39],"d3a360")
				line(5,16,91,16,"ffd688",6)
			"check":
				line(13,50,39,79,"98d487",12)
				line(35,79,88,20,"98d487",12)
			"lens":
				draw_arc(Vector2(41,41),28,0,TAU,44,Color("b69f82"),7,true)
				line(62,62,90,90,"b69f82",8)


	func rect(x,y,w,h,c):
		draw_rect(Rect2(x,y,w,h),Color(c))
	func grad(x,y,w,h,a,b):
		for i in int(h):
			draw_rect(Rect2(x,y+i,w,1.1),Color(a).lerp(Color(b),float(i)/h))
	func grain(x,y,w,h):
		var rng:=RandomNumberGenerator.new()
		rng.seed=int(x+w+h)
		for i in int(h*1.4):
			var yy:=rng.randf_range(y+4,y+h-4)
			var xx:=rng.randf_range(x,x+w*.87)
			var length:=rng.randf_range(20,x+w-xx)
			var path:=PackedVector2Array()
			for j in 9: path.append(Vector2(xx+j*length/8,yy+sin(i+j)*rng.randf_range(1,3)))
			draw_polyline(path,Color("13080029") if i%2==0 else Color("f9ba6811"),rng.randf_range(.4,2.2),true)
	func bevel(x,y,w,h,light: String,shade: String):
		line(x,y,x+w,y,light,2)
		line(x,y,x,y+h,light,2)
		line(x,y+h,x+w,y+h,shade,2)
		line(x+w,y,x+w,y+h,shade,2)
	func rivet(x,y):
		disk(x,y,6,"211810")
		disk(x,y-1,4.3,"918575")
		disk(x,y,3.6,"544d43")
		disk(x-1,y-2,1.55,"d0c2a9")
	func tag(x,y,w,h,tip,c):
		poly([x,y+h/2,x+tip,y,x+w-tip,y,x+w,y+h/2,x+w-tip,y+h,x+tip,y+h],c)
	func plaque(x,y,w,h,blue:=false):
		tag(x-6,y-4,w+12,h+10,35,"1c130c")
		tag(x-3,y-2,w+6,h+5,34,"976839")
		tag(x,y,w,h,33,"ecc27b")
		tag(x+2,y+3,w-4,h-5,31,"4a2e1a")
		tag(x+6,y+7,w-12,h-14,29,"142634" if blue else "282423")
		tag(x+10,y+10,w-20,h-20,26,"203844" if blue else "322c29")
		for side in [-1,1]:
			var xx=x+w/2+side*(w/2-5)
			for i in 2:
				var a=xx+side*(i*15)
				line(a,y+h/2,a-side*(h*.42),y,"301d11",9)
				line(a,y+h/2,a-side*(h*.42),y+h,"38291e",9)
				line(a,y+h/2,a-side*(h*.42),y,"b8925a",3)
				line(a,y+h/2,a-side*(h*.42),y+h,"a17b48",3)
			jewel(xx+side*20,y+h/2,12,"b79765")
			jewel(xx+side*20,y+h/2,8,"30241a")
	func gem(x,y,r):
		jewel(x,y,r+5,"17110d")
		jewel(x,y,r+3,"b99565")
		jewel(x,y,r,"4e3721")
		jewel(x,y,r*.74,"08708e")
		jewel(x,y,r*.54,"22b6d0")
		line(x,y-r*.68,x,y+r*.62,"c6ffff8c",1.7)
	func backdrop():
		rect(0,0,1600,900,"160f0b")
		grad(35,10,1530,186,"3d2c20","53351f")
		grad(35,103,1530,92,"352318","593a25")
		grain(35,9,1530,187)
		grad(35,850,1530,50,"48321f","271912")
		grain(35,850,1530,48)
		for y in [6,32,94,194,848,893]:
			grad(12,y-2,1576,7,"847767","17120f")
			line(12,y,1588,y,"a19783")
		for x in [0,1559]:
			rect(x,0,41,900,"312e29")
			for i in [2,6,31,37]:
				line(x+i,0,x+i,900,"776f63",3)
				line(x+i+2,0,x+i+2,900,"191716",2)
			for i in 23:
				line(x+13,30+i*37,x+26,17+i*37,"5d574d",2)
				line(x+13,30+i*37,x+26,44+i*37,"5d574d",2)
			for y in [2,853]:
				grad(x,y,41,45,"908578","2c2722")
				bevel(x+3,y+3,35,38,"afa593","130e09")
				jewel(x+20,y+22,16,"534d45")
		grad(72,42,302,45,"221611","362318")
		bevel(72,42,302,45,"897255","1a0d08")
		gem(75,65,24)
		gem(116,65,14)
		gem(377,65,14)
		plaque(590,24,420,77)
		gem(800,24,13)
		gem(800,101,10)
		grad(1047,31,207,43,"190f08","392717")
		bevel(1047,31,207,43,"150f09","90724c")
		for x in [57,1543]:
			jewel(x,152,36,"766c5b")
			jewel(x,152,30,"261c15")
			jewel(x,152,22,"896339")
			jewel(x,152,19,"342419")
			jewel(x,152,7,"d89943")
	func frame():
		var w:=size.x
		var h:=size.y
		for i in [1,6,10]:
			bevel(i,i,w-i*2,h-i*2,"906a42" if i!=6 else "352419","20140d" if i!=6 else "694b30")
		if w<500:
			grad(11,12,w-22,42,"523621","38261b")
			grain(11,12,w-22,42)
			line(14,53,w-14,53,"94643d",2)
		for x in [0,w]:
			for y in [0,h]:
				var sx:=1 if x==0 else -1
				var sy:=1 if y==0 else -1
				poly([x,y,x+sx*54,y,x+sx*42,y+sy*12,x+sx*30,y+sy*15,x+sx*15,y+sy*30,x+sx*12,y+sy*42,x,y+sy*54],"534e48",true)
				line(x+sx*2,y+sy*2,x+sx*49,y+sy*2,"a29784",2)
				line(x+sx*2,y+sy*2,x+sx*2,y+sy*49,"a29784",2)
				line(x+sx*9,y+sy*41,x+sx*41,y+sy*9,"28231d",3)
				rivet(x+sx*15,y+sy*15)
	func page():
		grad(17,23,538,567,"a58761","bea17a")
		rect(28,30,517,550,"d2b48b")
		for i in 38:
			draw_rect(Rect2(19+i,24+i,534-2*i,565-2*i),Color("48260c0e"),false,2)
		var rng:=RandomNumberGenerator.new()
		rng.seed=83
		for i in 1800:
			draw_circle(Vector2(rng.randf_range(22,549),rng.randf_range(28,582)),rng.randf_range(0.4,2.5),Color("60321111"))
		bevel(31,37,510,538,"946c45","8c623d")
		plaque(103,24,366,65,true)
		grad(251,118,296,142,"503b29","36281f")
		bevel(251,118,296,142,"211710","795e43")
		bevel(255,122,288,134,"9a7652","241a12")
		for y in [155,184,213]: line(264,y,533,y,"795838")
		for x in [259,539]:
			for y in [126,252]: rivet(x,y)
		grad(43,318,486,214,"553e2a","433225")
		grad(45,475,482,55,"38281b","2c1f17")
		bevel(43,318,486,214,"1f1109","261c15")
		bevel(47,322,478,206,"a18460","705333")
		for x in [52,520]:
			for y in [327,523]: rivet(x,y)
		for side in [-1,1]:
			line(286+side*131,341,286+side*205,341,"a58052",1.6)
			jewel(286+side*131,341,6,"d5aa74")
		grad(148,484,54,33,"1a120d","342319")
		bevel(148,484,54,33,"110b08","937450")
		draw_arc(Vector2(300,500),11,0,TAU,28,BRASS,2,true)
		line(300,492,300,500,"d6a05c",2)
		line(300,500,306,504,"d6a05c",2)
		for i in range(90,1,-3): disk(161,240,i,"ffda7809")
		poly([58,282,71,267,225,267,264,273,241,293,205,305,195,318,114,318,103,301],"403633",true)
		poly([58,282,71,267,225,267,264,273,213,287,119,288],"9d9081",true)
		poly([96,276,112,260,197,260,219,273,206,287,102,286],"c1ae95",true)
		poly([103,286,205,287,195,317,114,317],"52433a",true)
		line(108,287,200,287,"d4baa3",2)
		line(160,297,160,316,"b0753b",3)
		for side in [-1,1]:
			line(160,314,160+side*21,298,"976439",3)
			line(160+side*21,298,160+side*34,298,"976439",3)
		for i in range(40,0,-1): disk(160,272,i,"ffa8250b")
		disk(160,272,7,"fff6a4")
		line(131,272,188,272,"fff6a4",2.2)
		for i in 16:
			var angle: float=PI+PI*float(i)/15.0
			line(160,272,160+cos(angle)*rng.randf_range(10,43),272+sin(angle)*rng.randf_range(8,33),"ffe99b94",1.4)
		for i in 29:
			var x=160+rng.randf_range(-80,80)
			var y=264-rng.randf_range(5,119)
			line(x,y,lerpf(x,160,.065),y+4,"fff2a6",1.6)
	func plate():
		var w:=size.x
		var h:=size.y
		var on:=kind!="off"
		if on:
			for i in range(14,0,-2): tag(-i,-i,w+i*2,h+i*2,38,"ff9c1220")
		tag(0,0,w,h,35,"160f0c")
		tag(2,2,w-4,h-4,33,"a49073")
		tag(5,5,w-10,h-10,30,"5a3315")
		tag(8,8,w-16,h-16,29,"ffcf69" if on else "977f65")
		tag(11,11,w-22,h-22,26,"c77c1f" if on else "45392f")
		if on:
			for i in 54:
				var dx:=12+absf(i-27)*0.88
				var c:=Color("ecac46").lerp(Color("8e420b"),float(i)/47)
				if kind=="lit": c=c.lightened(0.15)
				draw_line(Vector2(dx,12+i),Vector2(w-dx,12+i),c,1.2)
			line(40,12,w-40,12,"fff4bb",2)
			line(40,65,w-40,65,"ffc764",2)
		for x in [19,w-19]:
			jewel(x,h/2,13,"492610")
			jewel(x,h/2,10,"ffa72b" if on else "917652")
			jewel(x,h/2,5,"fff4a4" if on else "b49e81")
	func tab():
		var w:=size.x
		if kind=="active":
			for i in range(8,1,-1): tag(8-i,7-i,w-9+2*i,46+2*i,18,"ffb0331f")
		tag(12,7,w-12,46,16,"e3af60" if kind=="active" else "978673")
		tag(13,9,w-16,42,14,"140e0b")
		tag(14,12,w-21,36,13,"594027" if kind=="active" else "3b3129")
		line(42,12,w-22,12,"9f8465")


func skin(bg: Color,border: Color=EDGE,width:=2,radius:=4,shadow:=0) -> StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=bg
	s.border_color=border
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(0)
	s.shadow_size=shadow
	s.shadow_color=Color("09050199")
	return s

func font(l,sz: int,color: Color,centered:=true,strong:=false):
	l.add_theme_font_size_override("font_size",sz)
	l.add_theme_color_override("font_color",color)
	l.add_theme_color_override("font_outline_color",Color("1c100bce"))
	l.add_theme_constant_override("outline_size",2 if strong else 1)
	if strong: l.add_theme_font_override("font",serif if sz>=28 else bold)
	if centered: l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER

func text_at(parent: Control,s: String,x,y,w,h,sz: int,color: Color,centered:=true,strong:=false) -> Label:
	var l:=Label.new()
	parent.add_child(l)
	l.text=s
	l.position=Vector2(x,y)
	l.size=Vector2(w,h)
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	font(l,sz,color,centered,strong)
	return l

func art(parent: Control,k: String,x,y,w,h,below:=false) -> Art:
	var a:=Art.new(ICONS.get(k,k))
	a.name="Art_"+k
	parent.add_child(a,true)
	if below: parent.move_child(a,0)
	a.position=Vector2(x,y)
	a.size=Vector2(w,h)
	return a

func paint(a: Art,k: String):
	a.kind=ICONS.get(k,k)
	a.queue_redraw()

func button(b: Button,sz:=19,flat:=false):
	b.focus_mode=Control.FOCUS_NONE
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size",sz)
	b.add_theme_font_override("font",bold)
	for state in ["normal","hover","pressed","disabled","focus"]:
		var st: StyleBox=StyleBoxEmpty.new()
		if not flat:
			st=skin(Color("32241a") if state!="hover" else Color("694826"),Color("997852") if state!="hover" else GOLD,2,5,3)
		b.add_theme_stylebox_override(state,st)
	for state in ["font_color","font_hover_color","font_pressed_color","font_disabled_color"]:
		b.add_theme_color_override(state,Color("f9d496") if state!="font_hover_color" else Color.WHITE)

func tile(parent: Control,x,y,w,h,bg: Color,edge: Color,r:=4) -> Panel:
	var panel:=Panel.new()
	parent.add_child(panel)
	panel.position=Vector2(x,y)
	panel.size=Vector2(w,h)
	panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel",skin(bg,edge,2,r,2))
	return panel

func _ready():
	if not external: stock=EXAMPLE.duplicate()
	serif.font_names=PackedStringArray(["Georgia","Cambria","DejaVu Serif","Times New Roman"])
	serif.font_weight=700
	bold.font_names=PackedStringArray(["Segoe UI","Tahoma","DejaVu Sans"])
	bold.font_weight=700
	%Reopen.hide()
	_fit()
	resized.connect(_fit)
	art(%Backdrop,"back",0,0,1600,900)
	for panel in [%RecipesFrame,%DetailFrame,%PackFrame]:
		panel.add_theme_stylebox_override("panel",skin(Color("2b2019"),Color("7f5d36"),3,6,12))
	for area in [%Recipes,%Detail,%Pack]:
		art(area,"frame",0,0,572 if area==%Detail else 435,614,true)
	art(%Detail,"page",0,0,572,614,true)
	font(%Crumb,22,Color("efd29b"),true,true)
	font(%Title,51,Color("edc688"),true,true)
	font(%Gold,16,Color("ffce65"),true,true)
	%Crumb.text="TAB · ZANAAT"
	%Title.text="ÜRETİM"
	%Gold.position.x=1050
	%Gold.size.x=200
	font(%Level,16,Color("efc890"),true,true)
	%RightTitle.text="ÇANTA VE ÜRETİM"
	%Search.placeholder_text="Tarif, etki veya malzeme ara"
	text_at(%Detail,"Malzemeye tıkla",271,267,250,21,16,INK,true,true)
	text_at(%Detail,"Kaynağı veya tarifi gör",271,288,250,22,15,INK)
	var config:=ConfigFile.new()
	if config.load("user://favorites.cfg")==OK:
		favorites=config.get_value("workshop","items",{})
	%Stats.position=Vector2(265,129)
	%Stats.size.x=270
	var forged:=tile(%Header,1265,29,46,46,Color("201810"),EDGE,23)
	art(forged,"hammer",6,5,34,34)
	for l in [%LeftTitle,%RightTitle]: font(l,22,Color("edcf9a"),true,true)
	font(%ItemName,23,Color("ffe1a3"),true,true)
	font(%Rarity,20,Color("85d8f2"))
	font(%Need,20,Color("f3d6a0"),true,true)
	font(%Amount,22,IVORY,true,true)
	font(%Duration,17,Color("f7dba6"))
	%Duration.position.x=295
	font(%Weight,18,IVORY,true,true)
	button(%Reopen,23)
	%Reopen.pressed.connect(open_menu)
	button(%Close,32)
	%Close.add_theme_stylebox_override("normal",skin(Color("66201a"),Color("bb9761"),3,2,4))
	%Close.pressed.connect(close_menu)
	button(%Favorite,18,true)
	star=art(%Favorite,"empty_star",5,4,25,25)
	%Favorite.pressed.connect(favorite)
	%Favorite.tooltip_text="Favoriye ekle veya çıkar [F]"
	for b in [%Prev,%Next,%Minus,%Plus]: button(b,23)
	%Prev.pressed.connect(cycle.bind(-1))
	%Next.pressed.connect(cycle.bind(1))
	%Minus.pressed.connect(increment.bind(-1))
	%Plus.pressed.connect(increment.bind(1))
	%Prev.custom_minimum_size.x=35
	%Next.custom_minimum_size.x=35
	var tabs: Array=[%Tools,%Weapons,%Armor,%Build,%Survival,%Alchemy]
	for i in tabs.size():
		var b: Button=tabs[i]
		button(b,16,true)
		var width: int=[163,174,167,158,219,146][i]
		b.custom_minimum_size.x=width
		b.text=""
		var bg:=art(b,"tab",0,0,width,60)
		buttons.append(bg)
		var ring:=tile(b,0,1,58,58,Color(["372f27","58251c","193546","58452d","283e20","412249"][i]),Color("a99677"),3+26)
		art(ring,["hammer","sword","buckler","brick","tent","potion"][i],9,9,40,40)
		var caption: String=CATEGORIES[i+1].replace("i","İ").to_upper()
		var cap:=text_at(b,caption,57,3,width-72,54,16,IVORY,true,true)
		cap.add_theme_font_size_override("font_size",15 if i==4 else 16)
		b.pressed.connect(set_category.bind(i+1))
		b.tooltip_text="Kategoriye geç • Tekrar tıklayarak tümünü göster"
		b.mouse_entered.connect(func(): b.modulate=Color(1.22,1.2,1.1))
		b.mouse_exited.connect(func(): b.modulate=Color.WHITE)
	setup_search()
	%Hero.add_child(hero)
	hero.position=Vector2(-6,-7)
	hero.size=Vector2(191,175)
	button(%Craft,24,true)
	%Craft.text=""
	plate_art=art(%Craft,"craft",0,0,292,78)
	var caption:=text_at(%Craft,"ÜRET",30,0,232,77,30,Color("fff0bb"),true,true)
	caption.name="Caption"
	%Craft.pressed.connect(produce)
	%Craft.mouse_entered.connect(func():
		if get_node_or_null("%Craft") and is_instance_valid(plate_art) and not %Craft.disabled: paint(plate_art,"lit"))
	%Craft.mouse_exited.connect(func():
		if get_node_or_null("%Craft") and is_instance_valid(plate_art) and not %Craft.disabled: paint(plate_art,"craft"))
	%Progress.add_theme_stylebox_override("background",skin(INK,EDGE,1,3))
	%Progress.add_theme_stylebox_override("fill",skin(Color("ffc14e"),GOLD,0,3))
	%LoadBar.add_theme_stylebox_override("background",skin(Color("22180f"),Color("745940"),2,4))
	%LoadBar.add_theme_stylebox_override("fill",skin(Color("92703f"),Color("aa854e"),2,4))
	%LoadBar.max_value=CAP
	%Grid.columns=7
	%Grid.add_theme_constant_override("h_separation",4)
	%Grid.add_theme_constant_override("v_separation",3)
	for i in maxi(49,NAMES.size()):
		var slot:=Panel.new()
		%Grid.add_child(slot)
		slot.name="Slot%02d"%(i+1)
		slot.custom_minimum_size=Vector2(50,54)
		slot.add_theme_stylebox_override("panel",skin(Color("211914"),Color("675443"),2,4,3))
		var pic:=art(slot,"",4,1,42,40)
		var qty:=text_at(slot,"",1,31,46,21,15,Color("fff5dc"),false,true)
		qty.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		qty.add_theme_constant_override("outline_size",4)
		slots.append([slot,pic,qty])
		slot_keys.append("")
		slot.gui_input.connect(slot_click.bind(i))
		slot.mouse_entered.connect(func(): slot.modulate=Color(1.35,1.25,1.15))
		slot.mouse_exited.connect(func(): slot.modulate=Color.WHITE)
	var strip:=tile(%Pack,26,477,383,75,Color("191813"),EDGE)
	queue_text=text_at(strip,"",10,3,257,65,15,IVORY,false)
	queue_text.clip_text=true
	cancel=Button.new()
	strip.add_child(cancel)
	button(cancel,14)
	cancel.position=Vector2(268,12)
	cancel.size=Vector2(106,51)
	cancel.text="Son işi\niptal et"
	cancel.pressed.connect(func(): request_action("cancel"))
	%Progress.reparent(strip,false)
	%Progress.position=Vector2(8,65)
	%Progress.size=Vector2(248,6)
	for i in 4:
		var b: Button=%Footer.get_child(i)
		button(b,16,true)
		b.pressed.connect([close_menu,favorite,cycle_filter,max_order][i])
		b.custom_minimum_size.x=[140,156,210,242][i]
		var w:=64 if i==3 else (48 if i==0 else 32)
		var keycap:=tile(b,0,6,w,28,Color("271910"),Color("ae8a58"))
		text_at(keycap,["ESC","F","R","SHIFT"][i],0,0,w,28,15,IVORY)
		text_at(b,["GERİ","FAVORİ","FİLTRELE","MAKS. ÜRET"][i],w+9,0,b.custom_minimum_size.x-w-8,40,17,Color("e9c997"),false,true).name="Action"
		b.mouse_entered.connect(func(): b.modulate=Color(1.35,1.3,1.22))
		b.mouse_exited.connect(func(): b.modulate=Color.WHITE)
	supply_button=Button.new()
	%Footer.add_child(supply_button)
	button(supply_button,16)
	supply_button.custom_minimum_size=Vector2(272,38)
	supply_button.text="TEST · Eksikleri tamamla"
	supply_button.tooltip_text="Seçili tarifin eksik malzemelerini ekle. F8 ile test modunu aç veya kapat."
	supply_button.pressed.connect(func():
		if not pending and selected!="" and stock.get("practice",false):
			pending=true
			order_requested.emit("supply/"+selected,quantity))
	instant_button=Button.new()
	%Footer.add_child(instant_button)
	button(instant_button,15)
	instant_button.custom_minimum_size=Vector2(135,38)
	instant_button.text="Çantaya ekle"
	instant_button.tooltip_text="F3 · Malzeme, tezgâh ve bekleme gerekmez. TP kazandırmaz."
	instant_button.pressed.connect(func():
		if not pending and RECIPES.has(selected) and stock.get("explore",false):
			pending=true
			order_requested.emit("instant/"+selected,quantity))
	toast=text_at(%Canvas,"",520,207,560,37,17,IVORY)
	toast.add_theme_stylebox_override("normal",skin(Color("281912"),GOLD,1,6,6))
	toast.hide()
	refresh_list()

func setup_search():
	var s: LineEdit=%Search
	s.add_theme_font_size_override("font_size",18)
	s.add_theme_color_override("font_color",IVORY)
	s.add_theme_color_override("font_placeholder_color",MUTED)
	s.add_theme_color_override("caret_color",GOLD)
	for state in ["normal","focus","read_only"]:
		var st:=skin(Color("211813"),GOLD if state=="focus" else EDGE,2,4,3)
		st.content_margin_left=37
		st.content_margin_right=10
		s.add_theme_stylebox_override(state,st)
	art(s,"lens",8,8,22,22)
	s.text_changed.connect(func(_s): refresh_list())
	s.text_submitted.connect(func(_s): s.release_focus())
	var bar: VScrollBar=%Scroll.get_v_scroll_bar()
	bar.add_theme_stylebox_override("scroll",skin(Color("1a100c"),Color("37251b"),1,4))
	for st in ["grabber","grabber_highlight","grabber_pressed"]:
		var track:=skin(Color("966d43"),Color("bb945f"),1,4)
		track.content_margin_left=4
		track.content_margin_right=4
		bar.add_theme_stylebox_override(st,track)

# 16:9 tuvali koru. Farklı en-boy oranlarında metni kırpma.
func _fit():
	var factor:=minf(size.x/FULL.x,size.y/FULL.y)
	%Canvas.scale=Vector2.ONE*factor
	%Canvas.position=(size-FULL*factor)/2

func wipe(parent: Node):
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func recipe_button(k: String):
	var b:=Button.new()
	%List.add_child(b)
	b.name="Recipe_"+k
	b.custom_minimum_size=Vector2(368,55)
	button(b,18)
	b.disabled=not unlocked(k)
	var focus:=skin(Color("674124"),Color("ffce70"),2,5,7)
	focus.shadow_color=Color("ffae3680")
	b.add_theme_stylebox_override("normal",focus if k==selected else skin(Color("393431"),Color("776954"),2,5,2))
	b.add_theme_stylebox_override("disabled",skin(Color("31261f"),Color("55422f"),2,5))
	var edge: Color=RARITY[RECIPES[k][1]]
	var bg:=tile(b,6,4,47,47,Color("1c2529"),edge)
	art(bg,"buckler" if k=="shield" else k,2,2,43,43)
	var l:=text_at(b,NAMES[k],63,0,268,55,18,Color("fff3d9") if not b.disabled else MUTED,false)
	if k=="shield": l.add_theme_font_size_override("font_size",16)
	var count:=maximum(k,stock)
	var linked:=external and count==0 and not chain(k,1,stock).is_empty()
	var owned:bool=k in GEAR and stock.get(k,0)>0
	var status:="Aktif" if owned else ("Sırada" if queued.has(k) and k in GEAR else ("×%d"%count if count>0 else "Eksik"))
	if linked and not queued.has(k): status="Zincir"
	if owned and k in ["sword","sabre","bow","longbow"] and k not in [stock.get("melee",""),stock.get("ranged","")]: status="Çantada"
	if external and not owned and k in TIER_TWO and not stock.get("tier_two",false): status="Tezgâh II"
	l.size.x=202
	l.clip_text=true
	if NAMES[k].length()>16: l.add_theme_font_size_override("font_size",14)
	if favorites.has(k): art(b,"star",248,4,18,18)
	text_at(b,status,270,0,94,55,15,GREEN if owned or count>0 else MUTED,true,true)
	b.tooltip_text=NAMES[k]+"  •  "+RECIPES[k][5]
	b.pressed.connect(choose.bind(k))
	rows[k]=b

func refresh_list(reset_scroll:=true):
	var scroll: int=%Scroll.scroll_vertical
	var query:=fold(%Search.text.strip_edges())
	var matches: Array=[]
	for k in RECIPES:
		if query!="":
			var terms:String=NAMES[k]+" "+RECIPES[k][5]
			for part in RECIPES[k][3]: terms+=" "+NAMES[part]
			if not fold(terms).contains(query): continue
		if query=="" and not overview and RECIPES[k][0]!=category: continue
		if filtering==1 and ((maximum(k,stock)==0 and (not external or chain(k,1,stock).is_empty())) or (queued.has(k) and k in GEAR)): continue
		if filtering==2 and not favorites.has(k): continue
		matches.append(k)
	if not matches.has(selected):
		selected=""
		quantity=1
		for k in matches:
			if unlocked(k):
				selected=k
				break
	wipe(%List)
	rows.clear()
	for k in matches: recipe_button(k)
	if matches.is_empty():
		var msg:=Label.new()
		%List.add_child(msg)
		msg.text="Tarif bulunamadı."
		font(msg,18,MUTED)
	for i in buttons.size():
		paint(buttons[i],"active" if not overview and category==i+1 else "tab")
	%LeftTitle.text=("TÜM TARİFLER" if overview else CATEGORIES[category].to_upper())+"  ·  "+str(matches.size())
	%Hot2.get_node("Action").text=["FİLTRELE","ÜRETİLEBİLİR","FAVORİLER"][filtering]
	%Scroll.set_deferred("scroll_vertical",0 if reset_scroll else scroll)
	detail()

func choose(k: String):
	if not unlocked(k) or (not external and not job.is_empty()) or pending: return
	selected=k
	quantity=1
	category=RECIPES[k][0]
	refresh_list(false)

func set_category(i: int):
	if (not external and not job.is_empty()) or pending: return
	overview=(not overview and i==category)
	category=i
	%Search.clear()
	%Search.release_focus()
	refresh_list()

func cycle(step: int):
	set_category(posmod(category-1+step,6)+1)

# R sırasıyla üretilebilir, favori ve tüm tarifleri gösterir.
func cycle_filter():
	if (not external and not job.is_empty()) or pending: return
	filtering=(filtering+1)%3
	overview=true
	refresh_list()

func favorite():
	if selected=="" or (not external and not job.is_empty()) or pending: return
	if favorites.has(selected): favorites.erase(selected)
	else: favorites[selected]=true
	var config:=ConfigFile.new()
	config.set_value("workshop","items",favorites)
	config.save("user://favorites.cfg")
	notify("Favorilere eklendi" if favorites.has(selected) else "Favorilerden çıkarıldı")
	refresh_list(false)

func increment(delta: int):
	if (not external and not job.is_empty()) or pending: return
	quantity=clampi(quantity+delta,1,99)
	detail()

func max_order():
	if selected=="" or (not external and not job.is_empty()) or pending: return
	quantity=maxi(1,maximum(selected,stock))
	detail()
	produce()


func draw_pack():
	var i:=0
	for k in NAMES:
		if stock.get(k,0)<=0: continue
		var s: Array=slots[i]
		slot_keys[i]=k
		paint(s[1],k)
		s[2].text="x%d"%stock[k]
		s[0].tooltip_text="%s   ×%d\n%.1f kg"%[NAMES[k],stock[k],MASS[k]*stock[k]/10.0]
		s[0].add_theme_stylebox_override("panel",skin(Color("253823") if k in USABLE or k in FOODS else Color("211914"),GREEN if k in USABLE or k in FOODS else (GOLD if k in GEAR else EDGE),2,4))
		if k in ["sword","sabre","bow","longbow"]:
			var active:bool=k in [stock.get("melee",""),stock.get("ranged","")]
			s[0].tooltip_text+="\n"+("Kuşanıldı" if active else "Kuşanmak için tıkla")
			if active: s[0].add_theme_stylebox_override("panel",skin(Color("26433a"),GREEN,2,4))
		if k in USABLE: s[0].tooltip_text+="\nKullanmak için tıkla • "+RECIPES[k][5]
		elif k=="fish": s[0].tooltip_text+="\nAteşte [E] ile pişir."
		elif k in FOODS: s[0].tooltip_text+="\nTüketmek için tıkla"
		elif k in GEAR: s[0].tooltip_text+="\n"+RECIPES[k][4]+" • "+RECIPES[k][5]
		s[0].mouse_default_cursor_shape=CURSOR_POINTING_HAND if k in USABLE or k in FOODS or RECIPES.has(k) else CURSOR_ARROW
		i+=1
	for j in range(i,slots.size()):
		slot_keys[j]=""
		slots[j][0].mouse_default_cursor_shape=CURSOR_ARROW
		slots[j][0].add_theme_stylebox_override("panel",skin(Color("211914"),Color("675443"),2,4))
		paint(slots[j][1],"")
		slots[j][2].text=""
		slots[j][0].tooltip_text=""
	var m:=mass(stock)
	%LoadBar.max_value=capacity(stock)
	%LoadBar.value=m
	%Weight.text=("%d" % int(m/10.0) if m%10==0 else "%.1f"%(m/10.0))+" / %d kg"%int(capacity(stock)/10.)
	%Weight.add_theme_color_override("font_color",BAD if m>capacity(stock) else IVORY)
	%Weight.tooltip_text="Taşıma kapasitesi"
	if stock.get("unlimited",false):
		%Weight.text="Sınırsız"
		%Weight.tooltip_text="Test kampında ağırlık sınırı yok."

func request_action(command:String):
	if pending or not external: return
	pending=true
	order_requested.emit(command,1)

func slot_click(event:InputEvent,i:int):
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var k:String=slot_keys[i]
		if k in ["bow","longbow","sword","sabre"]: request_action("equip/"+k)
		elif k in USABLE: request_action("use/"+k)
		elif k in FOODS: request_action("food/"+k)
		elif RECIPES.has(k): jump(k)

func jump(k:String):
	if pending: return
	if not RECIPES.has(k):
		notify(SOURCE.get(k,"Doğada topla."))
		return
	filtering=0
	overview=false
	%Search.clear()
	%Search.release_focus()
	choose(k)
	%Scroll.set_deferred("scroll_vertical",0)

func detail():
	draw_pack()
	%Gold.text="%d TP  ·  +%d%% hız"%[stock.get("xp",0),roundi((speed(stock)-1)*100)]
	%Level.text="USTALIK  %d / 10"%level(stock)
	if stock.get("boxes",0)>0: %Level.text="Tezgâh II · %d sandık"%stock.boxes
	%Level.tooltip_text="Ustalık %d/10 · Önce çanta, sonra bağlı sandıklar.\nTezgâhın 6 m yakınında ateş, çadır veya enerjili sigorta ilgili tarifleri hızlandırır."%level(stock)
	cancel.disabled=job.is_empty() or pending or not external or not job.has("paid")
	if job.is_empty():
		queue_text.text="Sıra boş  ·  0 / 4\nSilaha tıkla ve kuşan"
		queue_text.tooltip_text=""

	wipe(%Stats)
	wipe(%Materials)
	var busy:=(not external and not job.is_empty()) or pending
	%Search.editable=not busy
	%Amount.text=str(quantity)
	%Minus.disabled=busy or quantity<=1 or selected==""
	var free:bool=external and stock.get("unlimited",false)
	var explore:bool=external and stock.get("explore",false) and not free
	var ceiling:=99 if explore and selected not in GEAR else maximum(selected,stock)
	if external and quantity>=ceiling and not chain(selected,quantity+1,stock).is_empty(): ceiling=quantity+1
	%Plus.disabled=busy or quantity>=ceiling or selected==""
	instant_button.visible=explore
	instant_button.disabled=busy or selected=="" or (selected in GEAR and (queued.has(selected) or stock.get(selected,0)>0))
	supply_button.custom_minimum_size.x=124 if explore else 272
	supply_button.text="Malzeme al" if explore else "TEST · Eksikleri tamamla"
	supply_button.visible=external and stock.get("practice",false) and not free
	supply_button.disabled=true
	%Favorite.disabled=selected=="" or busy
	paint(star,"star" if favorites.has(selected) else "empty_star")
	%Progress.visible=not job.is_empty()
	var full:bool=not job.is_empty() and job.get("waiting",[]).size()>=3
	var duplicate_gear:bool=selected in GEAR and queued.has(selected)
	var locked: bool = external and selected in TIER_TWO and not stock.get("tier_two",false)
	var plan:=chain(selected,quantity,stock) if external and quantity>maximum(selected,stock) else {}
	%Craft.disabled=locked or busy or (full and not free) or duplicate_gear or (quantity>maximum(selected,stock) and plan.is_empty())
	paint(plate_art,"busy" if busy else ("off" if %Craft.disabled else "craft"))
	var label: Label=%Craft.get_node("Caption")
	label.text="ÜRET" if job.is_empty() else "SIRAYA EKLE"
	if selected in GEAR and stock.get(selected,0)>0: label.text="AKTİF"
	elif duplicate_gear: label.text="SIRADA"
	elif free and selected!="": label.text="HEMEN AL"
	elif locked: label.text="TEZGÂH II"
	elif full: label.text="SIRA DOLU"
	elif %Craft.disabled: label.text="YETERSİZ"
	elif not plan.is_empty(): label.text="ZİNCİR ÜRET"
	if label.text=="AKTİF" and selected in ["sword","sabre","bow","longbow"] and selected not in [stock.get("melee",""),stock.get("ranged","")]: label.text="ÇANTADA"
	if pending: label.text="BEKLE"
	label.add_theme_font_size_override("font_size",24)
	%Craft.tooltip_text="Malzemeleri ve kapasiteyi kontrol et." if label.text=="YETERSİZ" else ""
	if locked: %Craft.tooltip_text="İnşa menüsünden Tezgâh II kur ve 4 m içine yaklaş."
	hero.show_item(selected)
	if selected=="":
		%ItemName.text="TARİF SEÇ"
		%Rarity.text="Erişilebilir tarif yok"
		%Duration.text="—"
		return
	var r: Array=RECIPES[selected]
	%ItemName.add_theme_font_size_override("font_size",19 if NAMES[selected].length()>17 else 23)
	%ItemName.text=NAMES[selected].replace("i","İ").to_upper()
	%Rarity.text=r[1]
	%Rarity.add_theme_color_override("font_color",RARITY[r[1]])
	var lines: Array=["Kullanım","Etki","Çantada","Üretilebilir"]
	var values: Array=[r[4],r[5],str(stock.get(selected,0)),str(maximum(selected,stock))]
	for i in 4:
		var line:=HBoxContainer.new()
		%Stats.add_child(line)
		line.custom_minimum_size.y=26
		var l:=text_at(line,lines[i],0,0,0,0,15,Color("f3d6a0"),false)
		l.size_flags_horizontal=SIZE_EXPAND_FILL
		text_at(line,values[i],0,0,0,0,15,IVORY if i==0 else GREEN,false,true)
	for k in r[3]:
		var need: int=r[3][k]*quantity
		var have:=available(stock,k)
		var good:=free or have>=need
		if not good and not busy and not duplicate_gear and not (selected in GEAR and stock.get(selected,0)>0):
			supply_button.disabled=false
		var cell:=Control.new()
		cell.custom_minimum_size=Vector2(112,102)
		cell.name="Material_"+k
		%Materials.add_child(cell)
		var card:=tile(cell,21,2,70,70,Color("263222") if good else Color("41231b"),Color("81b961") if good else BAD)
		art(card,k,3,1,61,57)
		var count:=text_at(card,"%d/%d"%[have,need],3,43,62,25,16,IVORY if good else BAD,false,true)
		if free: count.text="∞"
		count.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		count.add_theme_constant_override("outline_size",4)
		if good: art(card,"check",51,-9,29,29)
		text_at(cell,NAMES[k],0,73,112,26,15,IVORY)
		var link:=Button.new()
		cell.add_child(link)
		link.flat=true
		link.focus_mode=Control.FOCUS_NONE
		link.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		link.mouse_default_cursor_shape=CURSOR_POINTING_HAND
		link.pressed.connect(jump.bind(k))
		link.tooltip_text=NAMES[k]+"  •  "+("Yeterli" if good else "%d eksik"%(need-have))
		if stock.get("depot",{}).get(k,0)>0:
			link.tooltip_text+="\nÇanta %d · Bağlı sandık %d"%[stock.get(k,0),stock.depot[k]]
		link.tooltip_text+="\n"+("Tarifi açmak için tıkla" if RECIPES.has(k) else SOURCE.get(k,""))
	if not plan.is_empty():
		var raw:=PackedStringArray()
		for key in plan.paid: raw.append(NAMES[key]+" ×"+str(plan.paid[key]))
		%Craft.tooltip_text=" → ".join(plan.steps)+" → "+NAMES[selected]+"\n"+" · ".join(raw)
	%Duration.text="Test · Ücretsiz ve anında" if free else "%.1f sn  ·  +%d TP"%[duration(selected,stock)*quantity,10*quantity]
	if not plan.is_empty(): %Duration.text="%.1f sn · %d ara üretim"%[plan.time,plan.steps.size()]
	var site:=station(selected,stock)
	if site!="" and not free:
		%Duration.text="%.1f sn · %s +%%25"%[plan.get("time",duration(selected,stock)*quantity),site]
	update_progress()

func produce():
	if selected=="" or pending or %Craft.disabled: return
	if maximum(selected,stock)<quantity:
		if external and not chain(selected,quantity,stock).is_empty():
			pending=true
			order_requested.emit("chain/"+selected,quantity)
			return
		notify("Malzeme veya kapasite yetersiz.")
		return
	if external:
		pending=true
		detail()
		order_requested.emit(selected,quantity)
	else:
		job=reserve(selected,quantity,stock)
		detail()

func notify(message: String):
	toast.text=message
	toast.show()
	message_left=2.0

func update_progress():
	if job.is_empty(): return
	var ratio:=clampf(1.0-job.left/job.time,0,1)
	%Progress.value=ratio*100
	var waiting:Array=job.get("waiting",[])
	queue_text.text="%s ×%d  ·  %.1f sn\n%d / 4  •  %s"%[NAMES[job.item],job.n,job.left,1+waiting.size(),"Sırada "+NAMES[waiting[0].item] if waiting.size() else "Üretiliyor"]
	var lines:=PackedStringArray()
	for entry in [job]+waiting: lines.append("%s ×%d   %.1f sn"%[NAMES[entry.item],entry.n,entry.left])
	queue_text.mouse_filter=MOUSE_FILTER_STOP
	queue_text.tooltip_text="\n".join(lines)
	cancel.tooltip_text="İptal ve iade • "+lines[-1]

func _process(delta):
	if message_left>0:
		message_left-=delta
		if message_left<=0: toast.hide()
	if job.is_empty(): return
	if not external:
		if advance(job,stock,delta):
			var k: String=job.item
			var n: int=job.n
			job={}
			quantity=1
			refresh_list(false)
			notify("%s  ×%d envantere eklendi."%[NAMES[k],n])
			crafted.emit(k,n)
			return
	else:
		job.left=maxf(0,job.left-delta)
	update_progress()

# Bağlı oyunda miktarlar sunucudan gelir. Yerel sayaç yalnızca gösterim içindir.
func sync_server(bag: Dictionary,order: Dictionary,message: String=""):
	external=true
	var old:=job
	pending=false
	stock=bag.duplicate()
	job=order.duplicate(true)
	queued.clear()
	if not job.is_empty():
		for entry in [job]+job.get("waiting",[]): queued[entry.item]=true
	if not old.is_empty() and message.contains("envantere"): crafted.emit(old.item,old.n)
	if not message.begins_with("Eksikler tamamlandı"): quantity=1
	refresh_list(false)
	if message!="": notify(message)

func close_menu():
	%Search.release_focus()
	%Canvas.hide()
	%Reopen.visible=not external
	if external: hide()
	closed.emit()

func open_menu():
	show()
	%Reopen.hide()
	%Canvas.show()
	_fit()
	if job.is_empty(): refresh_list(false)
	else: detail()

func _input(event):
	if is_visible_in_tree() and %Canvas.visible and event is InputEventMouseButton and event.pressed:
		if %Search.has_focus() and not %Search.get_global_rect().has_point(event.position):
			%Search.release_focus()

	if not is_visible_in_tree() or not event is InputEventKey or not event.pressed or event.echo: return
	var code: int=event.physical_keycode if event.physical_keycode else event.keycode
	if not %Canvas.visible:
		if not external and code==KEY_Z:
			open_menu()
			get_viewport().set_input_as_handled()
		return
	if code in [KEY_ESCAPE,KEY_TAB]:
		close_menu()
	elif %Search.has_focus():
		return
	elif code==KEY_Q: cycle(-1)
	elif code==KEY_E: cycle(1)
	elif code==KEY_F: favorite()
	elif code==KEY_R: cycle_filter()
	elif code==KEY_SHIFT: max_order()
	elif code in [KEY_Z,KEY_I]: close_menu()
	else: return
	get_viewport().set_input_as_handled()

