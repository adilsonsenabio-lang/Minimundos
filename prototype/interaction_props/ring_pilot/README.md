# First Life — argola de brincar (piloto #47)

Um único prop original e independente, feito em Blender 4.3.2 e exportado como GLB para avaliação em escala de jogo. O arquivo editável e o script-fonte ficam ao lado deste documento. Não há integração com `game/`, mecânica, animação ou cena do projeto.

## Uso

- Importe `ring_pilot.glb` em Godot 4.x ou abra `ring_pilot.blend` no Blender 4.x.
- Para regenerar ambos os arquivos com Blender: `blender --background --python ring_pilot.py`.
- A origem do objeto fica no centro da abertura, no plano do chão. O modelo já está em metros e com escala de objeto unitária.

## Medidas do piloto

- Envelope radial externo: aproximadamente **0,76 m**; limites medidos pelo Godot: **0,735 × 0,730 × 0,110 m**. A menor abertura radial é aproximadamente **0,44 m**.
- Em relação aos volumes de referência da Issue #47, isso equivale a cerca de **37%** da altura de Acácia (2,036 m) e **86%** da altura de Favo (0,877 m). As dimensões são provisórias, não um aceite de proporção de personagem.
- A silhueta tem três ondulações discretas, aro elíptico facetado e faces triangulares largas. O material mate combina coral, água e lavanda com uma faixa superior creme, seguindo as cores de objetos propostas no planejamento First Life.
- Topologia: 48 segmentos ao redor do aro × 12 ao redor da seção, triangulados explicitamente: **1.152 triângulos**, sem textura ou dependência externa.

## Colisão e limites

O arquivo fornece só a malha visual. Para futura cena de interação, uma aproximação inicial é usar 12 segmentos convexos curtos ao redor do aro, unidos a um `StaticBody3D` ou corpo escolhido pelo marco; manter a abertura livre e verificar frestas e escala antes de habilitar física. Não usar uma forma convexa única preenchendo o centro. Nenhum colisor, corpo físico ou comportamento foi integrado neste piloto.

Este piloto não substitui a aprovação artística do proprietário, não define arte final, escala definitiva, colisões aprovadas, interação, navegação ou desempenho em dispositivo móvel.
