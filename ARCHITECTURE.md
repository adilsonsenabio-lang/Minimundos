# Arquitetura — Godot 4.x
Engine aprovada: Godot 4.x; escolher versão estável compatível com o ambiente e fixá-la na documentação. GDScript tipado como padrão inicial proposto. V0.4 HTML/WebGL é referência funcional preservada em prototype/v04; não é código definitivo e não deve ser sobrescrita. Projeto Godot separado em game/ (proposta inicial), sem dependências externas obrigatórias.
- Separar mundo/presets, catálogo de assets, personagens, animações, MiniLife AI, navegação, interações, UI/entrada e persistência.
- MiniLife AI local: estado individual, percepção, seleção de ações por utilidade, execução de comportamentos, eventos e memória incremental; definir contratos antes de acoplar sistemas. Não implementar sistemas completos na M0.
- Terrain/estruturas protegidos; decoração por objetos completos.
- Ações de entrada independentes de dispositivo; câmera para toque e mouse; perfis gráficos adaptáveis. Escolher renderizador após teste/compatibilidade, justificar.
- Save versionado e dados independentes da apresentação; avaliar reaproveitamento dos JSON V0.4 sem prometer compatibilidade automática.
- Assets 3D articulados e originais, referências artísticas não equivalem a modelos; pipeline de importação GLB/glTF e Blender a definir. Não copiar assets de outros jogos.
- M0: projeto mínimo executável, pastas e convenções, comandos de execução/teste, auditoria do protótipo, plano de validação física. Não iniciar M1–M10.
