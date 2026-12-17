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

// Duas trilhas curtas em coordenadas mundiais (xyz, raio real).
uniform vec4 trail[10];
uniform float age;

vec3 contact(vec3 root, vec3 p) {
 vec2 push = vec2(0.0);
 float weight = 0.0;
 for (int i=0; i<10; i++) {
  vec4 body = trail[i];
  vec2 offset = root.xz - body.xz;
  float dist = length(offset);
  float tick = float(i%5);
  float fade = 1.0 - smoothstep(0.0,4.0,max(0.0,tick-1.0+age));
  float overlap = 1.0 - smoothstep(body.w*0.28,body.w+0.09,dist);
  float w = overlap * fade * (1.0-smoothstep(0.12,0.34,abs(root.y-body.y)));
  if (body.w>0.0 && w>weight) {
   weight = w;
   push = normalize(offset+0.16*(p.xz-root.xz)+vec2(0.0001)) * w;
  }
 }
 return vec3(push.x*0.78,-weight*0.67,push.y*0.78);
}

// A zona baixa da planta (incluindo a raiz) é invariável.
float peso(float y) {
 float h = clamp((y - 0.073) / (topo - 0.073), 0.0, 1.0);
 return h*h;
}
void vertex() {
 UV2.y = clamp(VERTEX.y/topo,0.0,1.0);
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
  vec3 root = (MODEL_MATRIX * vec4(UV.x,0.0,UV.y,1.0)).xyz;
  float bend = clamp((VERTEX.y - 0.073) / max(0.02,UV2.x-0.073),0.0,1.0);
  vec3 local_push = inverse(mat3(MODEL_MATRIX))*contact(root,p)*length(MODEL_MATRIX[1].xyz);
  VERTEX += loc*peso(VERTEX.y) + local_push*(VERTEX.y-0.073)*bend;
  NORMAL = normalize(NORMAL - vec3(0.0, dot(NORMAL,local_push)*bend,0.0));
 }
}
void fragment() {
 EMISSION = cor_original.rgb * 0.09;
 ALBEDO = cor_original.rgb * mix(0.72,1.16,UV2.y);
 ROUGHNESS = rugosidade;
 METALLIC = 0.0;
}
