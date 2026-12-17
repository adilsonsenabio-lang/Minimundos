shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec4 fundo : source_color = vec4(0.035, 0.48, 0.62, 1.0);
uniform vec4 raso : source_color = vec4(0.27, 0.93, 0.81, 1.0);
uniform vec4 brilho : source_color = vec4(0.85, 0.98, 0.88, 1.0);
uniform float velocidade : hint_range(0.0, 2.0) = 0.34;
varying vec2 pos;
void vertex() { pos = VERTEX.xz; }
void fragment() {
    float t = TIME * velocidade;
    vec2 p = pos * vec2(1.32, 1.78);
    vec2 cell = floor(p);
    vec2 f = fract(p);
    float tri = step(1.0, f.x + f.y);
    float level = floor((0.5 + 0.5 * sin(dot(cell, vec2(1.1, 1.8)) + tri * 1.39 + sin(t) * 0.47)) * 5.0) * 0.2;
    float phase = fract(p.y * 1.08 + p.x * 0.25 - t);
    float mask = smoothstep(0.64, 0.81, sin(cell.x * 2.6 + cell.y * 2.1));
    float crest = (1.0 - smoothstep(0.016, 0.055, abs(phase - 0.49))) * mask;
    ALBEDO = mix(mix(fundo.rgb, raso.rgb, 0.16 + 0.74 * level), brilho.rgb, crest * 0.55);
}
