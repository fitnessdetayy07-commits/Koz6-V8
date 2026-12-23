shader_type spatial;
render_mode cull_disabled;
uniform sampler2D canvas : repeat_enable,filter_linear_mipmap;
uniform vec4 dye : source_color;
uniform float strength=1.0;
void vertex(){
	float t=UV.x;
	float phase=TIME*3.8+MODEL_MATRIX[3].x*.94-t*6.;
	float wave=sin(phase+.95*sin(phase*.64))+sin(phase*2.11-UV.y*1.3)*.35;
	VERTEX.z+=strength*(.035+.112*t)*t*wave;
	VERTEX.y+=strength*t*(.044*cos(phase)-.086*t);
	VERTEX.x-=t*t*.047*wave*wave;
	NORMAL=normalize(vec3(cos(phase)*.67*t,.13*t*wave,1.));
}
void fragment(){
	float warp=texture(canvas,UV*vec2(2.,.74)).r;
	float cut=.92+.07*sin(39.*UV.y)+.055*sin(91.*UV.y)+.14*(warp-.5);
	if(UV.x>cut || (UV.x>.53 && abs(UV.y-.41)<.09*(UV.x-.53))) discard;
	float band=step(.72,fract(3.*UV.x+.39*UV.y));
	ALBEDO=mix(dye.rgb,vec3(.78,.65,.39),band*.83)*(.32+.91*warp);
	ROUGHNESS=.86;
	BACKLIGHT=ALBEDO*.25;
}
