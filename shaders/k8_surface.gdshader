shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D scan : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_map : filter_linear_mipmap, repeat_enable;
uniform sampler2D patina : source_color, filter_linear_mipmap, repeat_enable;
uniform int family=0;
uniform bool wall=false;
uniform bool chest=false;
varying vec3 local_point;

void vertex(){
    local_point=VERTEX;
}
void fragment(){
    vec3 base=texture(scan, UV).rgb;
    float rough=texture(rough_map, UV).r;
    vec3 n=texture(relief,UV).rgb;
    float h=local_point.y;
    vec2 p=vec2(local_point.x*(wall?2.0:1.0)+local_point.z*.93,h);
    float wear=texture(patina,UV*.83+vec2(.23,.44)).r;
    float shade=1.;
    float depth=1.;
    if(family<3){
        float value=dot(base,vec3(.28,.62,.10));
        float fiber=texture(scan, UV*vec2(2.45,1.7)).r;
        base=mix(base,vec3(value),.22)*vec3(1.18,1.06,.91);
        base*=clamp(.72+fiber*1.52,.69,1.51);
        base*=family==0 ? .71 : (family==1 ? .36 : .115);
        base*=vec3(.96,.90,.83);
        if (wall) {
            float foot=1.-smoothstep(.13,.37+wear*.7,h);
            float dirt=foot*smoothstep(.015,.19,wear+fiber*.25);
            base=mix(base,base*vec3(.36,.45,.23),dirt);
            base=mix(base,vec3(.069,.074,.024)*(.45+fiber*3.),foot*smoothstep(.15,.32,wear)*.82);
            if(family==0){
                float seam=min(abs(h-.18),abs(h-2.44));
                shade*=.49+.51*smoothstep(.0,.115,seam);
                float inset=abs(local_point.z);
                shade*=.77+.23*smoothstep(.058,.078,inset);
            }
        }else {
            shade*=.55+.45*smoothstep(.0,.19,h);
            base*=.81;
            if(family==0 && chest){
                shade*=.54+.46*smoothstep(.0,.034,abs(abs(local_point.x)-.307)-.027);
                shade*=.48+.52*smoothstep(.0,.045,abs(h-.57));
            }
        }
        depth=1.12;
        METALLIC=0.;
    } else {
        float rust=smoothstep(.013,.13,base.r-base.g);
        float ash=dot(base,vec3(.3,.55,.15));
        if(family==3){
            base=mix(vec3(ash),base,.49)*.38+vec3(.013,.012,.011);
            METALLIC=.48-rust*.26;
        } else {
            vec3 oxide=texture(patina,UV*1.48).rgb;
            float flake=smoothstep(.132,.24,wear+.17*base.r-.11*base.g);
            base=vec3(.018,.017,.016)+vec3(ash)*.097;
            base=mix(base,oxide*vec3(.43,.42,.42),flake*.68);
            if(family==5) base*=.34;
            shade*=.60+.40*smoothstep(.0,.047,abs(h-.647));
            shade*=1.-.65*smoothstep(.90,1.055,h);
            METALLIC=.54-flake*.31;
        }
        depth=.75;
    }
    ALBEDO=base*shade;
    AO=shade;
    NORMAL_MAP=n;
    NORMAL_MAP_DEPTH=depth;
    ROUGHNESS=.88+.07*rough;
}
