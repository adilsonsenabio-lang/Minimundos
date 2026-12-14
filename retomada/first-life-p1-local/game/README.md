# MiniMundos M0

Instale o editor padrão do [Godot 4.7.2 estável](https://godotengine.org/download/archive/), edição sem .NET. No gerenciador do Godot, escolha **Importar**, selecione `game/project.godot` e pressione **F5** no editor. A cena abre com câmera fixa, iluminação e geometria provisória. O projeto usa GDScript tipado e dispensa plugins.

## Execução e testes

Na raiz do repositório, com o binário disponível como `godot`:

```sh
godot --path game
godot --headless --path game --editor --import
godot --headless --path game --quit-after 5
godot --headless --path game --script res://tests/foundation_smoke.gd
```

No Linux do Codex, com Godot `4.7.2.stable.official.ed1daf0bf`, os três comandos headless saíram com código 0. O teste verificou a cena principal, câmera ativa, ambiente, luz, duas malhas e as ações de entrada. A saída confirmou `M0: cena principal e ações de entrada verificadas.`

As tentativas gráficas com `godot --path game --rendering-method gl_compatibility --quit-after 15` e com `--rendering-method mobile` falharam na inicialização do servidor de vídeo (X11 e Wayland indisponíveis). A validação visual e a comparação dos renderizadores ficam pendentes. Os testes headless usam vídeo simulado e verificam o carregamento da cena.

## Organização e entrada

| Pasta | Responsabilidade |
|---|---|
| `world/` | Cenas de mundo, presets e estruturas protegidas |
| `assets/` | Recursos visuais e sonoros originais e catálogos |
| `characters/` | Cenas, componentes e animação de personagens |
| `navigation/` | Navegação e planejamento de deslocamento |
| `mini_life/` | Estado, percepção, decisões e memória comportamental |
| `interactions/` | Objetos interativos e efeitos das interações |
| `input/` | Tradução de gestos e entrada física em ações |
| `ui/` | Interface e apresentação de estado |
| `persistence/` | Formatos versionados e dados de save |
| `tests/` | Testes executáveis pelo Godot |

Use `snake_case` em nomes de arquivos e ações, `PascalCase` em nós e tipos, e tipagem em parâmetros, retornos e estado de GDScript. Use cenas e recursos reutilizáveis em cada área.

O Input Map reserva `interact` (clique primário), `camera_orbit` (botão direito), `camera_pan` (botão do meio), `camera_zoom_in` e `camera_zoom_out` (roda), `camera_reset` (R) e `cancel` (Esc). A M0 apenas cadastra as ações. A implementação futura deve distinguir toque simples de arrasto e converter pinça e deslocamento de dois dedos nas mesmas intenções de câmera.

## Perfis e validação futura

- **Compatibility** é o padrão inicial para notebook e mobile, com OpenGL e foco em cobertura de hardware. **Mobile** é candidato em aparelhos compatíveis com a API gráfica exigida pelo Godot. Compare os dois com a mesma cena, resolução e câmera antes de trocar o padrão.
- **Android:** instalar templates da versão do motor, JDK e Android SDK conforme os requisitos do Godot. Exportar APK de depuração e testar em aparelho físico. Conferir toque, proporções da tela, retomada após suspensão e estabilidade.
- **iPad:** instalar templates, usar macOS com Xcode e configurar assinatura e provisionamento. Rodar em iPad físico e conferir orientação, toque, área segura e estabilidade.
- **Desktop:** instalar templates e exportar para o sistema-alvo. Abrir no notebook, verificar janela, redimensionamento, câmera e entrada de mouse e teclado quando disponíveis.
- Em aparelhos reais, anotar modelo, sistema, resolução, versão do motor e renderizador. Repetir a mesma sequência em cada perfil, medir FPS, tempo de quadro (mediana e p95), CPU/GPU, memória, temperatura após sessão contínua e resposta ao toque. Usar 30 FPS sustentados como referência inicial e avaliar 60 FPS onde houver margem, preservando silhueta, volume e detalhes úteis. Sem teto arbitrário de polígonos.

Nenhuma exportação ou validação física foi executada na M0. Consulte também a [arquitetura e auditoria V0.4](../ARCHITECTURE.md).

## M1 — primeira implementação da ilha (Issue #10)

F5 inicia `world/island.tscn`. A ilha circular tem clareira plana e livre, borda facetada, iluminação provisória e colisão estática até o contorno do terreno. No Inspector, o nó `Terrain` define raio, proporção da clareira, segmentos e material. A câmera usa o raio do terreno para calcular seus limites. A cena original da M0 continua disponível em `world/foundation.tscn`, e o teste `foundation_smoke.gd` aponta para ela.

| Ação | Mouse e teclado | Toque |
|---|---|---|
| Orbitar | Arrastar com o botão direito | Arrastar com um dedo |
| Aproximar ou afastar | Roda | Abrir ou fechar a pinça |
| Deslocar o foco | Arrastar com o botão do meio | Mover dois dedos juntos |
| Voltar à vista inicial | R ou botão **Recentralizar** | Botão **Recentralizar** |

A órbita horizontal dá uma volta completa. A inclinação fica entre 20° e 78° e o foco permanece dentro de 62% do raio da ilha. O reset volta ao centro e reenquadra a ilha para a proporção atual da janela.

Teste no notebook usando F5. Gire, aproxime e afaste até os limites, desloque até a borda, redimensione a janela e use o reset para conferir o enquadramento. Quando houver aparelho físico, repita em retrato e paisagem com toque, alternando entre um e dois dedos e verificando que a pinça desloca o foco sem girar a câmera. A matriz de validação e as decisões de composição/pipeline seguem nas Issues #4 e #5.

```sh
godot --headless --path game --editor --import
godot --headless --path game --quit-after 10
godot --headless --path game --script res://tests/foundation_smoke.gd
godot --headless --path game --script res://tests/island_smoke.gd
```

O smoke da M1 mede a clareira e o contorno com raycasts e injeta eventos de mouse, tecla e toque no viewport. Também verifica o sinal de reset do botão. Validação visual, toque físico e aceite artístico seguem pendentes.

### Pan e pinça de dois dedos

Durante um gesto, o controlador de entrada entrega ao máximo uma atualização de pan e zoom por quadro. O zoom usa a distância inicial entre os dedos. O pan converte o deslocamento do centro a partir do foco e da escala iniciais do par. Assim, as mesmas posições finais dos dedos produzem o mesmo foco e zoom, independentemente da ordem dos eventos ou dos limites atingidos em quadros intermediários. Se os eventos chegarem em quadros diferentes, pode haver uma variação transitória até a segunda posição chegar. Ao mudar a quantidade de dedos, a referência é renovada. O reset e a perda de foco descartam movimento pendente.

O teste headless cobre as duas ordens de eventos em zoom mínimo, inicial e máximo, separação perto do limite de pinça, foco e zoom finais para ambas as ordens no mesmo quadro e em quadros separados, pinça e pan combinados, transições, reset e perda de foco. A validação física A3 da Issue #4 segue pendente.
