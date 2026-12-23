extends WorldEnvironment
## Güneş, gök ve zemin. Görüntü dosyası gerektirmez.
const START := 711.0/1440.0
const DUSK := 855.0/1440.0
@export_range(0.5,2.0,0.01) var exposure := 1.04
@export_range(0.9,1.3,0.01) var contrast := 1.015
@export_range(0.8,1.4,0.01) var saturation := .995
@export_range(0.1,3.0,0.05) var occlusion := 1.28
@export_range(20,140,1) var shadow_distance := 76.0
@export_range(5,90,1) var fog_start := 22.0
@onready var sun: DirectionalLight3D = $"../Sun"
var sky_mat := ShaderMaterial.new()
var soil: StandardMaterial3D
var leaves: Array[ShaderMaterial] = []
func leaf_surface(kind:int) -> ShaderMaterial:
	if leaves.is_empty():
		for i in 3:
			var m:=ShaderMaterial.new()
			m.shader=preload("res://shaders/breeze.gdshader")
			m.set_shader_parameter("kind",i)
			m.set_shader_parameter("needles",preload("res://art/pine_Tufts.png") if i==2 else preload("res://art/field_needle_spray.png"))
			leaves.append(m)
	return leaves[kind]

var outcrop_mat:ShaderMaterial
func stone_surface() -> ShaderMaterial:
	if outcrop_mat==null:
		outcrop_mat=ShaderMaterial.new()
		outcrop_mat.shader=preload("res://shaders/crag.gdshader")
		outcrop_mat.set_shader_parameter("lichen",preload("res://art/outcrop_Lichen.png"))
		outcrop_mat.set_shader_parameter("slate",preload("res://art/outcrop_Schist.png"))
		outcrop_mat.set_shader_parameter("duff",preload("res://art/Understory.png"))
		outcrop_mat.set_shader_parameter("snowpack",snowpack)
		outcrop_mat.set_shader_parameter("rain_film",film_level)
	var peak:Vector3=get_parent().valley.zones.snow
	outcrop_mat.set_shader_parameter("summit",Vector2(peak.x,peak.z))
	return outcrop_mat

var last_phase := -1.0
var wind_vec: Vector2 = Vector2.RIGHT
var gust_amp: float = 0.0

func get_wind_vec() -> Vector2:
	return wind_vec

var winter:=0.
var snowpack:=0.
var rain_strength:=0.
var squall:=0.
var haze_mix:=0.
var season_color:=Vector3.ONE
var lunar_angle:=PI
var climate_seed:=-1
var climate_day:=-1
var last_clock:=-1.
var thunder_due:=-1
var flash_left:=0.
var ambient_base:=0.
var rain_film:=0.

# A shared calendar, sampled directly even on the first frame after joining.
func climate(phase:float,day:int,world_seed:int,front:float):
	var clock:=day-1.+phase
	var year:=fposmod(clock+posmod(world_seed,28),28.)/7.
	var season:=floori(year)
	var blend:=smoothstep(.75,1.,year-season)
	var palette:=[Vector3(.89,1.11,.86),Vector3(1.06,1.02,.84),Vector3(1.28,.82,.53),Vector3(.8,.91,1.07)]
	season_color=palette[season].lerp(palette[(season+1)%4],blend)
	winter=blend if season==2 else 1.-blend if season==3 else 0.
	lunar_angle=TAU*fposmod(clock+posmod(world_seed,29),29.)/29.
	var pattern:=posmod(hash(Vector2i(world_seed,day)),10000)*.0001
	var peak:=.7+.055*pattern
	squall=front*smoothstep(.665,peak,phase)*(1.-smoothstep(peak+.02,.817,phase))
	var dawn:=.035+.1*pattern
	haze_mix=smoothstep(dawn-.034,dawn,phase)*(1.-smoothstep(dawn+.02,dawn+.077,phase))
	haze_mix=maxf(haze_mix,squall*lerpf(.27,.96,winter))
	rain_strength=front*(1.-winter*smoothstep(.5,.65,phase))
	var morning:=smoothstep(.385,.417,phase)*(1.-smoothstep(.467,.566,phase))
	var evening:=smoothstep(.66,.704,phase)*(1.-smoothstep(.799,.97,phase))
	rain_film=morning+evening*(1.-winter)
	# New maps inherit calendar moisture. Surface water drains after a shower.
	if climate_seed!=world_seed: film_level=rain_film
	film_level=maxf(film_level,rain_film)
	# Snow lasts overnight, thaws in the morning and builds up again at dusk.
	var thaw:=smoothstep(.385,.59,phase)
	var deposit:=smoothstep(.66,.799,phase)
	snowpack=winter*(.94-.59*thaw+.59*deposit)
	var strike:=day-1.+peak+.009
	if world_seed!=climate_seed or clock<last_clock or clock-last_clock>.01:
		thunder_due=-1
		flash_left=0.
		sky_mat.set_shader_parameter("flash",0.)
	elif last_clock<strike and clock>=strike and winter<.6:
		sky_mat.set_shader_parameter("strike_angle",TAU*pattern+day*.7)
		flash_left=.27
		thunder_due=Time.get_ticks_msec()+int(900+pattern*2700)
	last_clock=clock
	climate_seed=world_seed
	climate_day=day
	sky_mat.set_shader_parameter("lunar_angle",lunar_angle)
	sky_mat.set_shader_parameter("cloud_clock",clock*1000.)

func update_wind(phase: float, storm: float) -> void:
	var cycle := TAU * phase
	var heading := .42 + posmod(climate_seed,83)*.063 + .33*sin(cycle*3.0) + .12*sin(cycle*11.0)
	var pulse := .5 + .32*sin(cycle*47.0) + .18*sin(cycle*83.0)
	gust_amp = smoothstep(.18,.95,pulse)*lerpf(.48,1.0,storm)
	wind_vec = Vector2.from_angle(heading)*(.65 + .7*storm + gust_amp)
	sky_mat.set_shader_parameter("wind_vec",wind_vec)
	sky_mat.set_shader_parameter("prevailing",Vector2.from_angle(.42+posmod(climate_seed,83)*.063))
	sky_mat.set_shader_parameter("gust_amp",gust_amp)
	for m in leaves:
		m.set_shader_parameter("wind",wind_vec)
		m.set_shader_parameter("gust",gust_amp)
		m.set_shader_parameter("wetness",film_level)
		m.set_shader_parameter("season_tint",season_color)
		m.set_shader_parameter("snowpack",snowpack)
		m.set_shader_parameter("sunlight",smoothstep(.0,.08,phase)*(1.-smoothstep(DUSK-.04,DUSK+.025,phase)))

# ground_splat.gdshader
const GROUND_SPLAT := """
shader_type spatial;
uniform float route_angle;
uniform vec4 trail_link0;
uniform vec4 trail_link1;
uniform vec4 trail_link2;
uniform vec4 trail_link3;
uniform vec4 trail_link4;
uniform vec4 trail_link5;
uniform vec4 trail_link6;
uniform vec4 trail_link7;
uniform vec4 trail_link8;
uniform vec4 trail_link9;
uniform vec2 summit;
float path_distance(vec2 p,vec4 ends){
	vec2 dir=ends.zw-ends.xy;
	return length(p-ends.xy-dir*clamp(dot(p-ends.xy,dir)/max(.001,dot(dir,dir)),0.,1.));
}
uniform vec2 lodge;
uniform sampler2D duff : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D weights : filter_linear_mipmap, repeat_disable;
uniform sampler2D earth : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D litter : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D granite : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D trail : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D earth_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D litter_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D granite_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D trail_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D needles : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 wind_vec;
uniform float moisture;
uniform float retained;
uniform float snowpack;
uniform vec3 season_tint=vec3(1.);
uniform vec4 boots[16];
uniform vec2 print_axes[16];
uniform int boot_count;
varying float ground_height;
uniform float rain;
uniform float normal_scale;
varying vec2 ground_pos;

void vertex() {
	ground_height=(MODEL_MATRIX*vec4(VERTEX,1.)).y;
	ground_pos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xz;
}

void fragment() {
	vec2 p = ground_pos;
	vec2 uv = p * vec2(1.0,-1.0);
	vec2 floor_uv=uv*.25;
	// Distort the ground atlas at terrain scale. Keep relief taps in the same space.
	vec3 macro=texture(duff,uv*.027).rgb;
	floor_uv+=(macro.gb-.35)*.019;
	vec3 bed=texture(duff,floor_uv).rgb;
	vec3 broad=texture(duff,mat2(vec2(.72,-.69),vec2(.69,.72))*floor_uv*.387).rgb;
	float island=smoothstep(.15,.89,broad.g*.55+bed.g*.46+.18*broad.r);
	float close_up=1.-smoothstep(3.,19.,length(VERTEX));
	vec2 a = uv * .31 + .043*(broad.bg-.32);
	vec2 b = uv * .53 + .06*(macro.gb-.33);
	vec2 c = uv * .74;
	vec2 d = uv * .43;
	vec4 w = texture(weights, p / 200.0 + .5);
	float t=max(0.,-p.y-90.);
	float bend=-1.2*sin(p.y*.34)+smoothstep(0.,55.,t)*(17.*sin(t*.022+route_angle)+8.*sin(t*.061+route_angle));
	float trail_mix=1.-smoothstep(.65,1.69,abs(p.x-bend)+.45*(bed.r-.5));
	vec2 walk=p-lodge;
	float approach=(1.-smoothstep(.8,2.1,abs(walk.x)))*smoothstep(2.,3.,walk.y)*(1.-smoothstep(7.,13.,walk.y));
	float fork=min(min(path_distance(p,trail_link0),path_distance(p,trail_link1)),
		min(path_distance(p,trail_link2),path_distance(p,trail_link3)));
	if (p.y < -245.) {
		fork=min(fork,min(path_distance(p,trail_link4),path_distance(p,trail_link5)));
		fork=min(fork,min(path_distance(p,trail_link6),path_distance(p,trail_link7)));
		fork=min(fork,min(path_distance(p,trail_link8),path_distance(p,trail_link9)));
	}
	trail_mix=max(max(trail_mix,approach),1.-smoothstep(.68,1.82,fork+.34*(bed.r-.5)));
	vec4 outer=mix(vec4(.32,.5,.05+island*.21,0.),vec4(.07,.06,.0,.95),trail_mix);
	w=mix(w,outer,smoothstep(96.,100.,max(abs(p.x),abs(p.y))));
	float grit = texture(granite,c).r;
	vec3 fragments=texture(duff,vec2(-uv.y,uv.x)*.54+macro.gb*.018).rgb;
	float gravel=smoothstep(.54,.81,bed.b+.23*bed.r+.14*fragments.r);
	float mulch=smoothstep(.31,.73,fragments.r+.15*broad.b);
	float loam = texture(earth,a).r;
	float flecks = texture(needles,b).r;
	w *= vec4(.77+loam, .8+flecks, .5+grit+island*3., 1.0);
	w /= max(dot(w,vec4(1.0)),.001);
	vec3 soil = vec3(.41,.31,.209) * (.085+loam);
	vec3 pine = mix(vec3(.151,.114,.062),vec3(.49,.273,.095),flecks) * texture(litter,b).r;
	vec3 moss = mix(vec3(.112,.172,.058),vec3(.26,.235,.181),smoothstep(.57,.92,grit)) * (.45+grit*.7);
	vec2 diagonal=mat2(vec2(.8,.6),vec2(-.6,.8))*uv*.177;
	float pressed=mix(texture(trail,d).r,texture(trail,diagonal).r,.23+.48*smoothstep(.18,.81,broad.r));
	vec3 path=vec3(.48,.342,.208)*pressed;
	path*=.81+.27*texture(granite,diagonal*4.67).r;
	float rut=abs(abs(p.x-bend+.09*(broad.g-.45))-.61);
	float track=(1.-smoothstep(.08,.265,rut+.15*(bed.r-.5)))*close_up;
	float tread=abs(fract(p.y*6.+rut*3.)-.5);
	float groove=track*smoothstep(.21,.37,tread);
	path*=1.-track*.26-groove*.22;
	path+=vec3(.10,.087,.048)*smoothstep(.51,.84,grit+.22*bed.r);
	float pockets=smoothstep(.21,.68,texture(earth,p*.044).r+.22*grit);
	float wet = moisture*(.58+.75*pockets) * (1.0-.42*w.y) * (1.0-.32*grit);
	ALBEDO = (soil*w.x + pine*w.y + moss*w.z + path*w.w) * (1.0-.33*wet)*(.87+.23*pockets);
	vec3 carpet=mix(vec3(.027,.041,.013),vec3(.164,.169,.054),bed.r);
	ALBEDO=mix(ALBEDO,carpet,island*(1.-w.w)*.75);
	ALBEDO*=clamp(.53+1.04*bed.r,.48,1.44)*(.83+broad.r*.39);
	float duff_cover=(1.-w.w)*(.46+.54*close_up);
	ALBEDO*=mix(vec3(.71,.64,.51),vec3(1.05,1.01,.89),smoothstep(.16,.84,macro.r))*(.8+.29*mulch);
	ALBEDO=mix(ALBEDO,vec3(.31,.171,.067)*(.6+bed.r),duff_cover*flecks*.69);
	ALBEDO=mix(ALBEDO,vec3(.16,.139,.111)*(.67+grit),gravel*(.17+.58*close_up));
	float grade=(INV_VIEW_MATRIX*vec4(NORMAL,0.)).y;
	float snow=(1.-smoothstep(38.,122.,distance(p,summit)+10.*(island-.5)))*smoothstep(.72,.985,grade);
	ALBEDO*=mix(vec3(1.),season_tint,.48*(1.-w.w));
	snow=max(snow,smoothstep(.72,.99,grade)*smoothstep(.0,.98,snowpack+.28*(island-.5)*snowpack));
	float imprint=0.;
	if(length(VERTEX)<16. && (snow+retained)>.04){
		for(int j=0;j<16;j++){
			if(j>=boot_count){break;}
			vec4 boot=boots[j];
			vec2 off=p-boot.xz;
			vec2 dir=print_axes[j];
			vec2 d=vec2(dot(off,vec2(dir.y,-dir.x)),dot(off,dir))*vec2(13.8,6.2);
			float sole=length(d*vec2(1.-.17*d.y,1.));
			float tread_pattern=.72+.28*smoothstep(.05,.42,abs(fract(d.y*4.6+abs(d.x)*.34)-.5));
			imprint=max(imprint,boot.w*(1.-smoothstep(.72,1.,sole))*tread_pattern*step(abs(ground_height-boot.y),.32));
		}
	}
	float thaw=clamp(snow*(1.-snow)*4.,0.,1.);
	snow=clamp(snow+thaw*(.61*(broad.r-.5)+.55*(bed.g-.36)+.39*(macro.r-.5)-.18*gravel),0.,1.);
	snow*=1.-.71*imprint;
	float mud=retained*(1.-snow)*smoothstep(.31,.87,.46*bed.r+.24*broad.g+.63*w.w+.39*pockets);
	ALBEDO=mix(ALBEDO,vec3(.088,.049,.026)*(.55+loam+.42*grit),mud*.81);
	ALBEDO*=1.-.58*imprint*retained;
	ALBEDO=mix(ALBEDO,vec3(.57,.673,.77)*(.78+.17*grit+.13*fragments.r),snow*(.98-.59*trail_mix));
	float basin=smoothstep(.51,.71,bed.g*.43+broad.r*.38+.19*(1.-bed.b)+.21*track*w.w);
	float film=basin*smoothstep(.11,.91,retained)*(1.-snow)*smoothstep(.996,.99985,grade);
	ALBEDO=mix(ALBEDO,ALBEDO*.56+vec3(.042,.067,.089),film);
	ALBEDO*=1.-.23*retained*track*w.w;
	AO=clamp(.76+bed.b*.68,.69,1.);
	float breeze = sin(dot(p,wind_vec)*2.8 - TIME*length(wind_vec)*2.0);
	ROUGHNESS = clamp(dot(w,vec4(.86,.92,.82,.78))-.38*wet+.03*breeze*w.y,.35,1.0);
	ROUGHNESS=mix(mix(ROUGHNESS-.28*track*w.w*(.23+retained),.91,snow),.082,film);
	ROUGHNESS=mix(ROUGHNESS,.36-.14*imprint,mud*(1.-film));
	SPECULAR=.36+.35*film;
	vec3 n = texture(earth_n,a).rgb*w.x + texture(litter_n,b).rgb*w.y
		+ texture(granite_n,c).rgb*w.z + texture(trail_n,d).rgb*w.w;
	n.xy=mix(n.xy,vec2(.5),.76*film);
	if (rain>.02 && snow<.25 && length(VERTEX)<12.0){
		vec2 drop=p*3.8;
		vec2 id=floor(drop);
		float phase=fract(sin(dot(id,vec2(17.32,93.13)))*3576.7);
		vec2 center=fract(drop)-.5+.26*vec2(phase-.5,fract(phase*16.)-.5);
		float cycle=fract(TIME*1.9+phase);
		float wave=length(center)-cycle*.39;
		float splash=(1.-smoothstep(.0,.044,abs(wave)))*(1.-cycle)*rain;
		ALBEDO+=vec3(.14,.17,.2)*splash*(film+.23*mud);
		n.xy+=center*sin(88.*wave)*(1.-smoothstep(.0,.09,abs(wave)))*(1.-cycle)*rain*wet;
	}
	vec2 pixel=vec2(1./float(textureSize(duff,0).x),0.);
	vec2 relief=bed.bb-vec2(texture(duff,floor_uv+pixel).b,texture(duff,floor_uv+pixel.yx).b);
	n.xy=mix(n.xy,vec2(.5),.28)+relief*vec2(.98,-.98)*close_up*(1.-.62*snow)*(1.-film);
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = normal_scale * (1.0-smoothstep(5.0,36.0,length(VERTEX)));
}
"""

var ground_splat := ShaderMaterial.new()

static func needle_tile() -> Texture2D:
	var random := RandomNumberGenerator.new()
	random.seed=1971
	var tile := Image.create(512,512,false,Image.FORMAT_R8)
	for i in 4400:
		var start := Vector2(random.randf(),random.randf())*512.0
		var axis := Vector2.from_angle(random.randf()*TAU)
		var tint := Color(random.randf_range(.22,1.0),0,0)
		for j in random.randi_range(12,37):
			var point := Vector2i(start+axis*j)
			tile.set_pixel(point.x&511,point.y&511,tint)
	tile.generate_mipmaps()
	return ImageTexture.create_from_image(tile)

func prepare_ground() -> void:
	var shader := Shader.new()
	shader.resource_name="ground_splat.gdshader"
	shader.code=GROUND_SPLAT
	ground_splat.shader=shader
	ground_splat.set_shader_parameter("normal_scale",NORMAL_SCALE)
	ground_splat.set_shader_parameter("needles",needle_tile())
	ground_splat.set_shader_parameter("duff",preload("res://art/Understory.png"))
	ground_splat.set_shader_parameter("earth",preload("res://art/outcrop_Loam_grain.png"))
	ground_splat.set_shader_parameter("earth_n",preload("res://art/outcrop_Loam_relief.png"))
	ground_splat.set_shader_parameter("litter",preload("res://art/field_bark_grain.png"))
	ground_splat.set_shader_parameter("litter_n",preload("res://art/field_bark_relief.png"))
	ground_splat.set_shader_parameter("granite",preload("res://art/field_granite_grain.png"))
	ground_splat.set_shader_parameter("granite_n",preload("res://art/field_granite_relief.png"))
	ground_splat.set_shader_parameter("trail",preload("res://art/supply_Soil_grain.png"))
	ground_splat.set_shader_parameter("trail_n",preload("res://art/supply_Soil_relief.png"))

func _ready():
	environment=Environment.new()
	var e:=environment
	e.background_mode=Environment.BG_SKY
	e.sky=Sky.new()
	sky_mat.shader=preload("res://shaders/ember_sky.gdshader")
	sky_mat.set_shader_parameter("cloud_map",surface_noise(731,.012))
	e.sky.sky_material=sky_mat
	e.sky.radiance_size=Sky.RADIANCE_SIZE_256
	e.sky.process_mode=Sky.PROCESS_MODE_REALTIME
	e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	e.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode=Environment.TONE_MAPPER_ACES
	e.tonemap_exposure=exposure
	e.tonemap_white=6.0
	e.adjustment_enabled=true
	e.adjustment_contrast=contrast
	e.adjustment_saturation=saturation
	var high:=RenderingServer.get_current_rendering_method()=="forward_plus"
	# Başlangıç değeri. Oyun sırasında ayarlar menüsü yönetir.
	e.ssao_enabled=high and occlusion>0.0
	e.ssao_radius=.86
	e.ssao_intensity=occlusion
	e.ssao_power=1.38
	e.ssao_detail=0.45
	e.ssao_light_affect=0.48
	e.glow_enabled=high
	e.glow_intensity=0.62
	e.glow_strength=1.1
	e.glow_bloom=0.015
	e.glow_hdr_threshold=1.35
	e.fog_enabled=true
	e.fog_mode=Environment.FOG_MODE_DEPTH
	e.fog_depth_begin=fog_start
	e.fog_depth_end=137.0
	e.fog_depth_curve=1.09
	e.fog_density=.82
	e.fog_sky_affect=0
	e.fog_sun_scatter=.19
	sun.shadow_enabled=true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_split_1 = 0.10
	sun.directional_shadow_split_2 = 0.25
	sun.directional_shadow_split_3 = 0.55
	sun.directional_shadow_max_distance=shadow_distance
	sun.directional_shadow_blend_splits=true
	sun.shadow_bias = 0.035
	sun.shadow_normal_bias = .47
	sun.shadow_blur=1.55
	sun.light_angular_distance=.48 if high else 0.0
	sun.light_indirect_energy=1.3
	if high:
		e.ssao_sharpness=.8
		e.ssao_horizon=.055
		e.volumetric_fog_density=.009
		e.volumetric_fog_length=63.
		e.volumetric_fog_detail_spread=2.1
		e.volumetric_fog_anisotropy=.62
		e.volumetric_fog_ambient_inject=.31
	soil=make_ground()
	prepare_ground()
	apply(START)

var damp_zone := 0.0
var cave_shade := 0.0
var snow_mix:=0.
var interior:=0.
var mist:=0.

func local_climate(valley, pos: Vector3):
	if not winter_ready:
		for m in leaves:
			m.set_shader_parameter("summit",Vector2(valley.zones.snow.x,valley.zones.snow.z))
		winter_ready=not leaves.is_empty()
	var cave := 1.0-smoothstep(6.,26.,pos.distance_to(valley.zones.cave))
	var falls := 1.0-smoothstep(6.,36.,pos.distance_to(valley.zones.falls))
	var snow:=1.-smoothstep(28.,108.,pos.distance_to(valley.zones.snow))
	var room:Vector3=(pos-valley.zones.facility).abs()
	var inside:=maxf(valley.below(pos),1.-smoothstep(.68,1.04,maxf(room.x/7.,room.z/8.)))
	var fog:=maxf(snow,1.-smoothstep(18.,52.,pos.distance_to(valley.zones.helipad)))
	if absf(snow_mix-snow)+absf(interior-inside)+absf(mist-fog)>.003:
		last_phase=-1.
	snow_mix=snow
	interior=inside
	mist=fog
	var damp:=maxf(snow,maxf(falls,cave))
	if absf(damp_zone-damp)>.005 or absf(cave_shade-cave)>.005: last_phase=-1.
	cave_shade=cave
	damp_zone=damp

func apply(phase: float):
	var lock_sun := phase>=START and phase<START+1.0/1440.0
	var was_locked := last_phase>=START and last_phase<START+1.0/1440.0
	var game=get_node_or_null("../../../NetworkManager")
	var day:int=game.day if game else 1
	var world_seed:int=get_parent().current_seed
	if day==climate_day and world_seed==climate_seed and lock_sun==was_locked and absf(last_phase-phase)<.00023: return
	last_phase=phase
	var a:=phase/DUSK
	var altitude:=39.0*sin(PI*a) if phase<DUSK else -36.0*sin(PI*(phase-DUSK)/(1.0-DUSK))
	var daylight:=smoothstep(-6,8,altitude)
	var amber:=1.0-smoothstep(14.0,42.0,absf(altitude))
	var overcast:=(smoothstep(0.385,0.406,phase)-smoothstep(0.467,0.483,phase))+(smoothstep(0.66,0.69,phase)-smoothstep(0.799,0.823,phase))
	climate(phase,day,world_seed,overcast)
	# V10. Filter low sun by elevation, cloud cover and actual daylight.
	var gold:=smoothstep(-3.,7.,altitude)*(1.-smoothstep(7.,26.,altitude))*(1.-overcast)
	var night:=1.-daylight
	var winter_glare:=snowpack*daylight*(1.-overcast)
	environment.adjustment_contrast=lerpf(1.003,contrast+.035,daylight)-.018*overcast
	environment.adjustment_saturation=saturation*(.94-.092*night-.092*overcast+.045*gold)
	environment.tonemap_exposure=exposure*clampf(float(limits.get("exposure",100.))*.01,.7,1.3)*(1.-.105*winter_glare-.034*daylight)
	sky_mat.set_shader_parameter("gold",gold)
	storm_level=rain_strength
	ground_splat.set_shader_parameter("snowpack",snowpack)
	ground_splat.set_shader_parameter("retained",film_level)
	ground_splat.set_shader_parameter("season_tint",season_color)
	forest_day=daylight
	update_wind(phase,overcast+squall*(.56+winter*.54))
	var moisture := clampf(.22+.23*amber+.32*(1.0-daylight)+.58*film_level,0.0,1.0)
	ground_splat.set_shader_parameter("wind_vec",wind_vec)
	ground_splat.set_shader_parameter("moisture",lerpf(moisture,1.,damp_zone))
	ground_splat.set_shader_parameter("rain",rain_strength if cover<.45 else 0.)
	var azimuth:=fposmod(-17.5+phase*360,360.0)
	if lock_sun:
		sun.rotation_degrees=Vector3(-39.0*sin(PI*START/DUSK),-17.5+START*360,0)
	else:
		sun.rotation_degrees=Vector3(-altitude,azimuth,0)
	sun.light_color=Color("fff3de").lerp(Color("ffb476"),amber).lerp(Color("ff9753"),gold*.52).lerp(Color("dfebf7"),overcast*.72)
	sun.light_energy=smoothstep(-1.5,10.0,altitude)*(1.42+gold*.55)*(1.0-overcast*.84)
	var solar_vector:=sun.basis.z.normalized()
	if outcrop_mat:
		outcrop_mat.set_shader_parameter("snowpack",snowpack)
		outcrop_mat.set_shader_parameter("rain_film",film_level)
	if bark_material:
		bark_material.set_shader_parameter("solar",solar_vector)
		bark_material.set_shader_parameter("wetness",film_level)
	if altitude< -2.0:
		sun.rotation_degrees=Vector3(altitude,azimuth+180,0)
		sun.light_color=Color("aacaf1")
		sun.light_energy=(.20-.125*cos(lunar_angle))*smoothstep(2,17,-altitude)*(1.0-overcast*0.55)
	var e:=environment
	e.ambient_light_color=Color("7995ba").lerp(Color("c9e0f4").lerp(Color("97b1c9"),amber),daylight)
	e.ambient_light_energy=lerpf(.405,1.03,daylight)*(1.-.14*overcast-.055*gold)
	var horizon:=Color("99b5c5").lerp(Color("dac5ab"),gold).lerp(Color("81969b"),overcast)
	var twilight:=1.0-smoothstep(0.0,12.0,absf(altitude))
	var haze:=Color("304961").lerp(horizon,daylight)
	if e.volumetric_fog_enabled:
		e.volumetric_fog_density=(.0035+.010*overcast+.004*twilight+.004*gold+.004*mist)*(1.-.89*interior)*(1.-.68*cave_shade)
		e.volumetric_fog_anisotropy=.53+.17*gold
		sun.light_volumetric_fog_energy=.72+.63*gold
		e.volumetric_fog_albedo=haze.lightened(.14)
	e.fog_light_color=haze.lerp(Color("ff995d"),.13*twilight*(1.0-overcast))
	e.fog_light_energy=lerpf(.33,.74,daylight)
	e.fog_depth_begin=maxf(3.,fog_start*.61-7.*overcast-4.*night-5.*gold)
	e.fog_depth_end=lerpf(125.-48.*overcast-27.*gold-32.*night,54.,damp_zone)
	e.fog_light_color=e.fog_light_color.lerp(Color("76b3bc"),damp_zone*.38)
	e.ambient_light_energy*=(1.-.58*cave_shade)*(1.-.85*interior)
	sun.light_energy*=1.-.96*interior
	e.ambient_light_color=e.ambient_light_color.lerp(Color("79a8be"),interior)
	e.fog_depth_end=lerpf(e.fog_depth_end,34.+19.*snow_mix,mist)
	e.fog_depth_end=lerpf(e.fog_depth_end,28.,haze_mix)
	e.fog_depth_begin=lerpf(e.fog_depth_begin,6.,maxf(haze_mix,mist))
	ambient_base=e.ambient_light_energy
	e.fog_density=lerpf(.73+.07*overcast,.84,mist)*(1.-.85*interior)
	e.fog_depth_curve=1.19-.27*maxf(gold,mist)
	e.fog_sun_scatter=(.095+.18*gold)*(1.-.78*overcast)
	e.fog_depth_begin=minf(e.fog_depth_begin,e.fog_depth_end-1.)
	e.fog_light_color=e.fog_light_color.lerp(Color("c2dbef"),snow_mix*.8)
	sky_mat.set_shader_parameter("sun_dir",solar_vector)
	sky_mat.set_shader_parameter("lit",daylight)
	sky_mat.set_shader_parameter("warm",amber)
	sky_mat.set_shader_parameter("storm",overcast)

const NORMAL_SCALE := 0.85
const RELIEF_STEPS := 12
var relief_cache:={}
var native_scale:=1.
var scale_step:=0
var budget_ready:=false
var recovery_wait:=8.
var since_change:=0.

func apply_scale():
	var view:=get_viewport()
	if not budget_ready:
		native_scale=view.scaling_3d_scale
		budget_ready=true
	var target:=native_scale*(1.-.07*scale_step) if automatic and forward_plus else native_scale
	if not is_equal_approx(view.scaling_3d_scale,target): view.scaling_3d_scale=target

func _exit_tree():
	relief_cache.clear()
	if budget_ready and scale_step>0: get_viewport().scaling_3d_scale=native_scale
var relief_tick := 0.0
const TARGET_MS:=1000./60.
var frame_ms:=TARGET_MS
var pressure:=0
var overload:=0.
var slack:=0.
var hold:=3.
var ceiling:=2
var want_ssao:=false
var forward_plus:=false

var limits:={}
var automatic:=true
var dim_glare:=false
var particle_level:=2
var fog_level:=2
var atlas_size:=0

func profile(quality:int,ssao:bool,high:bool,preferences:Dictionary={}):
	ceiling=clampi(quality,0,3)
	limits=preferences.duplicate()
	forward_plus=high and RenderingServer.get_current_rendering_method()=="forward_plus"
	want_ssao=ssao and forward_plus
	automatic=limits.get("dynamic",true)
	dim_glare=limits.get("dim",false)
	pressure=mini(pressure,ceiling) if automatic else 0
	if not automatic or not forward_plus: scale_step=0
	recovery_wait=8.
	since_change=0.
	apply_scale()
	overload=0.
	slack=0.
	hold=3.
	apply_budget()

func _limit(key:String)->int:
	return clampi(int(limits.get(key,ceiling)),0,maxi(0,ceiling-pressure))

func apply_budget():
	var level:=_limit("shadows")
	var detail:=_limit("lod")
	var reflect:=_limit("reflection")
	var aa:=_limit("aa")
	particle_level=_limit("particles")
	fog_level=_limit("fog")
	sun.shadow_enabled=level>0
	sun.directional_shadow_max_distance=[24.,48.,shadow_distance,104.][level]
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if level>=2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.light_angular_distance=.48 if level>=2 and forward_plus else 0.
	var size:=4096 if level>=2 and forward_plus else 2048
	if size!=atlas_size:
		atlas_size=size
		RenderingServer.directional_shadow_atlas_set_size(size,true)
	var view:=get_viewport()
	view.mesh_lod_threshold=[3.8,2.25,1.,.65][detail]
	view.use_taa=forward_plus and aa==3
	view.screen_space_aa=Viewport.SCREEN_SPACE_AA_FXAA if forward_plus and aa==1 else Viewport.SCREEN_SPACE_AA_DISABLED
	view.msaa_3d=(Viewport.MSAA_2X if aa==2 else Viewport.MSAA_DISABLED) if forward_plus else [Viewport.MSAA_DISABLED,Viewport.MSAA_2X,Viewport.MSAA_4X,Viewport.MSAA_8X][aa]
	environment.tonemap_exposure=exposure*clampf(float(limits.get("exposure",100.))*.01,.7,1.3)
	environment.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED if reflect==0 else Environment.REFLECTION_SOURCE_SKY
	environment.ssr_enabled=forward_plus and reflect>=2
	environment.ssr_max_steps=64 if reflect==3 else 32
	environment.volumetric_fog_enabled=fog_level>=2 and forward_plus
	environment.volumetric_fog_length=79. if fog_level==3 else 56.
	environment.ssao_enabled=want_ssao and pressure==0
	environment.ssil_enabled=forward_plus and limits.get("ssil",false) and pressure==0
	environment.glow_enabled=forward_plus and ceiling>pressure and not dim_glare
	if drift_leaves: drift_leaves.amount=[6,14,26,38][particle_level]
	get_parent().set_local_shadows(level>0)
	get_parent().set_lod_quality(detail)
	last_phase=-1.

func frame_budget(dt:float):
	if not automatic or dt<=0. or dt>.25: return
	frame_ms=lerpf(frame_ms,dt*1000.,1.-exp(-dt*3.))
	hold=maxf(0.,hold-dt)
	if hold>0.: return
	var target:=maxf(TARGET_MS,1000./maxi(1,Engine.max_fps)) if Engine.max_fps>0 else TARGET_MS
	since_change+=dt
	overload=maxf(0.,overload+dt*(1. if frame_ms>target*1.13 else -1.75))
	slack=slack+dt if frame_ms<target*1.035 else 0.
	var old:=pressure
	if overload>=(.68 if frame_ms>target*1.55 else 1.45):
		if forward_plus and scale_step<2 and native_scale>.78: scale_step+=1
		elif pressure<ceiling: pressure+=1
		else: return
		if since_change<3.2: recovery_wait=minf(32.,recovery_wait*1.55)
	elif slack>=recovery_wait and (pressure>0 or scale_step>0):
		if pressure>0: pressure-=1
		else: scale_step-=1
		if since_change>22.: recovery_wait=8.
	else: return
	hold=2.6
	since_change=0.
	overload=0.
	slack=0.
	apply_scale()
	if old!=pressure: apply_budget()

static func register_relief(part: MeshInstance3D) -> void:
	var surfaces := {}
	for i in part.mesh.get_surface_count():
		var mat := part.get_surface_override_material(i) as StandardMaterial3D
		if mat and mat.normal_enabled and mat.normal_texture: surfaces[i]=mat
	if surfaces.is_empty(): return
	part.set_meta(&"relief_sources",surfaces)
	part.add_to_group(&"distance_relief")

var winter_ready:=false
var snowfall:CPUParticles3D
var vapor:CPUParticles3D
var exhale:=0.
var exertion:=0.

func winter_particles(breath:bool)->CPUParticles3D:
	var fx:=CPUParticles3D.new()
	fx.name="Breath" if breath else "Snowfall"
	fx.emitting=false
	fx.local_coords=false
	fx.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fx.amount=12 if breath else 480
	fx.lifetime=.94 if breath else 4.2
	fx.one_shot=breath
	fx.explosiveness=.78 if breath else 0.
	fx.preprocess=0. if breath else 2.7
	fx.spread=18. if breath else 24.
	fx.initial_velocity_min=.45 if breath else 1.35
	fx.initial_velocity_max=.8 if breath else 2.35
	fx.scale_amount_min=.46
	fx.scale_amount_max=1.2
	if breath:
		fx.scale_amount_curve=Curve.new()
		fx.scale_amount_curve.add_point(Vector2(0,.12))
		fx.scale_amount_curve.add_point(Vector2(1,1))
	else:
		fx.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX
		fx.emission_box_extents=Vector3(10,.5,10)
		fx.direction=Vector3.DOWN
	var ramp:=Gradient.new()
	ramp.offsets=PackedFloat32Array([0.,.21,.67,1.])
	var tint:=Color(.8,.91,1.,.17 if breath else .84)
	ramp.colors=PackedColorArray([Color.TRANSPARENT,tint,tint*Color(1,1,1,.52),Color.TRANSPARENT])
	fx.color_ramp=ramp
	var tex:=GradientTexture2D.new()
	tex.width=32
	tex.height=32
	tex.fill=GradientTexture2D.FILL_RADIAL
	tex.fill_from=Vector2(.5,.5)
	tex.fill_to=Vector2(1.,.5)
	tex.gradient=Gradient.new()
	tex.gradient.colors=PackedColorArray([Color.WHITE,Color(1,1,1,0)])
	var mat:=StandardMaterial3D.new()
	mat.albedo_texture=tex
	mat.vertex_color_use_as_albedo=true
	mat.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale=true
	if breath:
		mat.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
		mat.albedo_color=Color(.68,.79,.84,.56)
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	var quad:=QuadMesh.new()
	quad.size=Vector2(.32,.21) if breath else Vector2(.048,.062)
	quad.material=mat
	fx.mesh=quad
	add_child(fx)
	return fx

func winter_weather(dt:float):
	var camera:=get_viewport().get_camera_3d()
	var flakes:=maxf(snow_mix,winter*maxf(.18,squall)*(1.-rain_strength))
	if not camera or maxf(flakes,winter)<.05 or maxf(cover,interior)>.45:
		if snowfall:
			snowfall.emitting=false
			snowfall.hide()
			vapor.emitting=false
			vapor.hide()
		return
	if not snowfall:
		snowfall=winter_particles(false)
		vapor=winter_particles(true)
	var drift:=Vector3(wind_vec.x,0,wind_vec.y)
	var eye:=camera.global_position
	var ahead:=-camera.global_basis.z
	snowfall.global_position=eye+Vector3.UP*5.-drift*2.+Vector3(ahead.x,0,ahead.z)*4.
	snowfall.gravity=Vector3.DOWN*.26+drift*(.42+.3*gust_amp+.7*squall)
	var count:int=[100,260,520,720][particle_level]
	if snowfall.amount!=count: snowfall.amount=count
	snowfall.color=Color(1,1,1,flakes)
	if flakes<.05:
		snowfall.hide()
		snowfall.emitting=false
	elif not snowfall.visible or not snowfall.emitting:
		snowfall.show()
		snowfall.emitting=true
		snowfall.restart()
	exhale-=dt
	if exhale<=0. and maxf(snow_mix,winter)>.32:
		exhale=lerpf(3.24,1.26,exertion)
		vapor.color=Color(1,1,1,.61+.39*exertion)
		vapor.initial_velocity_max=.82+.59*exertion
		vapor.initial_velocity_min=.41+.31*exertion
		vapor.show()
		vapor.global_position=eye+ahead*.41-camera.global_basis.y*.163
		vapor.direction=ahead
		vapor.gravity=Vector3.UP*.24+drift*.21
		vapor.restart()

func _process(delta: float) -> void:
	if flash_left>0.:
		flash_left=maxf(0.,flash_left-delta)
		var flash:=(smoothstep(.16,.27,flash_left)+.47*sin(PI*clampf(flash_left/.13,0.,1.)))*(1.-cover)
		if dim_glare: flash*=.12
		environment.ambient_light_energy=ambient_base+flash*1.6
		sky_mat.set_shader_parameter("flash",flash)
	field_update(delta)
	winter_weather(delta)
	if DisplayServer.get_name()!="headless" and get_viewport()==get_tree().root:
		frame_budget(delta)
	relief_tick-=delta
	if relief_tick>0.0: return
	relief_tick=.08+.055*pressure
	var camera := get_viewport().get_camera_3d()
	if not camera: return
	var eye := camera.global_position
	for part: MeshInstance3D in get_tree().get_nodes_in_group(&"distance_relief"):
		if part.get_viewport()!=get_viewport(): continue
		var d2:=eye.distance_squared_to(part.global_position)
		var limit:=part.visibility_range_end+4.
		if d2>limit*limit: continue
		var meters:=sqrt(d2)
		var level := roundi(RELIEF_STEPS*smoothstep(3.0,27.0,meters))
		if part.get_meta(&"relief_level",0)==level: continue
		part.set_meta(&"relief_level",level)
		var surfaces: Dictionary = part.get_meta(&"relief_sources")
		for i in surfaces:
			var base: StandardMaterial3D = surfaces[i]
			if level==0:
				part.set_surface_override_material(i,base)
				continue
			var key := [base,level]
			if not relief_cache.has(key):
				var variant := base.duplicate() as StandardMaterial3D
				variant.normal_scale=base.normal_scale*(1.0-float(level)/RELIEF_STEPS)
				variant.normal_enabled=level<RELIEF_STEPS
				if relief_cache.size()>=192: relief_cache.erase(relief_cache.keys()[0])
				relief_cache[key]=variant
			part.set_surface_override_material(i,relief_cache[key])

static func apply_pbr_defaults(mat: StandardMaterial3D, kind: String) -> void:
	match kind:
		"stone", "soil":
			mat.metallic = 0.0
			mat.roughness = 0.86
		"metal", "hardware":
			mat.metallic = 0.88
			mat.roughness = 0.28
		"wood":
			mat.metallic = 0.0
			mat.roughness = 0.78
	if mat.normal_texture:
		mat.normal_enabled = true
		mat.normal_scale = NORMAL_SCALE

static func surface_noise(seed_value: int, frequency: float, normal:=false) -> NoiseTexture2D:
	var n:=FastNoiseLite.new()
	n.seed=seed_value
	n.noise_type=FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency=frequency
	n.fractal_type=FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves=5
	n.fractal_gain=0.51
	var tex:=NoiseTexture2D.new()
	tex.width=512
	tex.height=512
	tex.seamless=true
	tex.generate_mipmaps=true
	tex.as_normal_map=normal
	tex.bump_strength=2.1
	tex.noise=n
	return tex

static func make_ground() -> StandardMaterial3D:
	var mat:=StandardMaterial3D.new()
	var albedo:=surface_noise(406,0.013)
	var ramp:=Gradient.new()
	ramp.offsets=PackedFloat32Array([0.0,0.32,0.5,0.68,1.0])
	ramp.colors=PackedColorArray([Color("53482b"),Color("69643a"),Color("758044"),Color("62763e"),Color("3c5e30")])
	albedo.color_ramp=ramp
	mat.albedo_texture=albedo
	mat.uv1_scale=Vector3(28,28,28)
	mat.normal_texture=surface_noise(741,0.15,true)
	apply_pbr_defaults(mat,"soil")
	mat.normal_scale *= 0.46
	var rough:=surface_noise(741,0.15)
	var gray:=Gradient.new()
	gray.colors=PackedColorArray([Color(0.61,0.61,0.61),Color.WHITE])
	rough.color_ramp=gray
	mat.roughness_texture=rough
	# İnce çimen ve toprak tanelerini ayrı ölçekte örnekle.
	var grit:=surface_noise(122,0.061)
	var tint:=Gradient.new()
	tint.colors=PackedColorArray([Color("40351d75"),Color("c9b75b4b")])
	grit.color_ramp=tint
	mat.detail_enabled=true
	mat.detail_uv_layer=BaseMaterial3D.DETAIL_UV_2
	mat.detail_albedo=grit
	mat.uv2_scale=Vector3(107,107,107)
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return mat

# Visual-only interaction budget, scoped to this world and viewport.
var bark_material:ShaderMaterial
var contacts:Array=[]
var traces:={}
var storm_level:=0.
var film_level:=0.
var light_sheet:MeshInstance3D
var drift_leaves:CPUParticles3D
var cover:=0.
var forest_day:=0.

var footprints:=PackedVector4Array()
const SLOTS:=12

var boots:=PackedVector4Array()
var print_axes:=PackedVector2Array()
var step_side:={}
var last_step:={}
func mark_snow(dt:float):
	for index in range(boots.size()-1,-1,-1):
		var stamp:=boots[index]
		stamp.w-=dt*(.054+.19*squall)
		if stamp.w<=0.:
			boots.remove_at(index)
			print_axes.remove_at(index)
		else: boots[index]=stamp
	var tracked:={}
	for body in contacts:
		if not body is CharacterBody3D or not body.is_on_floor(): continue
		var pos:Vector3=body.global_position
		var key:int=body.get_instance_id()
		var prev:Vector3=last_step.get(key,pos)
		tracked[key]=prev
		if pos.distance_squared_to(prev)<.31: continue
		tracked[key]=pos
		if maxf(snow_mix,maxf(snowpack,film_level))<.04: continue
		var dir:=Vector2(pos.x-prev.x,pos.z-prev.z)
		if dir.length_squared()>6. or dir.is_zero_approx(): continue
		dir=dir.normalized()
		var side:float=-step_side.get(key,1.)
		step_side[key]=side
		if boots.size()>=16:
			boots.remove_at(0)
			print_axes.remove_at(0)
		boots.append(Vector4(pos.x+.097*side*dir.y,pos.y,pos.z-.097*side*dir.x,1.))
		print_axes.append(dir)
	for id in step_side.keys():
		if not tracked.has(id): step_side.erase(id)
	last_step=tracked
	ground_splat.set_shader_parameter("boot_count",boots.size())
	if not boots.is_empty():
		var axes:=print_axes.duplicate()
		axes.resize(16)
		ground_splat.set_shader_parameter("print_axes",axes)
		var data:=boots.duplicate()
		data.resize(16)
		ground_splat.set_shader_parameter("boots",data)

func ground_contacts(points:Array,dt:float):
	for id in traces.keys():
		var old:Vector4=traces[id]
		old.w=maxf(0.,old.w-dt*1.19)
		if old.w<=0.: traces.erase(id)
		else: traces[id]=old
	for point in points:
		var key:=Vector2i(roundi(point.x*2.),roundi(point.z*2.))
		if not traces.has(key) and traces.size()>=SLOTS: traces.erase(traces.keys()[0])
		traces.erase(key)
		traces[key]=Vector4(point.x,point.y,point.z,1.)
	footprints.resize(SLOTS)
	footprints.fill(Vector4.ZERO)
	var i:=0
	for item in traces.values():
		footprints[i]=item
		i+=1
	if not leaves.is_empty():
		leaves[0].set_shader_parameter("touch",footprints)
		leaves[0].set_shader_parameter("active_count",i)

func settle(dt:float):
	var target:=rain_film if climate_seed>=0 else storm_level
	film_level=move_toward(film_level,target,dt*(.32 if target>film_level else .016))
	ground_splat.set_shader_parameter("retained",film_level)

func field_update(dt:float):
	var forest=get_parent()
	var g=forest.get_node_or_null("../../NetworkManager")
	if not g or not g.running or not forest.stream: return
	settle(dt)
	var p=g.session.get_local_player()
	if not p: return
	var speed:=Vector2(p.velocity.x,p.velocity.z).length()
	exertion=move_toward(exertion,smoothstep(.3,7.,speed),dt*(.64 if speed>2. else .17))
	contacts.clear()
	var pts:=[]
	for group in [g.players,g.enemies,g.wildlife]:
		for a in group.get_children():
			if not a is Node3D or a.global_position.distance_squared_to(p.global_position)>35.*35.: continue
			if group==g.wildlife and not g.wildlife.animals.has(str(a.name)): continue
			contacts.append(a)
			if pts.size()<8: pts.append(a.global_position)
	ground_contacts(pts,dt)
	mark_snow(dt)
	var room:Vector3=(p.position-forest.valley.lodge).abs()
	cover=maxf(interior,maxf(cave_shade,1.-smoothstep(.86,1.18,maxf(room.x/4.,room.z/3.))))
	var local_stats=g.stats.get(multiplayer.get_unique_id(),{})
	if local_stats.get("roofed",false) or local_stats.get("sheltered",false): cover=1.
	for tent in g.tents.get_children():
		var offset:Vector3=tent.to_local(p.global_position)
		if absf(offset.x)<1. and absf(offset.z)<1.25 and absf(offset.y)<1.5:
			cover=1.
			break
	for zone in ["mine","village"]:
		var rel:Vector3=p.position-forest.valley.zones[zone]
		if zone=="village" and absf(rel.y)<3.4:
			for center in [Vector3(0,0,-7),Vector3(-10,0,1),Vector3(10,0,-1)]:
				var delta_room:Vector3=(rel-center).abs()
				if delta_room.x<4. and delta_room.z<3.: cover=1.
		if zone=="mine" and absf(rel.x)<4. and rel.z<2. and rel.z> -22.: cover=1.
	ground_splat.set_shader_parameter("rain",rain_strength if cover<.45 else 0.)
	var sites=forest.stream.sites
	if sites.active_zones.has("falls"):
		var sheet=sites.active_zones.falls.get_node_or_null("Cascade")
		if sheet: sheet.material_override.set_shader_parameter("rain",storm_level)
	if DisplayServer.get_name()=="headless": return
	if not light_sheet: build_air()
	var cam:Camera3D=p.camera
	var eye:=cam.global_position
	var toward:=sun.global_basis.z
	var strength:=forest_day*(1.-cover)*(1.-snow_mix*.85)
	var facing:float=-cam.global_basis.z.dot(toward)
	var mat:ShaderMaterial=light_sheet.material_override
	var low:=1.-smoothstep(.08,.52,absf(toward.y))
	var cloud:float=sky_mat.get_shader_parameter("storm")
	var amount:=smoothstep(.53,.93,facing)*strength*(1.-cloud)*smoothstep(.02,.18,toward.y)
	var bank:=clampf(.66*haze_mix+.5*mist+.44*damp_zone+.37*low,0.,1.)
	var air:=clampf(1.-cover,0.,1.)*(.36+.64*forest_day)
	light_sheet.visible=fog_level>0 and air>.008
	if light_sheet.visible:
		mat.set_shader_parameter("daylight",forest_day)
		mat.set_shader_parameter("low_sun",low)
		_air_uniforms(mat,cam,eye,toward,facing,amount,air*(.72+1.74*bank),forest)
	drift_leaves.visible=strength>.19 and particle_level>0
	drift_leaves.emitting=drift_leaves.visible
	if not drift_leaves.visible: return
	drift_leaves.global_position=eye-cam.global_basis.z*4.+Vector3.UP*3.2
	drift_leaves.gravity=Vector3(wind_vec.x,-.49,wind_vec.y)*.65

func _air_uniforms(mat:ShaderMaterial,cam:Camera3D,eye:Vector3,toward:Vector3,facing:float,amount:float,strength:float,forest):
	var level:=fog_level
	var compat:=not forward_plus
	if facing>.4:
		mat.set_shader_parameter("sun_uv",cam.unproject_position(eye+toward*60.)/get_viewport().get_visible_rect().size)
	mat.set_shader_parameter("taps",([4,7,10,12] if compat else [4,8,12,16])[level])
	mat.set_shader_parameter("beam",amount*(.49 if compat else .36)*(.2 if dim_glare else 1.))
	mat.set_shader_parameter("mist",strength*(.048+.039*storm_level)*(1. if compat else .78))
	mat.set_shader_parameter("ground_y",forest.valley.height(eye))
	mat.set_shader_parameter("wind",wind_vec)

func build_air():
	light_sheet=MeshInstance3D.new()
	light_sheet.name="CanopyLight"
	var quad:=QuadMesh.new()
	quad.size=Vector2(2.,2.)
	light_sheet.mesh=quad
	var m:=ShaderMaterial.new()
	m.shader=preload("res://shaders/lowlight.gdshader")
	m.set_shader_parameter("vapor",preload("res://art/outcrop_Loam_grain.png"))
	m.render_priority=60
	light_sheet.material_override=m
	light_sheet.custom_aabb=AABB(Vector3.ONE*-3200.,Vector3.ONE*6400.)
	light_sheet.ignore_occlusion_culling=true
	light_sheet.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(light_sheet)
	drift_leaves=CPUParticles3D.new()
	drift_leaves.name="WindLitter"
	drift_leaves.amount=[6,14,26,38][particle_level]
	drift_leaves.lifetime=4.6
	drift_leaves.local_coords=false
	drift_leaves.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX
	drift_leaves.emission_box_extents=Vector3(9,1.7,8)
	drift_leaves.direction=Vector3(.35,-1.,0)
	drift_leaves.initial_velocity_min=.55
	drift_leaves.initial_velocity_max=1.18
	drift_leaves.angular_velocity_min=-220
	drift_leaves.angular_velocity_max=220
	drift_leaves.scale_amount_min=.105
	drift_leaves.scale_amount_max=.35
	drift_leaves.mesh=preload("res://scripts/salvage.gd").geometry("Litter")
	drift_leaves.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(drift_leaves)
