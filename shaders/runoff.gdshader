shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
uniform sampler2D grain:repeat_enable,filter_linear_mipmap;
uniform vec2 radii;
uniform vec2 flow;
uniform float rain;
uniform float spray;
uniform vec4 rings[4];
varying vec2 pos;
void vertex(){
	pos=VERTEX.xz*radii;
	float travel=dot(pos,flow);
	VERTEX.y+=.008*sin(travel*6.-TIME*2.1)+.004*sin(pos.x*9.+TIME*2.);
}
float noise_at(vec2 p){return texture(grain,p).r;}
void fragment(){
	vec2 p=pos;
	vec2 drift=p-flow*TIME*(.22+.39*spray);
	vec2 q=vec2(dot(drift,flow),dot(drift,vec2(-flow.y,flow.x)));
	float wave=sin(q.x*9.+sin(q.y*4.2)*.72);
	float n=noise_at(q*vec2(.36,.079));
	float detail=noise_at(mat2(vec2(.8,.6),vec2(-.6,.8))*p*.54+TIME*.092);
	float edge=length(p/radii);
	float shallows=smoothstep(.53,1.03,edge+.14*(n-.5));
	float surge=length((p+vec2(0.,1.))*vec2(.59,1.));
	float white=spray*(1.-smoothstep(.28,2.15,surge+.13*sin(13.*surge-TIME*5.)+.48*(detail-.5)));
	float lace=smoothstep(.932,.998,edge+.045*wave+.12*(n-.55));
	float foam=clamp((white+.69*lace)*smoothstep(.18,.68,detail*.65+n*.54),0.,1.);
	vec2 slope=vec2(n-.49,detail-.52)*(.29+.22*rain)+.045*wave*flow;
	float crest=0.;
	for(int i=0;i<4;i++){
		vec2 d=p-rings[i].xy;
		float r=length(d);
		float front=r-rings[i].z*1.33;
		float amp=rings[i].w*exp(-14.*front*front);
		slope+=d/max(.03,r)*(.22*amp*sin(front*29.));
		crest+=amp*smoothstep(.62,1.,cos(front*29.));
	}
	vec2 cell=p*2.9;
	float age=fract(TIME*1.56+fract(sin(dot(floor(cell),vec2(27.1,41.3)))*189.7));
	vec2 radial=fract(cell)-.5;
	float ripple=length(radial)-age*.49;
	float drop=rain*(1.-age)*exp(-490.*ripple*ripple);
	slope+=radial*.58*drop;
	vec3 normal=normalize(vec3(slope.x,1.,slope.y));
	NORMAL=normalize(mat3(VIEW_MATRIX)*normal);
	float fres=pow(1.-clamp(dot(VIEW,NORMAL),0.,1.),4.);
	vec3 bed=mix(vec3(.008,.081,.089),vec3(.098,.213,.167)*(.68+.64*detail),shallows);
	ALBEDO=mix(bed,vec3(.16,.245,.27),fres*.41);
	ALBEDO=mix(ALBEDO,vec3(.64,.795,.77),clamp(foam+.65*crest+.31*drop,0.,1.));
	ROUGHNESS=.218+.45*foam+.13*rain;
	SPECULAR=.38;
}
