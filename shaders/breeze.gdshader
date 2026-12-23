shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D needles : source_color,filter_linear_mipmap,repeat_disable;
uniform vec2 wind = vec2(1.,0.);
uniform float gust = .35;
uniform vec4 touch[12];
uniform int active_count;
uniform int kind = 0;
varying float tip;
varying float frost;
varying vec3 anchored;
varying float patch_tone;
uniform vec2 summit=vec2(9999.);
uniform float sunlight=1.;
uniform vec3 season_tint=vec3(1.);
uniform float snowpack=0.;
uniform float wetness=0.;
void vertex(){
	vec3 world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	anchored=world;
	vec2 root=MODEL_MATRIX[3].xz;
	patch_tone=.5+.25*sin(dot(root,vec2(1.03,.69)))+.25*sin(dot(root,vec2(-.54,1.62)));
	frost=1.-smoothstep(38.,115.,distance(world.xz,summit));
	float height=VERTEX.y;
	float phase=dot(world.xz,vec2(.83,.48));
	float force=sin(phase*.73-TIME*2.1)+.47*sin(phase*1.27-TIME*3.2+height*.65);
	float front=sin(dot(world.xz,vec2(.09,.12))-TIME*1.7);
	force+=gust*.83*front;
	vec2 offset;
	if(kind==0){
		tip=clamp(VERTEX.y+.5,0.,1.);
		if(length(MODEL_MATRIX[0].xyz)>.25) tip=clamp(VERTEX.y*2.2,0.,1.);
		float blade=sin(TIME*5.7+phase*3.5+world.x);
		offset=(wind*(.18+.16*force)+vec2(.043,-.082)*blade)*tip*tip*max(0.,height);
		VERTEX.y-=tip*.045*abs(force);
	}else{
		tip=clamp((kind==1?height+.47:height)*(kind==1?.98:.114),0.,1.);
		float ripple=sin(world.x*3.4+world.z*2.6+height*4.4-TIME*4.3);
		offset=wind*(.026*force+.012*ripple+.02)*(.23+.77*tip);
	}
	vec3 sway=vec3(offset.x,0.,offset.y)*(.67+.43*gust);
	if(kind==0 && distance(CAMERA_POSITION_WORLD,world)<36.){
		vec2 push=vec2(0.);
		float strength=0.;
		for(int i=0;i<12;i++){
			if(i>=active_count){break;}
			vec2 away=world.xz-touch[i].xz;
			float r=length(away);
			float influence=touch[i].w*(1.-smoothstep(.08,.81,r))*(1.-smoothstep(.72,1.3,abs(world.y-touch[i].y)));
			if(influence>strength){strength=influence;push=away/max(.04,r);}
		}
		float h=length(MODEL_MATRIX[1].xyz);
		sway.xz+=push*tip*tip*strength*min(.39,h*.68);
		VERTEX.y-=strength*tip*tip*min(.3,.21/max(h,.01));
	}
	VERTEX+=vec3(dot(MODEL_MATRIX[0].xyz,sway)/max(.0001,dot(MODEL_MATRIX[0].xyz,MODEL_MATRIX[0].xyz)),0.,dot(MODEL_MATRIX[2].xyz,sway)/max(.0001,dot(MODEL_MATRIX[2].xyz,MODEL_MATRIX[2].xyz)));
}
void fragment(){
	vec3 tint=COLOR.rgb;
	if(kind==0){
		tint*=mix(vec3(.28,.32,.21),vec3(1.22,1.19,.94),tip);
		tint*=mix(vec3(.77,.89,.74),vec3(1.22,.97,.73),patch_tone);
	}else{
		vec4 c=texture(needles,UV);
		ALPHA=c.a;
		ALPHA_SCISSOR_THRESHOLD=mix(.42,.28,smoothstep(9.,53.,length(VERTEX)));
		if(kind==1){
			float pigment=dot(c.rgb,vec3(.24,.58,.18));
			tint=mix(tint,vec3(.115,.165,.088),.42)*pigment*vec3(1.46,1.14,1.07);
		}else{tint*=c.rgb*vec3(.86,1.04,1.05);}
	}
	if(kind==0){ALPHA=1.; ALPHA_SCISSOR_THRESHOLD=.36;}
	float fleck=.5+.25*sin(dot(anchored,vec3(5.3,6.1,3.4)))+.25*sin(dot(anchored,vec3(-9.7,4.9,2.3)));
	float up=(INV_VIEW_MATRIX*vec4(NORMAL,0.)).y;
	float ice=max(frost,snowpack)*smoothstep(.25,.91,tip*.57+.64*fleck+.2*up);
	if(kind!=0){
		tint*=mix(vec3(.57,.75,.8),vec3(1.18,1.07,.81),patch_tone)*(.68+.41*tip+.27*fleck);
		ice*=smoothstep(-.41,.43,up+.34*fleck);
	}else{
		ice*=.54;
	}
	if(kind==0){
		vec3 sky_up=mat3(VIEW_MATRIX)*vec3(0.,1.,0.);
		NORMAL=normalize(NORMAL+.76*sky_up);
	}
	AO=.66+.34*tip;
	tint=mix(tint,vec3(dot(tint,vec3(.28,.6,.12))),.23);
	tint*=mix(vec3(1.),season_tint,kind==0 ? .92 : .38);
	tint=mix(tint*(1.-wetness*.19),vec3(.48,.56,.62),ice*.72);
	ALBEDO=tint;
	ROUGHNESS=.84-.28*wetness*(1.-ice);
	BACKLIGHT=tint*vec3(.57,.61,.33);
	EMISSION=tint*mix(.12,1.,sunlight)*(kind==0 ? .067 : .053);
}
