shader_type spatial;
render_mode cull_disabled, diffuse_lambert;
void fragment(){
 float t=UV.y;
 float glint=pow(max(0.,sin(36.*t-11.*TIME+UV.x*2.)),9.);
 float grain=sin(71.*t-14.*TIME)*.5+.5;
 ALBEDO=COLOR.rgb*(.92+grain*.12)+glint*vec3(.08,.17,.14);
 ROUGHNESS=.64;
}
