shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;

uniform vec4 feet[2];
uniform vec2 wind = vec2(1.0, 0.35);
uniform float breeze = 0.55;

varying vec3 pigment;
varying float tip;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	tip = UV.y;
	pigment = COLOR.rgb;
	vec2 sweep = wind * (0.021 * sin(TIME * 2.35 + dot(root.xz, vec2(1.7, 1.3)))) * breeze;
	float press = 0.0;
	for (int i = 0; i < 2; i++) {
		vec2 away = root.xz - feet[i].xz;
		float near = (1.0 - smoothstep(0.08, 0.55, length(away))) * feet[i].w;
		near *= 1.0 - smoothstep(0.12, 0.48, abs(root.y - feet[i].y));
		sweep += away * near * 0.43;
		press = max(press, near);
	}
	VERTEX += inverse(mat3(MODEL_MATRIX)) * vec3(sweep.x, -0.12 * press, sweep.y) * tip * tip;
}

void fragment() {
	ALBEDO = pigment * mix(vec3(0.92, 0.94, 0.88), vec3(1.04, 1.05, 0.98), tip);
	EMISSION = pigment * 0.045;
	ROUGHNESS = 1.0;
}
