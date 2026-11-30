# Arquitetura — Godot 4.x
Engine aprovada: Godot 4.x; escolher versão estável compatível com o ambiente e fixá-la na documentação. GDScript tipado como padrão inicial proposto. V0.4 HTML/WebGL é referência funcional preservada em prototype/v04; não é código definitivo e não deve ser sobrescrita. Projeto Godot separado em game/ (proposta inicial), sem dependências externas obrigatórias.
- Separar mundo/presets, catálogo de assets, personagens, animações, MiniLife AI, navegação, interações, UI/entrada e persistência.
- MiniLife AI local: estado individual, percepção, seleção de ações por utilidade, execução de comportamentos, eventos e memória incremental; definir contratos antes de acoplar sistemas. Não implementar sistemas completos na M0.
- Terrain/estruturas protegidos; decoração por objetos completos.
- Ações de entrada independentes de dispositivo; câmera para toque e mouse; perfis gráficos adaptáveis. Escolher renderizador após teste/compatibilidade, justificar.
- Save versionado e dados independentes da apresentação; avaliar reaproveitamento dos JSON V0.4 sem prometer compatibilidade automática.
- Assets 3D articulados e originais, referências artísticas não equivalem a modelos; pipeline de importação GLB/glTF e Blender a definir. Não copiar assets de outros jogos.
- M0: projeto mínimo executável, pastas e convenções, comandos de execução/teste, auditoria do protótipo, plano de validação física. Não iniciar M1–M10.

## Fundação M0

`game/project.godot` fixa Godot 4.7.2 estável como versão de referência. A cena `world/foundation.tscn` usa câmera ortográfica, iluminação direcional e ambiente com duas malhas provisórias. O mundo reúne a composição da cena. Personagens, navegação, MiniLife AI, interações e persistência têm áreas reservadas, com convenções, entrada e estratégia de teste em [game/README.md](game/README.md).

## Auditoria da V0.4

| Sistema | O que o protótipo fornece | Aproveitamento no Godot |
|---|---|---|
| Mundo e decoração | Ilha fixa com elementos estruturais protegidos, catálogo de sete tipos, raio por tipo, limites de área e separação entre objetos | Reaproveitar as regras de colocação e a separação entre terreno estrutural e decoração. Validar dimensões e colisões no mundo nativo. |
| Câmera e seleção | Órbita por arrasto, pinça para zoom e deslocamento, seleção ao tocar objetos, zoom por roda, deslocamento por Shift+arrasto ou botão direito | Preservar as intenções e a distinção entre gesto de câmera e arrasto de objeto. O mapa inicial reserva botão direito para órbita e botão do meio para deslocamento. |
| Estado e edição | Posição X/Z, rotação, escala e cor por objeto, histórico de desfazer/refazer, duplicação e exclusão | Usar o modelo como referência para o editor de objetos e separar histórico de edição dos dados do jogo. |
| Persistência | JSON `version: 1`, preset `jardim_encantado`, nome, câmera, opções de exibição e objetos com `id`, `type`, `x`, `z`, `r`, `s` e cor opcional `tint` | Avaliar importador explícito depois de definir o formato nativo. Preservar os arquivos originais e validar versão, limites e catálogo antes de importar. |
| Renderização | WebGL com iluminação aproximada e fallback Canvas 2D. Malhas procedurais facetadas, sem microtriângulos artificiais | Reaproveitar princípios de geometria, silhueta e cor. Usar o pipeline do Godot para recursos 3D originais. |

O JavaScript original reconstruiu a cena inicial com **6.112 triângulos e cinco decorações** em Node.js com DOM simulado e renderização desativada. A contagem reproduz o valor do `LEIA-ME.txt` e mede geometria, sem medir FPS ou validar WebGL. O HTML, as instruções da V0.4 e a entrada do Pages permanecem idênticos à base.
