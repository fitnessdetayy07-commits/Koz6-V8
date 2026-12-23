extends RefCounted

# Positive values are physical keys, negative values are mouse buttons.
const ACTIONS := {
	"move_forward":[KEY_W,"İleri"],"move_backward":[KEY_S,"Geri"],
	"move_left":[KEY_A,"Sola git"],"move_right":[KEY_D,"Sağa git"],
	"jump":[KEY_SPACE,"Zıpla"],"sprint":[KEY_SHIFT,"Koş"],"crouch":[KEY_CTRL,"Eğil"],
	"interact":[KEY_E,"Kullan / tutarak işlemler veya yardım"],"attack":[-1,"Vur / yerleştir"],
	"cancel_build":[-2,"Savun / işlemler / inşayı iptal et"],"ping":[-3,"Takıma işaret koy"],
	"shoot":[KEY_X,"Yayla ateş et"],"whistle":[KEY_V,"Düdük çal"],"angle":[KEY_Q,"Olta / önceki parça"],
	"drop":[KEY_G,"Bırak / sök / sandıktan al"],"inspect":[KEY_R,"İncele / döndür / kül al"],
	"repair":[KEY_K,"Onar"],"upgrade":[KEY_U,"Yükselt"],"deposit":[KEY_F,"Sandığa koy / odun ekle"],
	"wash":[KEY_J,"Yıkan"],"resin":[KEY_T,"Reçine ekle"],"bed":[KEY_Y,"Yatak / taş"],
	"fuel":[KEY_O,"Yakıt ekle"],"canopy":[KEY_N,"Sundurma"],
	"build_shelter":[KEY_B,"İnşa menüsü"],"build_fire":[KEY_C,"Kamp ateşi"],
	"wall":[KEY_7,"Duvar"],"spikes":[KEY_8,"Dikenler"],"bench":[KEY_9,"Tezgâh"],"chest":[KEY_0,"Sandık"],
	"quick_slot_1":[KEY_1,"1. yuva"],"quick_slot_2":[KEY_2,"2. yuva"],"quick_slot_3":[KEY_3,"3. yuva"],
	"quick_slot_4":[KEY_4,"4. yuva"],"quick_slot_5":[KEY_5,"5. yuva"],"burnt":[KEY_6,"Yanık yiyecek"],
	"workshop":[KEY_TAB,"Zanaat ve çanta"],"map":[KEY_L,"Harita"],"controls_help":[KEY_H,"Kontroller"],
	"mute":[KEY_M,"Tüm sesleri aç / kapat"],"journal":[KEY_P,"Günlük (haritada tarama)"]
}
const SECTIONS := {"move_forward":"HAREKET","interact":"ETKİLEŞİM","build_shelter":"İNŞA","quick_slot_1":"HIZLI ERİŞİM","workshop":"MENÜLER"}
const BUTTONS := {-1:"Sol tık",-2:"Sağ tık",-3:"Orta tuş",-8:"Fare 4",-9:"Fare 5"}
const FIXED := [KEY_ESCAPE,KEY_I,KEY_Z,KEY_ENTER,KEY_KP_ENTER,KEY_META,KEY_ALT,KEY_PRINT,KEY_UNKNOWN]
var keys := {}
var reverse := {}
var hints := {}

static func from_event(e:InputEvent)->int:
	if e is InputEventMouseButton: return -e.button_index
	if e is InputEventKey: return e.physical_keycode if e.physical_keycode else e.keycode
	return 0

func valid(k:int)->bool:
	if k<0: return BUTTONS.has(k)
	return k>0 and k<KEY_UNKNOWN and k not in FIXED and not (k>=KEY_F1 and k<=KEY_F35) and OS.get_keycode_string(k)!=""

static func title(k:int)->String:
	if k<0: return BUTTONS.get(k,"?")
	if k==KEY_SPACE: return "Boşluk"
	return OS.get_keycode_string(k)

func read(cfg:ConfigFile):
	keys.clear()
	for a in ACTIONS:
		var raw=cfg.get_value("bindings",a,ACTIONS[a][0])
		if not raw is int or not valid(raw) or raw in keys.values():
			reset()
			return
		keys[a]=raw
	apply()

func reset():
	for a in ACTIONS: keys[a]=ACTIONS[a][0]
	apply()

func write(cfg:ConfigFile):
	for a in keys: cfg.set_value("bindings",a,keys[a])

func assign(a:String,k:int)->bool:
	if not keys.has(a) or not valid(k): return false
	var other=keys.find_key(k)
	if other!=null: keys[other]=keys[a]
	keys[a]=k
	apply()
	return true

func apply():
	reverse.clear()
	hints.clear()
	for a in keys:
		var k:int=keys[a]
		var original:int=ACTIONS[a][0]
		reverse[k]=original
		if k!=original: hints["["+title(original)+"]"]="["+title(k)+"]"
		if not InputMap.has_action(a): continue
		for prior in InputMap.action_get_events(a):
			if prior is InputEventKey or prior is InputEventMouseButton: InputMap.action_erase_event(a,prior)
		var e
		if k<0:
			e=InputEventMouseButton.new()
			e.button_index=-k
		else:
			e=InputEventKey.new()
			e.physical_keycode=k
		InputMap.action_add_event(a,e)
		if a=="workshop":
			var alt:=InputEventKey.new()
			alt.physical_keycode=KEY_I
			InputMap.action_add_event(a,alt)

func code(event:InputEvent)->int:
	var raw:=from_event(event)
	return reverse.get(raw,raw if raw in FIXED or (raw>=KEY_F1 and raw<=KEY_F35) else 0)

func key(a:String)->String:
	return title(keys[a])

func prompt(s:String)->String:
	if hints.is_empty() or not s.contains("["): return s
	var parts:=s.split("[")
	for i in range(1,parts.size()):
		var pos:=parts[i].find("]")
		var tag:="["+parts[i].left(pos+1)
		parts[i]=hints.get(tag,tag)+parts[i].substr(pos+1)
	return "".join(parts)
