shader_type spatial;
render_mode unshaded,depth_draw_never,depth_test_disabled,blend_add,fog_disabled,cull_disabled;
uniform sampler2D depth_tex:hint_depth_texture,filter_nearest,repeat_disable;
uniform sampler2D vapor:repeat_enable,filter_linear_mipmap;
uniform vec2 sun_uv;
uniform float beam;
uniform float daylight=1.;
uniform float low_sun=0.;
uniform float mist;
uniform float ground_y;
uniform vec2 wind;
uniform int taps;
void vertex(){ POSITION=vec4(VERTEX.xy,1.,1.); }
void fragment(){
	float depth=texture(depth_tex,SCREEN_UV).r;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc=vec3(SCREEN_UV,depth)*2.-1.;
	#else
	vec3 ndc=vec3(SCREEN_UV*2.-1.,depth);
	#endif
	vec4 q=INV_PROJECTION_MATRIX*vec4(ndc,1.);
	vec3 view_point=q.xyz/max(.00001,q.w);
	float reach=length(view_point);
	vec3 eye=INV_VIEW_MATRIX[3].xyz;
	vec3 dir=mat3(INV_VIEW_MATRIX)*normalize(view_point);
	float weight=0.;
	for(int i=0;i<4;i++){
		float t=5.+float(i)*7.5;
		vec3 at=eye+dir*t;
		float height=at.y-ground_y;
		vec2 drift=wind*TIME*.004;
		float fluff=textureLod(vapor,at.xz*.022-drift,2.0).r;
		weight+=smoothstep(t-3.,t+4.,reach)*exp(-abs(height-.71)*.89)*smoothstep(.035,.49,fluff);
	}
	float shafts=0.;
	if(beam>.002){
		vec2 to_sun=sun_uv-SCREEN_UV;
		float jitter=fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711,.005837))));
		for(int j=0;j<20;j++){
			if(j>=taps){break;}
			float x=(float(j)+jitter)/float(taps);
			x=x*(.55+.45*x);
			vec2 uv=SCREEN_UV+to_sun*x*.96;
			if(min(uv.x,uv.y)<0.||max(uv.x,uv.y)>1.){break;}
			shafts+=step(texture(depth_tex,uv).r,.00001)*(1.-.6*x);
		}
		shafts*=beam*exp(-length(to_sun)*2.65)/float(taps)*smoothstep(1.5,12.,reach);
	}
	vec3 air=mix(vec3(.17,.32,.49),vec3(.54,.67,.69),daylight);
	vec3 rays=mix(vec3(1.,.91,.72),vec3(1.,.56,.22),low_sun);
	ALBEDO=air*mist*weight+rays*shafts;
	ALPHA=1.;
}
