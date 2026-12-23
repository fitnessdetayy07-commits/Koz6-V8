shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
uniform sampler2D grain: filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D pits: filter_linear_mipmap,repeat_enable;
uniform vec4 paint: source_color;
uniform int style=0;
varying vec3 point;
varying vec3 axis;
varying float slope_y;
void vertex(){
	point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	axis=abs(MODEL_NORMAL_MATRIX*NORMAL);
	slope_y=(MODEL_NORMAL_MATRIX*NORMAL).y;
}
void fragment(){
	bool floor_plane=axis.y>max(axis.x,axis.z);
	vec2 p=floor_plane?point.xz:(axis.z>axis.x?point.xy:point.zy);
	vec3 g=texture(grain,p*.43).rgb;
	vec3 fine=texture(pits,p*1.15).rgb;
	vec3 rain=texture(grain,p*vec2(.84,.119)).rgb;
	vec3 damp=texture(grain,p*.117).rgb;
	float texture_wear=clamp(.54*g.r+.29*rain.g+.32*fine.r,0.,1.);
	vec3 coat=paint.rgb;
	float corrosion=smoothstep(.59,.75,texture_wear+.20*(damp.r-.5));
	vec3 base=coat*(.71+.59*fine.r)*(.58+.84*g.r);
	vec3 result=mix(base,vec3(.24,.081,.023)*(.42+fine.g),corrosion*.87);
	float rough=.42+.46*corrosion+.24*fine.b;
	float metal=.42-.36*corrosion;
	float cavity=1.;
	vec2 bevel=vec2(0.);
	if(style==1 || style==2){
		vec2 tile=p/(style==1?vec2(2.4,1.22):vec2(1.3,1.3));
		vec2 e=fract(tile)-.5;
		vec2 border=.5-abs(e);
		float seam=min(border.x,border.y);
		float joint=(1.-smoothstep(.004,.016,seam))*(1.-smoothstep(18.,39.,length(VERTEX)));
		float bolt=1.-smoothstep(.007,.014,length(abs(e)-.447));
		float ridge=smoothstep(.009,.017,seam)*(1.-smoothstep(.016,.026,seam));
		float panel=fract(41.3*sin(dot(floor(tile),vec2(15.3,92.21))));
		cavity=(1.-.84*joint)*(1.-.78*bolt);
		bevel=sign(e)*(1.-smoothstep(vec2(.0),vec2(.023),border))*.26;
		if(style==1){
			float stripe=smoothstep(.58,.7,UV.y+.1*(g.r-.5));
			result=mix(vec3(.43,.409,.341),vec3(.056,.146,.154),stripe);
			result*=.32+.44*rain.g+.55*fine.r+.42*damp.r;
			result=mix(result,vec3(.116,.049,.028),corrosion);
			rough=.86;
			metal=.03;
		}else{
			float water=smoothstep(.49,.68,damp.g*.41+g.r*.39+fine.r*.21);
			rough=mix(.59,.14,water);
			result*=1.-.43*water;
			metal=.21;
		}
		result*=cavity*(.79+.37*panel)+.35*ridge;
	}
	if(style==3){
		vec3 n=normalize(pow(axis,vec3(5.)));
		vec3 rock=texture(pits,point.zy*.16).rgb*n.x+texture(pits,point.xz*.16).rgb*n.y+texture(pits,point.xy*.16).rgb*n.z;
		float seam=fract(point.y*1.42+point.x*.19+sin(point.z*.7)*.21+g.r*.24);
		float strata=smoothstep(.012,.12,seam)*(1.-smoothstep(.86,1.,seam));
		rock*=mix(vec3(.28,.25,.22),vec3(1.11,1.,.93),strata);
		rock+=vec3(.14,.082,.041)*smoothstep(.23,.82,rock.r)*(1.-COLOR.r);
		float snow=smoothstep(.31,.82,slope_y+.21*(rock.r-.46)+.27*COLOR.r+.16*(g.r-.5));
		result=mix(vec3(.072,.079,.09)*(.23+rock*1.27),vec3(.77,.84,.93)*(.73+.23*fine.g),snow);
		metal=0.;
		rough=.93;
	}
	ALBEDO=result;
	AO=cavity;
	METALLIC=metal;
	ROUGHNESS=rough;
	NORMAL_MAP=vec3(.5+bevel+vec2(fine.g-fine.r,fine.r-g.r)*.28,1.);
	NORMAL_MAP_DEPTH=1.-smoothstep(9.,25.,length(VERTEX));
}
