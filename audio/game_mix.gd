extends Node

const CHANNELS := {"Master":"Genel ses","Music":"Müzik","Nature":"Ortam ve hava","Effects":"Oyun efektleri","Interface":"Arayüz","Voice":"Sohbet ve Taklitçi"}
const DEFAULTS := {"Master":100,"Music":65,"Nature":85,"Effects":100,"Interface":65,"Voice":100}
var music := AudioStreamPlayer.new()
var canopy := AudioStreamPlayer.new()
var click := AudioStreamPlayer.new()
var demo := AudioStreamPlayer.new()
var game
var night := false
var shelter := 0.
var levels := DEFAULTS.duplicate()
var silent := false
var previewing := false
var playable := false
var sample_left := 0.
var air_sample:AudioStreamOggVorbis

func asset(id:String, looped:bool)->AudioStreamOggVorbis:
	var path:="res://audio/"+id+".ogg"
	var stream:AudioStreamOggVorbis
	if ResourceLoader.exists(path) and (not OS.has_feature("editor") or FileAccess.file_exists(path+".import")):
		stream=ResourceLoader.load(path,"",ResourceLoader.CACHE_MODE_IGNORE)
	else:
		stream=AudioStreamOggVorbis.load_from_file(path)
	if stream: stream.loop=looped
	return stream

func _ready():
	game=get_node("../../NetworkManager")
	for key in CHANNELS:
		if AudioServer.get_bus_index(key)<0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count-1,key)
		level(key,levels[key])
	for track in [music,canopy,click,demo]:
		add_child(track)
		track.volume_db=-80.
	music.bus="Music"
	music.stream=asset("night",true)
	canopy.bus="Nature"
	canopy.stream=asset("forest",true)
	click.bus="Interface"
	click.stream=asset("press",false)
	click.volume_db=-7.
	click.max_polyphony=3
	playable=AudioServer.get_driver_name()!="Dummy"
	if playable:
		music.play()
		canopy.play()

func _exit_tree():
	for node in [music,canopy,click,demo]:
		node.stop()
		node.stream=null

func level(key:String,value:float):
	levels[key]=value
	var i:=AudioServer.get_bus_index(key)
	if i<0: return
	AudioServer.set_bus_volume_db(i,linear_to_db(maxf(.0001,value*.01)))
	AudioServer.set_bus_mute(i,value<=0. or (key=="Master" and silent))

func mute(on:bool):
	silent=on
	level("Master",levels.Master)

func tick():
	if playable: click.play()

func preview(key:String):
	if not playable: return
	demo.stop()
	demo.bus=key
	if key=="Nature":
		if not air_sample: air_sample=asset("forest",false)
		demo.stream=air_sample
	else:
		demo.stream=get_parent().sounds.get("axe",click.stream)
	sample_left=2.3
	demo.volume_db=-6.
	demo.play()

func _process(delta:float):
	if not playable: return
	if demo.playing:
		sample_left-=delta
		demo.volume_db=-6.+linear_to_db(clampf(sample_left*3.,.0001,1.))
		if sample_left<=0.: demo.stop()
	var menu:bool=not game.running
	var duck:bool=not menu and (game.voice.talking or game.dialog.opened or not game.voice.streams.is_empty() or not game.voice.cues.is_empty())
	var score:float=-6. if menu or previewing else (-19. if night else -80.)
	var air:float=-18. if menu else (-9. if night else -15.)-shelter*19.
	if not menu and game.stillness>0.:
		var hush:=smoothstep(0.,1.4,game.stillness)*smoothstep(0.,.22,6.-game.stillness)
		score-=60.*hush
		air-=60.*hush
	var f:=1.-exp(-delta*2.6)
	music.volume_linear=lerpf(music.volume_linear,db_to_linear(score-(13. if duck else 0.)),f)
	canopy.volume_linear=lerpf(canopy.volume_linear,db_to_linear(air-(7. if duck else 0.)),f)
