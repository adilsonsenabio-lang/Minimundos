shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 cor_original : source_color = vec4(0.38, 0.57, 0.27, 1.0);
uniform float rugosidade = 0.95;
uniform float topo = 0.61;
uniform float relogio = 0.0;
uniform float intensidade = 0.55;
uniform vec2 direcao = vec2(1.0, 0.35);
uniform float frequencia = 0.71;
uniform float rajada = 0.35;

// A zona baixa da planta (incluindo a raiz) é invariável.
float peso(float y) {
 float h = clamp((y - 0.073) / (topo - 0.073), 0.0, 1.0);
 return h*h;
}
void vertex() {
 if (intensidade > 0.0) {
  vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
  vec3 ancora = MODEL_MATRIX[3].xyz;
  float fase = dot(p.xz, vec2(0.67, 0.93));
  float onda = relogio * 6.28318530718 * frequencia + fase;
  float pulso = smoothstep(0.12, 0.96, sin(relogio*1.23 + dot(ancora.xz,vec2(0.39,-0.31))));
  vec2 u = length(direcao)>0.0001 ? normalize(direcao) : vec2(0.0);
  vec2 v = vec2(-u.y,u.x);
  vec2 d = u*(0.108*(0.18 + 0.50*sin(onda) + 0.21*sin(0.59*onda-0.70) + rajada*pulso))
         + v*(0.028*sin(0.83*onda + fase*0.42));
  vec3 loc = inverse(mat3(MODEL_MATRIX))*vec3(d.x, 0.0, d.y)*intensidade;
  float h = clamp((VERTEX.y - 0.073) / (topo - 0.073), 0.0, 1.0);
  float dw = 2.0*h/(topo - 0.073);
  NORMAL = normalize(vec3(NORMAL.x,NORMAL.y-dw*dot(loc.xz,NORMAL.xz),NORMAL.z));
  VERTEX += loc*peso(VERTEX.y);
 }
}
void fragment() {
 ALBEDO = cor_original.rgb;
 ROUGHNESS = rugosidade;
 METALLIC = 0.0;
}
