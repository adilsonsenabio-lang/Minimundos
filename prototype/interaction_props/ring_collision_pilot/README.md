# First Life — sandbox do proxy de colisão da argola

Cena mínima e isolada para inspecionar uma proposta de colisão estática da argola aprovada como piloto visual na Issue #47 / PR #51. Não integra o objeto ao jogo.

## Referência do modelo

`ring_pilot.glb` é um link simbólico Git (`mode 120000`) cujo conteúdo é `../ring_pilot/ring_pilot.glb`, apontando ao arquivo original da branch `work/issue-47` no commit `441efa5ad68ae1ee34c0963743563a26331aa3c3`. O blob Git do GLB nessa referência é `9425387f8623accc2f26a749672d73de9ea2b965`; os bytes decodificados têm 95.884 bytes e SHA-256 `59329216f40a584124c3f199e7b8ace0183c1e938d73d7ff3e9da0c8d167525d`. O valor SHA-256 `a02103f8…` citado no relatório do PR #51 não corresponde aos bytes do blob fixado. Esta correção registra a evidência obtida do GitHub; não indica adulteração. O GLB não foi copiado, regenerado nem alterado nesta tarefa.

A malha foi conferida com Blender 4.3.2 no SHA original `441efa5ad68ae1ee34c0963743563a26331aa3c3`. No Godot 4.7.2, a AABB visual importada medida foi posição `(-0.367569, 0, -0.35)` m e tamanho `(0.735137, 0.11, 0.73)` m. A cena mantém o pivô no plano do chão. Os 12 segmentos acompanham a fase lobulada da fonte após a conversão de eixo Y-up do glTF; as dimensões e colisão continuam provisórias.

## Portabilidade do link simbólico no Windows

Para que Godot resolva o modelo, o checkout precisa materializar o link como symlink real. Em Git for Windows, configure `core.symlinks=true` apenas neste repositório antes de fazer checkout e use um ambiente Windows que já permita criar symlinks (por exemplo, Developer Mode ativo ou um ambiente de desenvolvimento autorizado). Não altere política ou permissões do sistema para esta tarefa. Se o checkout materializar o caminho como arquivo de texto com o alvo do link, não importe/valide a cena nesse estado; use um checkout compatível, como Git Bash/WSL com suporte a symlinks. Não substitua o link por uma cópia do GLB: isso duplicaria o asset versionado e deixaria de verificar a referência original.

Verificação dos bytes em um clone com a ref-base disponível (Linux, Git Bash ou WSL):

```sh
git rev-parse 'work/issue-47:prototype/interaction_props/ring_pilot/ring_pilot.glb'
git cat-file blob 'work/issue-47:prototype/interaction_props/ring_pilot/ring_pilot.glb' | sha256sum
```

O primeiro comando deve mostrar o blob Git acima; o segundo, o SHA-256 acima. Esta verificação é de integridade do arquivo da ref-base, não um teste do checkout Windows.

## Cena

Abra este diretório como projeto Godot 4.x e execute `ring_collision_sandbox.tscn`. Ele contém a referência visual e um `StaticBody3D` com **12 `ConvexPolygonShape3D`** curtas, distribuídas pelo aro. Cada forma usa pontos internos entre os raios de 0,22 m e 0,38 m e alturas de 0 a 0,11 m. Ative a visualização de formas de colisão do editor para inspecionar os segmentos. A abertura central fica sem forma única que a atravesse. A cena não contém `Camera3D` nem `Light3D`; a inspeção prevista é pelo editor e pela fixture headless. Não representa uma demonstração visual renderizada nem uma cena jogável.

`verify_collision.gd` é uma fixture sintética focal executável com:

```sh
godot --headless --path prototype/interaction_props/ring_collision_pilot --editor --import
godot --headless --path prototype/interaction_props/ring_collision_pilot --script res://verify_collision.gd
```

A fixture confirma a contagem/tipo das formas, ausência de interseção na abertura em raios 0,00/0,08/0,16/0,21 m, contato próximo à borda e à base em 24 ângulos, e AABB do proxy contra a AABB visual. Ela verifica consultas de interseção em sandbox estático; não é teste de personagem, corpo dinâmico, interação de brinquedo ou validação artística.

## Resultado observado nesta entrega

Godot `4.7.2.stable.official.ed1daf0bf`: importação headless e a fixture terminaram com código 0. Foram observados 12 segmentos convexos; abertura central limpa nas amostras; contato de borda `24/24`; contato de base `24/24`. A AABB visual foi `(-0.367569, 0, -0.35)`, tamanho `(0.735137, 0.11, 0.73)` m. A AABB do proxy foi `(-0.365, 0, -0.35)`, tamanho `(0.73, 0.11, 0.729983)` m: sem sobreposição da AABB além da malha e recuo máximo medido de cerca de 2,57 mm no eixo X. Os números descrevem esta cena e fixture, não tolerância/aprovação final.

Sem alteração em `game/`, Issue #47, arte original, personagens, física dinâmica, mecânica, save ou Launcher. Não testado em aparelho físico. A análise não autoriza integração, dimensão final, aceite de M4/M5, merge ou publicação.
