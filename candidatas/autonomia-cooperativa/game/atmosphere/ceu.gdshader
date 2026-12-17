shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, shadows_disabled;

void vertex() {
	POSITION = vec4(VERTEX.xy, CLIP_SPACE_FAR, 1.0);
}
uniform vec3 zenith : source_color;
uniform vec3 horizon : source_color;
uniform vec4 disc;

void fragment() {
	vec2 offset = (SCREEN_UV - disc.xy) * vec2(disc.z, 1.0);
	float r = length(offset);
	vec3 sky = mix(zenith, horizon, smoothstep(0.0, 0.93, SCREEN_UV.y));
	float halo = 0.45 * exp(-8.0*r) + 0.4 * exp(-32.0*r);
	ALBEDO = mix(sky, vec3(1.0, 0.965, 0.81), disc.w * min(1.0, halo + 1.0 - smoothstep(0.033,0.036,r)));
}
