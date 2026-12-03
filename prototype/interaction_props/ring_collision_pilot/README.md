# First Life — sandbox do proxy de colisão da argola

Cena mínima e isolada para inspecionar uma proposta de colisão estática da argola aprovada como piloto visual na Issue #47 / PR #51. Não integra o objeto ao jogo.

## Referência do modelo

`ring_pilot.glb` é um link simbólico para `../ring_pilot/ring_pilot.glb`, o arquivo original da branch-base `work/issue-47`. O GLB não foi copiado, regenerado nem alterado nesta tarefa. O PR deste sandbox deve usar `work/issue-47` como base para que a referência resolva.

A malha foi conferida com Blender 4.3.2 no SHA original `441efa5ad68ae1ee34c0963743563a26331aa3c3`. No Godot 4.7.2, a AABB visual importada medida foi posição `(-0.367569, 0, -0.35)` m e tamanho `(0.735137, 0.11, 0.73)` m. A cena mantém o pivô no plano do chão. Os 12 segmentos acompanham a fase lobulada da fonte após a conversão de eixo Y-up do glTF; as dimensões e colisão continuam provisórias.

## Cena

Abra este diretório como projeto Godot 4.x e execute `ring_collision_sandbox.tscn`. Ele contém a referência visual e um `StaticBody3D` com **12 `ConvexPolygonShape3D`** curtas, distribuídas pelo aro. Cada forma usa pontos internos entre os raios de 0,22 m e 0,38 m e alturas de 0 a 0,11 m. Ative a visualização de formas de colisão do editor para inspecionar os segmentos. A abertura central fica sem forma única que a atravesse.

`verify_collision.gd` é uma fixture sintética focal executável com:

```sh
godot --headless --path prototype/interaction_props/ring_collision_pilot --editor --import
godot --headless --path prototype/interaction_props/ring_collision_pilot --script res://verify_collision.gd
```

A fixture confirma a contagem/tipo das formas, ausência de interseção na abertura em raios 0,00/0,08/0,16/0,21 m, contato próximo à borda e à base em 24 ângulos, e AABB do proxy contra a AABB visual. Ela verifica consultas de interseção em sandbox estático; não é teste de personagem, corpo dinâmico, interação de brinquedo ou validação artística.

## Resultado observado nesta entrega

Godot `4.7.2.stable.official.ed1daf0bf`: importação headless e a fixture terminaram com código 0. Foram observados 12 segmentos convexos; abertura central limpa nas amostras; contato de borda `24/24`; contato de base `24/24`. A AABB visual foi `(-0.367569, 0, -0.35)`, tamanho `(0.735137, 0.11, 0.73)` m. A AABB do proxy foi `(-0.365, 0, -0.35)`, tamanho `(0.73, 0.11, 0.729983)` m: sem sobreposição da AABB além da malha e recuo máximo medido de cerca de 2,57 mm no eixo X. Os números descrevem esta cena e fixture, não tolerância/aprovação final.

Sem alteração em `game/`, Issue #47, arte original, personagens, física dinâmica, mecânica, save ou Launcher. Não testado em aparelho físico. A análise não autoriza integração, dimensão final, aceite de M4/M5, merge ou publicação.
