shader_type spatial;
render_mode cull_disabled;
uniform sampler2D grain : repeat_enable;
uniform float rain;
void vertex(){
	float a=UV.y;
	VERTEX.z+=a*a*1.8-1.9*pow(1.-a,9.)+.063*sin(7.*UV.x+TIME*4.)*a;
}
void fragment(){
	float t=TIME;
	float down=sqrt(.042+UV.y);
	float a=texture(grain,vec2(UV.x*2.,down*.67-t*.63)).r;
	float b=texture(grain,vec2(UV.x*4.,down*.71-t*.88)).r;
	float threads=texture(grain,vec2(UV.x*8.+.01*sin(t*3.),down*.37-t*.76)).r;
	float flow=smoothstep(.28,.71,.43*a+.35*b+.22*threads+.08*rain);
	float base=smoothstep(.74,.99,UV.y+.18*(b-.4));
	ALBEDO=mix(vec3(.046,.159,.176),vec3(.69,.84,.88),min(1.,flow+base*.48));
	ROUGHNESS=.16+.45*flow;
	ALPHA=(.55+.44*flow)*smoothstep(.0,.12,min(UV.x,1.-UV.x)+.15*(b-.5));
}
