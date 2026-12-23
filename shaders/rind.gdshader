shader_type spatial;
render_mode cull_disabled;
uniform sampler2D plates:source_color,repeat_enable,filter_linear_mipmap;
uniform sampler2D lichen:repeat_enable,filter_linear_mipmap;
uniform vec3 solar;
uniform float wetness;
varying vec3 outward;
varying vec3 point;
void vertex(){
	outward=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	vec2 grain=UV*vec2(1.75,1.09);
	vec3 wood=texture(plates,grain).rgb;
	float wrinkle=texture(plates,grain*vec2(3.4,1.8)+.18).r;
	float ridge=clamp(.26+1.29*wood.r+.33*wrinkle,.1,1.);
	vec3 moss=texture(lichen,point.xy*.76+point.zy*.39).rgb;
	float shade=.67+.33*smoothstep(-.15,.65,-dot(outward,vec3(.8,.0,.6)));
	float bloom=shade*smoothstep(.42,.81,moss.g*.56+moss.r*.41+.36*COLOR.g+.12*wrinkle);
	float depth=smoothstep(.0,.87,COLOR.r);
	vec3 timber=mix(wood,vec3(dot(wood,vec3(.34,.49,.17))),.34)*vec3(.61,.46,.33);
	ALBEDO=mix(timber*(.38+.78*depth)*(.76+.45*ridge),vec3(.041,.056,.016)*(.45+moss.r*1.26),bloom);
	ALBEDO*=1.-.33*wetness-.21*COLOR.g;
	vec3 dx=dFdx(VERTEX), dy=dFdy(VERTEX);
	vec3 a=cross(dy,NORMAL), b=cross(NORMAL,dx);
	float det=dot(dx,a);
	vec3 grad=dFdx(ridge)*a+dFdy(ridge)*b;
	NORMAL=normalize(NORMAL-.00085*sign(det)*grad/max(abs(det),.0000001));
	EMISSION=ALBEDO*.024; AO=.28+.72*depth;
	ROUGHNESS=.94-.25*wetness; SPECULAR=.24;
}
