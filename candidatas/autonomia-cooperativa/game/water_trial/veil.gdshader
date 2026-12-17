shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_never;
void fragment(){
 float t=UV.y;
 float glint=pow(max(0.,sin(36.*t-11.*TIME+UV.x*2.)),9.);
 float grain=sin(71.*t-14.*TIME)*.5+.5;
 float rim=1.0-smoothstep(0.0,0.09,min(UV.x,1.0-UV.x));
 vec3 base=mix(vec3(0.02,0.64,0.72),COLOR.rgb,0.55+grain*.13);
 ALBEDO=mix(base, vec3(.82,1.,.98),.23*glint+.33*rim+.35*smoothstep(.50,.98,t));
 ALPHA=(.94+.06*glint)*(1.0-smoothstep(.61,.98,t));
}
