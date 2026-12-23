shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
uniform float seed = 0.0;
uniform vec2 wind_vec = vec2(0.0);
uniform float gust_amp : hint_range(0.0, 1.0) = 0.0;
void vertex() {
	float t = TIME * 4.6 + seed;
	float h = 1.0 - UV.y;
	VERTEX.x += h*h*(0.094*sin(t*1.47+3.8*h)+.053*cos(t*2.6+6.0*h));
	VERTEX.z += h*h*.095*cos(t+4.3*h);
	float sway = .092 + gust_amp*(.055 + .025*sin(t+2.0*h));
	VERTEX.xz += wind_vec * h*h * sway;
	VERTEX.y += h*(.10*sin(1.7*t)+.045*cos(t*3.2));
}
void fragment() {
	float h=1.0-UV.y;
	float t=TIME*6.2+seed;
	float f=sin(UV.x*18.84956+sin(h*8.0-t)+t*.31)*.09+sin(UV.x*43.982-15.0*h+t)*.042;
	f += gust_amp*.038*h*sin(12.0*h-1.4*t+seed);
	float eddy=sin(19.*h-t*1.7+2.*sin(t*.64+UV.x*12.566));
	f+=.06*eddy+.025*sin(31.*h-1.62*t+sin(25.13*UV.x));
	float edge=1.0-smoothstep(.41,.98,h+f);
	float core=1.0-smoothstep(.04,.68,h+f);
	ALBEDO=mix(vec3(2.8,.31,.009),vec3(3.4,1.66,.33),core);
	ALBEDO=mix(vec3(.43,.52,1.22),ALBEDO,smoothstep(.0,.135,h));
	ALPHA=edge*(.46+.084*eddy)*smoothstep(.0,.1,h);
}
