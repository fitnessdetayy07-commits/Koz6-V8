shader_type canvas_item;
uniform float damage;
uniform float bleeding;
uniform float chill;
uniform float low_health;
void fragment(){
	float edge=smoothstep(0.24,0.69,length(UV-vec2(0.5)));
	float pulse=smoothstep(-.6,1.,sin(TIME*5.));
	float wound=smoothstep(0.,1.,bleeding)*(.28+.2*pulse);
	float red=max(smoothstep(0.,1.,damage),max(wound,low_health*(.6+.24*pulse)));
	float blue=.82*smoothstep(0.,1.,chill);
	float warmth=smoothstep(0.,1.,red/max(.001,red+blue));
	vec3 tint=mix(vec3(.12,.52,1.),vec3(.9,.026,.012),warmth);
	COLOR=vec4(tint,edge*(red+blue-red*blue));
}
