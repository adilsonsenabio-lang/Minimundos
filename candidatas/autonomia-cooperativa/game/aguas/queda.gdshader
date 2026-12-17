shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec4 fundo : source_color = vec4(0.030, 0.51, 0.63, 1.0);
uniform vec4 corrente : source_color = vec4(0.29, 0.90, 0.82, 1.0);
uniform vec4 espuma : source_color = vec4(0.88, 0.99, 0.89, 1.0);
uniform float velocidade : hint_range(0.0, 2.0) = 0.56;
uniform float fase : hint_range(0.0, 1.0) = 0.0;
varying float facet_tint;
void vertex() { facet_tint = COLOR.r; }
void fragment() {
    float x = UV.x;
    float y = UV.y;
    float t = TIME * velocidade + fase;
    vec2 grid = vec2(x * 4.75 + 0.37 * sin(6.0*y + 4.0*x), y*3.5 - t + 0.29*x);
    vec2 cell = floor(grid);
    vec2 f = fract(grid);
    float tri = step(1.0, f.x + f.y);
    float facets = 0.5 + 0.5 * sin(dot(cell,vec2(2.26,4.11)) + 2.25*tri);
    facets = floor(facets*6.0)/5.0;
    float rim = smoothstep(0.0,0.19,min(x,1.0-x));
    float cap = 1.0 - smoothstep(0.009,0.10,y);
    float glint = smoothstep(0.63,0.89,facets) * smoothstep(0.51,0.87,f.y);
    float shade = clamp(0.06 + 0.48 * facets + 0.18 * rim + 0.31 * facet_tint,0.0,1.0);
    ALBEDO = mix(mix(fundo.rgb,corrente.rgb,shade),espuma.rgb,clamp(cap*0.58+0.35*glint,0.0,1.0));
}
