shader_type spatial;
render_mode diffuse_burley;
uniform sampler2D lichen : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D slate : hint_normal,repeat_enable,filter_linear_mipmap;
uniform sampler2D duff : repeat_enable,filter_linear_mipmap;
uniform float snowpack;
uniform float rain_film;
uniform vec2 summit=vec2(9999.);
instance uniform int mineral=0;
varying vec3 local;
varying vec3 pos;
varying float slope;

void vertex(){
	// Flare the bottom into the existing scree without changing the summit.
	float foot=1.-smoothstep(.04,.53,VERTEX.y);
	VERTEX.xz*=1.+.15*foot;
	VERTEX.y-=.115*foot;
	local=VERTEX;
	slope=(MODEL_NORMAL_MATRIX*NORMAL).y;
	pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	float near_weight=1.-smoothstep(6.,26.,length(VERTEX));
	vec3 stone=texture(lichen,UV).rgb;
	vec2 plane=vec2(.73*pos.x+.58*pos.z,pos.y-.39*pos.x+.18*pos.z);
	vec3 drift=texture(duff,plane*.31).rgb;
	vec3 fine=texture(duff,plane*1.13).rgb;
	float grains=dot(stone,vec3(.27,.58,.15));
	float band=sin(plane.y*17.+6.*drift.b+fine.r*1.3);
	float seam=smoothstep(.68,.92,band+.4*drift.g-.19*grains);
	float soil=1.-smoothstep(.02,.44,local.y-.16*drift.r);
	float silt=smoothstep(.26,.7,drift.r+.22*drift.g);
	vec3 base=mix(stone,vec3(grains),.43)*mix(vec3(.64,.70,.74),vec3(.99,.86,.72),silt);
	base*=.73+.27*fine.r+.18*seam;
	float rain=rain_film*(1.-.5*grains);
	float crust=smoothstep(.34,.65,drift.g*.66+fine.g*.27+.24*slope+.22*soil+.19*grains);
	float ore=smoothstep(.22,.68,.55*seam+.51*silt+.26*grains-.11*fine.r);
	float metal=0.;
	if(mineral==1){
		base=mix(base,vec3(.35,.11,.041)*(.46+grains),.16+.72*ore);
		metal=.17+.61*ore;
	}else if(mineral==2){
		base=mix(base,vec3(.014,.018,.021)+stone*.057,.77+.21*ore);
	}else if(mineral==3){
		base=mix(base,vec3(.71,.48,.061)*(.36+grains),.1+.79*ore);
	}
	base=mix(base,vec3(.065,.078,.026)*(.36+fine.r+grains),crust*(mineral==0?.6:.19));
	base=mix(base,base*vec3(.49,.38,.24),soil);
	float frost=max(snowpack,1.-smoothstep(38.,116.,distance(pos.xz,summit)));
	float ice=smoothstep(.37,.93,frost*.74+.65*slope+.37*(drift.r-.5))*smoothstep(.05,.49,frost)*smoothstep(.04,.57,slope);
	ALBEDO=mix(base*(1.-.31*rain),vec3(.59,.68,.75)*(.83+.25*drift.r),ice)*COLOR.rgb;
	ROUGHNESS=mix(.89-.29*rain-.22*metal,.94,ice);
	METALLIC=metal*(1.-ice)*(1.-crust);
	AO=clamp(.47+.58*COLOR.r-.21*soil,.23,1.);
	NORMAL_MAP=texture(slate,UV).rgb;
	NORMAL_MAP_DEPTH=near_weight*(.64-.32*ice);
}
