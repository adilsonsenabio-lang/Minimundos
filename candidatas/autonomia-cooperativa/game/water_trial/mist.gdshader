shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform float opacity=.1;
void vertex(){ MODELVIEW_MATRIX=VIEW_MATRIX*mat4(vec4(INV_VIEW_MATRIX[0].xyz*length(MODEL_MATRIX[0].xyz),0.),vec4(INV_VIEW_MATRIX[1].xyz*length(MODEL_MATRIX[1].xyz),0.),vec4(INV_VIEW_MATRIX[2].xyz,0.),MODEL_MATRIX[3]); }
void fragment(){ ALBEDO=vec3(.89,.99,1.); ALPHA=opacity*pow(max(0.,1.-length(UV*2.-1.)),1.4); }
