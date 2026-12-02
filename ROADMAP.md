# Roadmap de implementação — First Life
Aprovado pelo proprietário. Godot 4.x é a engine escolhida. O Game Design V1.0 continua sendo a visão do produto; esta ordem técnica valida primeiro a vida autônoma dos personagens. M0 aceita e mesclada; M1 autorizada em 30/11/2026. As demais etapas exigem aceite da anterior e autorização de execução.

| Marco | Entrega | Aceite principal |
|---|---|---|
| M0 | Fundação Godot | Projeto 3D mínimo executável, ambiente e testes documentados; protótipo V0.4 intacto |
| M1 | MiniMundo 3D | Ilha circular espaçosa, câmera toque/mouse, iluminação e materiais facetados; direção artística aprovada |
| M2 | Princesa e mascote | Dois personagens 3D articulados, expressões, idle, caminhar e animações básicas; mascote coprotagonista |
| M3 | MiniLife AI: autonomia | Navegação segura, percepção, Utility AI inicial, ações independentes sem comando do jogador |
| M4 | Interações ambientais | Bola, borboleta, árvore, flores, poça e descanso; reações reais, não só loops |
| M5 | Relacionamento e emoções | Convites, brincadeiras espontâneas, carinho, reações e escolhas contextuais dos dois |
| M6 | Criador de princesas | Customização 3D modular, aparência e personalidade, visualização e persistência |
| M7 | Criador de mascotes | Aparência, espécies e personalidade próprias, integração com a simulação |
| M8 | Expansão do mundo vivo | Necessidades, memória, preferências, decoração, clima e acontecimentos |
| M9 | Presets e coleções | Novos biomas, objetos, personagens, progressão acolhedora e coleções |
| M10 | Polimento e distribuição | Validação no Windows, qualidade gráfica e avaliação de distribuição; Android em pausa |

## First Life — marco de validação após M5
Uma princesa e um cachorro vivem juntos em um mini mundo circular; exploram, percebem, iniciam brincadeiras, interagem com objetos e descansam sem depender de comandos. A criança pode participar por toque. Demonstrar variação de comportamento, estabilidade e qualidade artística. Criadores completos vêm depois na implementação, mas continuam sendo a primeira experiência na versão final do jogo.

## Critérios transversais
Chibi TriPoly 3D estilizado, geometria triangular útil, sem microtriângulos artificiais. Qualidade visual e geométrica prioritárias; medir desempenho em vez de impor contagem arbitrária de polígonos. Windows primeiro; modo opcional de companhia em janela compacta e comercialização em avaliação, sem mudar os marcos ou autorizar implementação. Sem mecânicas punitivas ou pressão por tempo de jogo. Cada marco tem testes verificáveis, PR e aprovação; não fazer merge automático.
