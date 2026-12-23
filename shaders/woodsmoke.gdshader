shader_type spatial;
render_mode blend_mix,depth_draw_never,cull_disabled;
uniform sampler2D smoke_noise : repeat_enable,filter_linear_mipmap;
varying float age;
void vertex(){
	age=clamp(INSTANCE_CUSTOM.y,0.,1.);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(INV_VIEW_MATRIX[0].xyz,0.),vec4(INV_VIEW_MATRIX[1].xyz,0.),vec4(INV_VIEW_MATRIX[2].xyz,0.),MODEL_MATRIX[3]);
	VERTEX.xy*=length(MODEL_MATRIX[0].xyz)*(.48+1.64*age);
}
void fragment(){
	vec2 p=UV-.5;
	vec2 drift=vec2(.022,.056)*TIME;
	float grain=texture(smoke_noise,p*.34+drift).r*.72+texture(smoke_noise,p*.61-drift*.53).r*.28;
	float fade=smoothstep(.0,.13,age)*(1.-smoothstep(.34,1.,age));
	float plume=1.-smoothstep(.04,.5,length(p)+.23*(grain-.5));
	ALBEDO=mix(vec3(.18,.14,.105),vec3(.55,.565,.59),age);
	ROUGHNESS=1.;
	ALPHA=fade*plume*(.08+.25*grain);
}
