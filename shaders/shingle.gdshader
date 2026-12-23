shader_type spatial;
uniform sampler2D chips: repeat_enable,filter_linear_mipmap;
uniform sampler2D soil: repeat_enable,filter_linear_mipmap;
varying vec2 pos;
varying float rim;
void vertex(){
	pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;
	rim=length(VERTEX.xz);
}
void fragment(){
	vec3 sample_a=texture(soil,pos*.43).rgb;
	float detail=texture(chips,pos*1.23).r;
	float dark=1.-smoothstep(.8,.96,rim+.09*(sample_a.g-.5));
	ALBEDO=mix(vec3(.114,.123,.078),vec3(.27,.194,.122),detail)*(.07+sample_a.r)*(.94-.61*dark);
	ROUGHNESS=.81-.36*dark;
	AO=.62+.34*detail;
	NORMAL_MAP=vec3(.5+(sample_a.b-.48)*.35,.5+(detail-.5)*.35,1.);
}
