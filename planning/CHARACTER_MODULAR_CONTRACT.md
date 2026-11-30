# First Life — contrato modular de personagens 3D (proposta v0.1)
30/11/2026. Complementa GAME_DESIGN.md, ART_DIRECTION.md, ROADMAP.md, planning/MINILIFE_AI_SPEC.md e planning/FIRST_LIFE_INTERACTION_CONTRACT.md. M0 permanece em revisão no PR #3. Preparação documental para M2, M6 e M7, não autorização de implementação. Não substitui preparação da ilha (#5) ou matriz M1 (#4).

## Direção
A princesa e o cachorro de First Life devem poder evoluir para criadores completos sem reconstruir sua lógica de vida. Chibi TriPoly 3D cristalizado: faces triangulares úteis, silhueta expressiva, materiais facetados, cores harmoniosas e iluminação suave; não simular facetas por microtriângulos artificiais. Nenhuma anatomia, topologia final, quantidade de ossos, proporção ou paleta definitiva antes de analisar os moldes autorizados.

## Separação de responsabilidades
- Identidade: identificador estável, espécie, personalidade e escolhas de aparência; não contém referências a nós de cena.
- Corpo visual: família de compatibilidade versionada, malha e rig; pode ser substituído sem alterar identidade ou estado comportamental.
- Aparência: catálogo de peças, variantes de cor e regras de compatibilidade; cada peça declara slot, família, versão e requisitos. Não confundir peça cosmética com habilidade.
- Adaptador de animação: traduz intenções semânticas (idle, walk, look, rest, play, react) para clipes disponíveis; comunica contato e conclusão ao executor, conforme contrato de interação. Nenhuma animação já produzida.
- Âncoras semânticas: head_accessory, body_accessory, ground_contact, interaction_origin e gaze_target são exemplos conceituais, não nomes de ossos obrigatórios. A implementação depende da anatomia aprovada.

## Catálogo e combinação
Princesa: cabelo, rosto/expressões, roupa, calçados, acessórios de cabeça e corpo. Mascote: aparência de pelagem, olhos, acessórios e variantes específicas da espécie. Slots são categorias de produto; a estratégia de malha (skinned, rígida ou material) é decidida por peça. Cada família possui conjunto base completo e fallback seguro. Peças incompatíveis não aparecem como opções selecionáveis. Troca de roupa não reinicia personalidade, memória, posição ou atividade. Trocas que afetem contato físico devem aguardar fase segura. Cores usam parâmetros de material aprovados, evitando duplicar malhas apenas para recoloração. Não prometer rig universal entre espécies.

## Pipeline futuro e gates
1. Receber moldes e confirmar autorização de uso como referência; catalogar silhueta, expressões, elementos comuns e diferenças, sem copiar automaticamente de outro projeto.
2. Aprovar folha de direção visual e protótipo de uma família base antes de multiplicar peças.
3. Modelar e triangular intencionalmente; validar deformações e silhueta sob câmera de jogo; definir escala e pivôs com o contrato da ilha.
4. Exportar GLB/glTF com materiais, rig e clipes conforme versão acordada; importar em Godot sem ajustes manuais repetitivos. Manter fonte editável separada do recurso exportado.
5. Validar uma combinação base e duas variantes de peças antes de ampliar catálogo. Medir custo de materiais, draw calls e animação em hardware real; não fixar orçamento arbitrário de triângulos.
6. M2 entrega personagens base e adaptador mínimo; M6/M7 expandem catálogo e persistência. M1 não depende de anatomia final.

## Dados propostos, não schema implementado
character_id, species_id, appearance_schema_version, rig_family_id, selected_parts (slot -> part_id), color_variants (slot -> variant_id). Persistir IDs estáveis, não caminhos absolutos. Catálogo ausente ou peça retirada: resolver fallback visual sem perder escolha original quando possível; não apagar save nem trocar personalidade. Migrações versionadas exigem teste e aprovação conforme protocolo.

## Matriz de aceite futura
| Caso | Evidência esperada |
|---|---|
| Trocar cabelo/roupa durante idle | Mesma identidade, posição e estado; sem interpenetração visível |
| Caminhar com duas combinações | Sem deslizamento excessivo, deformação quebrada ou peça flutuante; vídeo na câmera real |
| Acessório incompatível | Catálogo bloqueia seleção; fallback válido ao carregar dado antigo |
| Clipes ausentes | Adaptador declara indisponibilidade; nenhum contato ou sucesso fictício |
| Reimportar GLB | Escala, pivôs, materiais e clipes preservados; relatório de importação |
| Salvar/reabrir aparência | IDs e cores restaurados; personalidade e memória independentes |
| Mascote e princesa simultâneos | Ambos mantêm ações independentes; medir frame time e draw calls em dispositivo real |
| Silhueta sob luz da ilha | Capturas frontal, lateral e câmera de jogo; aprovação artística do proprietário |

## Decisões pendentes
Moldes e direitos de referência; anatomia e rig; estratégia de expressões (malhas, blend shapes ou outra); escala relativa; orçamento medido de renderização; combinações de roupas e cabelos; ferramenta e versão de exportação. Não criar assets, código, testes executados ou nova Issue nesta rodada: #4 e #5 já cobrem preparações da ilha e validação. Nenhuma mudança no PR #3 ou no estado de aceite M0.
